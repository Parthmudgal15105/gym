import Foundation
import Observation
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
    case calendar, insights, profile
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .calendar: "calendar"
        case .insights: "chart.bar.xaxis"
        case .profile: "person"
        }
    }
}

/// Owns the journal and persists it to Application Support/Gym/journal.json — the same file the 1.0 web wrapper
/// kept in sync, so existing data carries over.
@Observable
final class JournalStore {
    private(set) var journal: Journal
    /// True when an existing journal could not be read. Editing is blocked until a backup is restored.
    private(set) var readOnly = false
    private(set) var saveFailed = false
    var toast: String?
    private var toastTask: Task<Void, Never>?

    // Shared UI state
    var page: Page = .calendar
    var selected: String = Day.today
    var viewMonth: Date = JournalStore.monthStart(Date())
    var workoutDate: String?

    static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Gym", isDirectory: true)
    }
    static var journalURL: URL { directory.appendingPathComponent("journal.json") }

    static func monthStart(_ date: Date) -> Date {
        Day.calendar.date(from: Day.calendar.dateComponents([.year, .month], from: date))!
    }

    init() {
        let url = Self.journalURL
        if let data = try? Data(contentsOf: url) {
            do {
                var j = try JSONDecoder().decode(Journal.self, from: data)
                try Core.validate(j)
                if j.templates == nil { j.templates = Core.defaultTemplates(from: Journal()) }
                journal = j
            } catch {
                journal = Core.emptyJournal()
                readOnly = true
                NSLog("Gym journal could not be read: %@", String(describing: error))
            }
        } else {
            journal = Core.emptyJournal()
            #if DEBUG
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-GymDemoJournal"), args.indices.contains(i + 1),
               let data = try? Data(contentsOf: URL(fileURLWithPath: args[i + 1])),
               let demo = try? Core.decodeBackup(data) {
                journal = demo
                return
            }
            #endif
            persist()
        }
        mergeLegacyRecovery()
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-GymPage"), args.indices.contains(i + 1) {
            if args[i + 1] == "workout" { workoutDate = Day.today } else if let p = Page(rawValue: args[i + 1]) { page = p }
        }
        #endif
    }

    /// The Mac wrapper offered one-time recovery of the pre-journal calendar from legacy-recovery.json.
    private func mergeLegacyRecovery() {
        guard !readOnly, let data = try? Data(contentsOf: Self.directory.appendingPathComponent("legacy-recovery.json")),
              let legacy = try? JSONDecoder().decode([JSONValue].self, from: data) else { return }
        var added = 0
        if change({ added = try Core.mergeLegacy(&$0, legacy) }, quiet: true), added > 0 {
            notify("Your earlier calendar entries have been recovered.")
        }
    }

    // MARK: Mutation

    /// Applies a change, validates and saves it. On any failure the journal is left exactly as it was.
    @discardableResult
    func change(_ mutate: (inout Journal) throws -> Void, quiet: Bool = false) -> Bool {
        if readOnly {
            if !quiet { notify("Your saved data could not be read. Export a backup before restoring it.") }
            return false
        }
        var next = journal
        do {
            try mutate(&next)
            try Core.validate(next)
            try write(next)
            journal = next
            saveFailed = false
            return true
        } catch {
            saveFailed = true
            if !quiet {
                if case JournalError.invalid(let message) = error, message.hasPrefix("Choose") || message.hasPrefix("This report") {
                    notify(message)
                } else {
                    notify("Could not save this change. Your previous history is unchanged.")
                }
            }
            return false
        }
    }

    private func persist() { try? write(journal) }

    private func write(_ j: Journal) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(j)
        let fm = FileManager.default
        let dir = Self.directory
        try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
        if let previous = try? Data(contentsOf: Self.journalURL), previous != data {
            let backup = dir.appendingPathComponent("journal-previous.json")
            try previous.write(to: backup, options: .atomic)
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
        }
        try data.write(to: Self.journalURL, options: .atomic)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.journalURL.path)
    }

    func restore(_ j: Journal) {
        do {
            if let prior = try? Data(contentsOf: Self.journalURL) {
                try prior.write(to: Self.directory.appendingPathComponent("journal-before-restore.json"), options: .atomic)
            }
            try write(j)
            journal = j
            readOnly = false
            notify("Backup restored.")
        } catch {
            notify("Unable to restore this backup. Your current data is unchanged.")
        }
    }

    func exportData() -> Data? {
        if readOnly {
            notify("Current saved data is unreadable. Restore a known Gym backup to continue.")
            return nil
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(journal)
    }

    func notify(_ text: String) {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { toast = text }
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(4.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { self?.toast = nil }
        }
    }

    // MARK: Queries

    func session(_ date: String) -> Session? { journal.sessions.first { $0.date == date } }

    var pendingReviewSets: Int {
        journal.review.filter { $0.resolvedDate == nil }.reduce(0) { $0 + $1.setCount }
    }

    var monthKey: String { String(Day.key(viewMonth).prefix(7)) }

    func moveMonth(_ delta: Int) {
        viewMonth = Day.calendar.date(byAdding: .month, value: delta, to: viewMonth)!
    }

    func goToToday() {
        selected = Day.today
        viewMonth = Self.monthStart(Date())
    }

    func openWorkout(_ date: String) {
        selected = date
        if let d = Day.date(date) { viewMonth = Self.monthStart(d) }
        workoutDate = date
    }

    // MARK: Workout edits

    func togglePart(_ part: BodyPart, on date: String) {
        let has = session(date)?.parts.contains(part) ?? false
        change { j in
            let i = Core.ensureSession(&j, date)
            if has {
                j.sessions[i].muscles.removeAll { BodyPart.normalized($0) == part }
                j.sessions[i].exercises.removeAll { $0.muscle == part }
            } else {
                if !j.sessions[i].muscles.contains(part.rawValue) { j.sessions[i].muscles.append(part.rawValue) }
                Core.addDefaults(&j, sessionIndex: i, part: part)
            }
        }
    }

    func updateExercise(_ id: String, on date: String, _ edit: @escaping (inout Exercise) -> Void) {
        change { j in
            let i = Core.ensureSession(&j, date)
            guard let e = j.sessions[i].exercises.firstIndex(where: { $0.id == id }) else { return }
            edit(&j.sessions[i].exercises[e])
        }
    }

    func setValue(exercise id: String, on date: String, index: Int, load: Double??, reps: Int??) {
        updateExercise(id, on: date) { ex in
            let unit = ex.effectiveUnit
            while ex.sets.count <= index { ex.sets.append(WorkoutSet(unit: unit)) }
            if let load { ex.sets[index].load = load }
            if let reps { ex.sets[index].reps = reps }
        }
    }

    func saveExercise(_ exercise: Exercise, on date: String) -> Bool {
        change { j in
            let i = Core.ensureSession(&j, date)
            if let e = j.sessions[i].exercises.firstIndex(where: { $0.id == exercise.id }) {
                j.sessions[i].exercises[e] = exercise
            } else {
                j.sessions[i].exercises.append(exercise)
            }
            if !j.sessions[i].muscles.contains(exercise.muscle.rawValue) { j.sessions[i].muscles.append(exercise.muscle.rawValue) }
        }
    }

    func removeExercise(_ id: String, on date: String) {
        change { j in
            let i = Core.ensureSession(&j, date)
            j.sessions[i].exercises.removeAll { $0.id == id }
        }
    }

    func setNotes(_ text: String, on date: String) {
        guard (session(date)?.notes ?? "") != text else { return }
        change { j in
            let i = Core.ensureSession(&j, date)
            j.sessions[i].notes = text
        }
    }
}
