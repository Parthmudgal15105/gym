import Foundation

/// Date keys are local calendar days written as "yyyy-MM-dd", matching the web app.
enum Day {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "en_US_POSIX")
        c.firstWeekday = 2
        return c
    }()

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    static func date(_ key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, key.count == 10 else { return nil }
        guard let d = calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)), Day.key(d) == key else { return nil }
        return d
    }

    static func isValid(_ key: String) -> Bool { date(key) != nil }
    static var today: String { key(Date()) }

    static func adding(_ days: Int, to key: String) -> String {
        guard let d = date(key) else { return key }
        return Day.key(calendar.date(byAdding: .day, value: days, to: d)!)
    }

    private static func formatter(_ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.setLocalizedDateFormatFromTemplate(template)
        return f
    }
    private static let shortF = formatter("MMMd")
    private static let mediumF = formatter("MMMdyyyy")
    private static let longF = formatter("MMMMdyyyy")
    private static let fullF = formatter("EEEEMMMMdyyyy")
    private static let headingF = formatter("EEEMMMMd")

    /// "Oct 5"
    static func short(_ key: String) -> String { date(key).map(shortF.string) ?? key }
    /// "Oct 5, 2026"
    static func medium(_ key: String) -> String { date(key).map(mediumF.string) ?? key }
    /// "October 5, 2026"
    static func long(_ key: String) -> String { date(key).map(longF.string) ?? key }
    /// "Monday, October 5, 2026"
    static func full(_ key: String) -> String { date(key).map(fullF.string) ?? key }
    /// "Mon, October 5"
    static func heading(_ key: String) -> String { date(key).map(headingF.string) ?? key }
}

struct Summary {
    var days = 0
    var sets = 0
    var exercises = 0
    var parts: [BodyPart: Int] = [:]
}

struct ProgressPoint: Identifiable {
    var date: String
    var load: Double?
    var reps: Int
    var sets: Int
    var id: String { date }
}

enum Core {
    static let defaultNames: [BodyPart: [String]] = [
        .chest: ["Incline barbell bench press", "Flat barbell bench press", "Chest fly machine", "Dumbbell chest press"],
        .back: ["One-arm dumbbell row", "Lat pulldown"],
        .tricep: ["Triceps cable pushdown", "Single-arm cable pushdown"],
        .bicep: ["Seated dumbbell biceps curl", "Seated hammer curl"],
        .legs: ["Squat", "Romanian deadlift", "Leg extension"],
        .shoulders: ["Seated Smith machine shoulder press", "Seated lateral raise", "Reverse pec deck", "Face pull"],
        .abs: ["Hanging leg raise"],
    ]

    static func defaultTemplates(from journal: Journal) -> [String: [ExerciseTemplate]] {
        let all = journal.sessions.flatMap(\.exercises) + journal.review.flatMap(\.exercises)
        var out: [String: [ExerciseTemplate]] = [:]
        for part in BodyPart.allCases {
            out[part.rawValue] = (defaultNames[part] ?? []).enumerated().map { i, name in
                let e = all.first { $0.name == name }
                return ExerciseTemplate(id: "default-\(part.rawValue)-\(i)", name: name, unit: e?.sets.first?.unit ?? .kg,
                                        notes: e?.pain == true ? "Previously reported discomfort." : "")
            }
        }
        return out
    }

    static func emptyJournal() -> Journal {
        var j = Journal()
        j.seedVersion = "empty-v1"
        j.importedSeeds = ["empty-v1"]
        j.templates = defaultTemplates(from: j)
        return j
    }

    static func activeSessions(_ j: Journal, from: String = "", to: String = "9999-12-31") -> [Session] {
        j.sessions.filter { $0.date >= from && $0.date <= to && $0.isActive }
    }

    static func summarize(_ j: Journal, from: String = "", to: String = "9999-12-31") -> Summary {
        let ss = activeSessions(j, from: from, to: to)
        var s = Summary()
        s.days = Set(ss.map(\.date)).count
        s.sets = ss.reduce(0) { $0 + $1.recordedSetCount }
        s.exercises = ss.reduce(0) { $0 + $1.exercises.filter { !$0.recordedSets.isEmpty }.count }
        for p in BodyPart.allCases { s.parts[p] = Set(ss.filter { $0.parts.contains(p) }.map(\.date)).count }
        return s
    }

