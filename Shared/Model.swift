import Foundation

/// Arbitrary JSON, used to carry fields the native app does not edit (e.g. legacy records) through a save unchanged.
enum JSONValue: Codable, Equatable {
    case string(String), number(Double), bool(Bool), object([String: JSONValue]), array([JSONValue]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .bool(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .null: try c.encodeNil()
        }
    }

    var stringValue: String? { if case .string(let s) = self { s } else { nil } }
    var arrayValue: [JSONValue]? { if case .array(let a) = self { a } else { nil } }
    var objectValue: [String: JSONValue]? { if case .object(let o) = self { o } else { nil } }
    var doubleValue: Double? { if case .number(let n) = self { n } else { nil } }
}

enum BodyPart: String, CaseIterable, Codable, Identifiable, Sendable {
    case chest = "Chest", back = "Back", tricep = "Tricep", bicep = "Bicep", legs = "Legs", shoulders = "Shoulders", abs = "Abs"
    var id: String { rawValue }
    var name: String { rawValue }

    /// Accepts the older spellings the web app normalised.
    static func normalized(_ raw: String) -> BodyPart? {
        BodyPart(rawValue: ["Triceps": "Tricep", "Biceps": "Bicep", "Core": "Abs"][raw] ?? raw)
    }
}

enum WeightUnit: String, CaseIterable, Codable, Identifiable {
    case kg, kgEach = "kg each", kgSide = "kg/side", plates, bodyweight
    var id: String { rawValue }
    var label: String {
        switch self {
        case .kg: "kg"
        case .kgEach: "kg each dumbbell"
        case .kgSide: "kg per side"
        case .plates: "plates"
        case .bodyweight: "bodyweight"
        }
    }
}

struct WorkoutSet: Codable, Equatable, Hashable {
    var load: Double?
    var reps: Int?
    var unit: WeightUnit

    var isRecorded: Bool { load != nil || reps != nil }

    init(load: Double? = nil, reps: Int? = nil, unit: WeightUnit) {
        self.load = load; self.reps = reps; self.unit = unit
    }

    enum CodingKeys: String, CodingKey { case load, reps, unit }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        load = try c.decodeIfPresent(Double.self, forKey: .load)
        if let r = try c.decodeIfPresent(Double.self, forKey: .reps) {
            guard r == r.rounded() else { throw JournalError.invalid("This backup contains an invalid workout.") }
            reps = Int(r)
        }
        unit = try c.decode(WeightUnit.self, forKey: .unit)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(load, forKey: .load)
        try c.encode(reps, forKey: .reps)
        try c.encode(unit, forKey: .unit)
    }
}

struct Exercise: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var muscle: BodyPart
    var unit: WeightUnit?
    var sets: [WorkoutSet]
    var notes: String
    var pain: Bool
    var fromDefault: Bool?

    var effectiveUnit: WeightUnit { unit ?? sets.first?.unit ?? .kg }
    var recordedSets: [WorkoutSet] { sets.filter(\.isRecorded) }

    init(id: String = "exercise-" + UUID().uuidString.lowercased(), name: String, muscle: BodyPart, unit: WeightUnit?, sets: [WorkoutSet] = [], notes: String = "", pain: Bool = false, fromDefault: Bool? = nil) {
        self.id = id; self.name = name; self.muscle = muscle; self.unit = unit; self.sets = sets; self.notes = notes; self.pain = pain; self.fromDefault = fromDefault
    }

    enum CodingKeys: String, CodingKey { case id, name, muscle, unit, sets, notes, pain, fromDefault }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        let raw = try c.decode(String.self, forKey: .muscle)
        guard let part = BodyPart(rawValue: raw) else { throw JournalError.invalid("This backup contains an invalid workout.") }
        muscle = part
        unit = try c.decodeIfPresent(WeightUnit.self, forKey: .unit)
        sets = try c.decode([WorkoutSet].self, forKey: .sets)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        pain = try c.decodeIfPresent(Bool.self, forKey: .pain) ?? false
        fromDefault = try c.decodeIfPresent(Bool.self, forKey: .fromDefault)
    }
}