    static func longestStreak(_ sessions: [Session]) -> Int {
        let days = Set(sessions.map(\.date)).sorted()
        var longest = 0, run = 0, previous: String?
        for d in days {
            run = (previous.map { Day.adding(1, to: $0) } == d) ? run + 1 : 1
            longest = max(longest, run)
            previous = d
        }
        return longest
    }

    static func exerciseNames(_ j: Journal) -> [String] {
        Array(Set(j.sessions.flatMap { $0.exercises.map(\.name) })).sorted()
    }

    /// Best set per workout for one exercise and unit: heaviest (then most reps), or most reps for bodyweight.
    static func exerciseHistory(_ j: Journal, name: String, unit: WeightUnit, from: String = "", to: String = "9999-12-31") -> [ProgressPoint] {
        activeSessions(j, from: from, to: to).sorted { $0.date < $1.date }.compactMap { s in
            let sets = s.exercises.filter { $0.name.lowercased() == name.lowercased() }.flatMap(\.sets)
                .filter { $0.unit == unit && $0.reps != nil && (unit == .bodyweight || $0.load != nil) }
            guard !sets.isEmpty else { return nil }
            let best = sets.sorted { a, b in
                if unit == .bodyweight { return a.reps! > b.reps! }
                return a.load! != b.load! ? a.load! > b.load! : a.reps! > b.reps!
            }[0]
            return ProgressPoint(date: s.date, load: best.load, reps: best.reps!, sets: sets.count)
        }
    }

    static func ensureSession(_ j: inout Journal, _ date: String) -> Int {
        if let i = j.sessions.firstIndex(where: { $0.date == date }) { return i }
        j.sessions.append(Session(id: "day-" + date, date: date))
        return j.sessions.count - 1
    }

    static func addDefaults(_ j: inout Journal, sessionIndex i: Int, part: BodyPart) {
        for t in j.templates(for: part) where !j.sessions[i].exercises.contains(where: { $0.name.lowercased() == t.name.lowercased() }) {
            j.sessions[i].exercises.append(Exercise(name: t.name, muscle: part, unit: t.unit, notes: t.notes ?? "", fromDefault: true))
        }
    }

    static func resolveReview(_ j: inout Journal, id: String, date: String) throws {
        guard Day.isValid(date) else { throw JournalError.invalid("Choose a valid date.") }
        guard let ri = j.review.firstIndex(where: { $0.id == id }), !j.review[ri].exercises.isEmpty else {
            throw JournalError.invalid("This report has no confirmed sets to assign.")
        }
        guard j.review[ri].resolvedDate == nil else { throw JournalError.invalid("This report has already been assigned.") }
        let item = j.review[ri]
        let si = ensureSession(&j, date)
        for recovered in item.exercises {
            if let di = j.sessions[si].exercises.firstIndex(where: { $0.name == recovered.name && $0.sets.isEmpty }) {
                j.sessions[si].exercises[di] = recovered
            } else {
                j.sessions[si].exercises.append(recovered)
            }
        }
        var muscles = j.sessions[si].muscles
        for m in item.muscles ?? [] where !muscles.contains(m) { muscles.append(m) }
        j.sessions[si].muscles = muscles
        j.sessions[si].notes = [j.sessions[si].notes, "Confirmed from report dated \(item.reportedDate).", item.notes].filter { !$0.isEmpty }.joined(separator: "\n")
        j.review[ri].resolvedDate = date
    }