struct Session: Codable, Equatable, Identifiable {
    var id: String
    var date: String
    var muscles: [String]
    var exercises: [Exercise]
    var notes: String
    // Carried through unchanged from older journals.
    var reportedDate: String?
    var title: String?
    var source: String?
    var legacyTitle: String?
    var duration: Double?

    init(id: String, date: String, muscles: [String] = [], exercises: [Exercise] = [], notes: String = "") {
        self.id = id; self.date = date; self.muscles = muscles; self.exercises = exercises; self.notes = notes
    }

    /// Body parts in the order the web app showed them: selected parts first, then parts implied by exercises.
    var parts: [BodyPart] {
        var seen: [BodyPart] = []
        for p in muscles.compactMap(BodyPart.normalized) + exercises.map(\.muscle) where !seen.contains(p) { seen.append(p) }
        return seen
    }
    var isActive: Bool { !parts.isEmpty || !exercises.isEmpty }
    var recordedSetCount: Int { exercises.reduce(0) { $0 + $1.recordedSets.count } }
}

struct ReviewItem: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var notes: String
    var reportedDate: String
    var exercises: [Exercise]
    var muscles: [String]?
    var resolvedDate: String?
    var kind: String?
    // Carried through unchanged from recovered reports.
    var date: String?
    var source: String?
    var uncertain: Bool?

    var setCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }
}

struct Profile: Codable, Equatable {
    var height: Double?
    var experience: String = ""
    var goals: String = ""
    var equipment: String = ""
    var baselineWeight: Double?
    var baselineNote: String = ""
    var painNote: String = ""

    enum CodingKeys: String, CodingKey { case height, experience, goals, equipment, baselineWeight, baselineNote, painNote }
    init() {}
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        height = try c.decodeIfPresent(Double.self, forKey: .height)
        experience = try c.decodeIfPresent(String.self, forKey: .experience) ?? ""
        goals = try c.decodeIfPresent(String.self, forKey: .goals) ?? ""
        equipment = try c.decodeIfPresent(String.self, forKey: .equipment) ?? ""
        baselineWeight = try c.decodeIfPresent(Double.self, forKey: .baselineWeight)
        baselineNote = try c.decodeIfPresent(String.self, forKey: .baselineNote) ?? ""
        painNote = try c.decodeIfPresent(String.self, forKey: .painNote) ?? ""
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(height, forKey: .height)
        try c.encode(experience, forKey: .experience)
        try c.encode(goals, forKey: .goals)
        try c.encode(equipment, forKey: .equipment)
        try c.encode(baselineWeight, forKey: .baselineWeight)
        try c.encode(baselineNote, forKey: .baselineNote)
        try c.encode(painNote, forKey: .painNote)
    }
}

struct Measurement: Codable, Equatable, Identifiable {
    var date: String
    var weight: Double
    var waist: Double?
    var arm: Double?
    var id: String { date }

    enum CodingKeys: String, CodingKey { case date, weight, waist, arm }
    init(date: String, weight: Double, waist: Double?, arm: Double?) {
        self.date = date; self.weight = weight; self.waist = waist; self.arm = arm
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(date, forKey: .date)
        try c.encode(weight, forKey: .weight)
        try c.encode(waist, forKey: .waist)
        try c.encode(arm, forKey: .arm)
    }
}

struct ExerciseTemplate: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var unit: WeightUnit
    var notes: String?
}

/// The version 3 journal, byte-compatible with the web app's `gym-journal-v3` and the wrapper's journal.json.
struct Journal: Codable, Equatable {
    var version: Int = 3
    var seedVersion: String?
    var importedSeeds: [String]?
    var sessions: [Session] = []
    var review: [ReviewItem] = []
    var profile = Profile()
    var measurements: [Measurement] = []
    var templates: [String: [ExerciseTemplate]]?
    var importedLegacyIds: [String]?
    var legacyRecords: [JSONValue]?

    func templates(for part: BodyPart) -> [ExerciseTemplate] { templates?[part.rawValue] ?? [] }
}

enum JournalError: LocalizedError {
    case invalid(String)
    var errorDescription: String? { if case .invalid(let m) = self { m } else { nil } }
}