    /// Merges the pre-v3 calendar format ([{date, muscles, notes, ...}]) into a journal. Returns the number of records added.
    @discardableResult
    static func mergeLegacy(_ j: inout Journal, _ legacy: [JSONValue]) throws -> Int {
        var ids = j.importedLegacyIds ?? []
        var records = j.legacyRecords ?? []
        var added = 0
        for old in legacy {
            guard let o = old.objectValue, let date = o["date"]?.stringValue, Day.isValid(date),
                  let muscles = o["muscles"]?.arrayValue?.map(\.stringValue), !muscles.contains(nil) else {
                throw JournalError.invalid("Invalid legacy record")
            }
            let key = o["id"]?.stringValue ?? String(data: (try? JSONEncoder().encode(old)) ?? Data(), encoding: .utf8) ?? date
            if ids.contains(key) { continue }
            let i = ensureSession(&j, date)
            var m = j.sessions[i].muscles
            for name in muscles.compactMap({ $0 }) {
                let n = BodyPart.normalized(name)?.rawValue ?? name
                if !m.contains(n) { m.append(n) }
            }
            j.sessions[i].muscles = m
            if let notes = o["notes"]?.stringValue, !notes.isEmpty, !j.sessions[i].notes.contains(notes) {
                j.sessions[i].notes = [j.sessions[i].notes, notes].filter { !$0.isEmpty }.joined(separator: "\n")
            }
            if let d = o["duration"]?.doubleValue { j.sessions[i].duration = (j.sessions[i].duration ?? 0) + d }
            records.append(old)
            ids.append(key)
            added += 1
        }
        j.importedLegacyIds = ids
        j.legacyRecords = records
        return added
    }

    static func validate(_ j: Journal) throws {
        func fail(_ m: String) throws -> Never { throw JournalError.invalid(m) }
        func number(_ n: Double?, _ lo: Double, _ hi: Double) -> Bool { n.map { $0.isFinite && $0 >= lo && $0 <= hi } ?? true }
        func validExercise(_ e: Exercise) -> Bool {
            e.id.count <= 200 && e.name.count <= 120 && !e.name.trimmingCharacters(in: .whitespaces).isEmpty && e.notes.count <= 4000
                && e.sets.count <= 100 && e.sets.allSatisfy { number($0.load, 0, 10000) && number($0.reps.map(Double.init), 1, 1000) }
        }
        guard j.version == 3 else { try fail("Choose a Gym backup file.") }
        var seen = Set<String>()
        for s in j.sessions {
            if !Day.isValid(s.date) || seen.contains(s.date) || s.id.count > 200 || !s.muscles.allSatisfy({ $0.count <= 50 })
                || !s.exercises.allSatisfy(validExercise) || s.notes.count > 4000 { try fail("This backup contains an invalid workout.") }
            seen.insert(s.date)
        }
        for r in j.review {
            if r.id.count > 200 || r.title.count > 200 || r.notes.count > 20000 || !Day.isValid(r.reportedDate)
                || !r.exercises.allSatisfy(validExercise) || (r.resolvedDate.map { !Day.isValid($0) } ?? false) {
                try fail("This backup contains an invalid report.")
            }
        }
        for m in j.measurements {
            if !Day.isValid(m.date) || !number(m.weight, 20, 400) || !number(m.waist, 0.0001, 300) || !number(m.arm, 0.0001, 300) {
                try fail("This backup contains an invalid measurement.")
            }
        }
        let p = j.profile
        if !number(p.height, 50, 260) || !number(p.baselineWeight, 20, 400)
            || ![p.goals, p.equipment, p.experience, p.painNote, p.baselineNote].allSatisfy({ $0.count <= 4000 }) {
            try fail("This backup contains an invalid profile.")
        }
        if let t = j.templates, !BodyPart.allCases.allSatisfy({ part in
            (t[part.rawValue] ?? []).allSatisfy { $0.id.count <= 200 && $0.name.count <= 120 && !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        }) { try fail("This backup contains invalid exercise defaults.") }
    }

    /// Decodes a journal or a legacy array backup. Throws a user-facing error.
    static func decodeBackup(_ data: Data) throws -> Journal {
        if let legacy = try? JSONDecoder().decode([JSONValue].self, from: data) {
            var j = emptyJournal()
            try mergeLegacy(&j, legacy)
            return j
        }
        guard var j = try? JSONDecoder().decode(Journal.self, from: data) else {
            throw JournalError.invalid("That file is not a valid Gym backup. No data was changed.")
        }
        try validate(j)
        if j.templates == nil { j.templates = defaultTemplates(from: Journal()) }
        return j
    }

    static func setDescription(_ t: WorkoutSet) -> String {
        let load = t.unit == .bodyweight ? "Bodyweight" : "\(t.load.map(format) ?? "?") \(t.unit.rawValue)"
        return load + " × " + (t.reps.map(String.init) ?? "?")
    }

    /// 60 → "60", 57.5 → "57.5"
    static func format(_ n: Double) -> String {
        let r = (n * 100).rounded() / 100
        return r == r.rounded() ? String(Int(r)) : String(r)
    }
}
