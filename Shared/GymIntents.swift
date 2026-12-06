import AppIntents
import Foundation

// Siri / Shortcuts support for the iPhone and Mac apps.
// Intents run inside the app process and edit the same JournalStore the UI uses, so a workout
// logged by voice appears immediately when the app is open and is saved to journal.json otherwise.

extension JournalStore {
    /// The one store shared by the UI and App Intents.
    @MainActor static let shared = JournalStore()

    /// Adds body parts (and their default exercises, with blank sets) to a day. Returns false when nothing could be saved.
    @MainActor
    func log(_ parts: [BodyPart], on date: String) -> Bool {
        change { j in
            let i = Core.ensureSession(&j, date)
            for part in parts {
                if !j.sessions[i].muscles.contains(where: { BodyPart.normalized($0) == part }) {
                    j.sessions[i].muscles.append(part.rawValue)
                }
                Core.addDefaults(&j, sessionIndex: i, part: part)
            }
        }
    }
}

extension BodyPart: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Body Part"
    static let caseDisplayRepresentations: [BodyPart: DisplayRepresentation] = [
        .chest: DisplayRepresentation(title: "Chest", synonyms: ["chest day", "pecs"]),
        .back: DisplayRepresentation(title: "Back", synonyms: ["back day", "lats"]),
        .tricep: DisplayRepresentation(title: "Tricep", synonyms: ["triceps"]),
        .bicep: DisplayRepresentation(title: "Bicep", synonyms: ["biceps"]),
        .legs: DisplayRepresentation(title: "Legs", synonyms: ["leg", "leg day"]),
        .shoulders: DisplayRepresentation(title: "Shoulders", synonyms: ["shoulder", "shoulder day", "delts"]),
        .abs: DisplayRepresentation(title: "Abs", synonyms: ["core"]),
    ]
}

enum GymIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noBodyParts, futureDate, notSaved

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noBodyParts: "Choose at least one body part to log."
        case .futureDate: "Gym can only log workouts for today or earlier."
        case .notSaved: "Gym couldn't save that workout. Open the app to check your journal."
        }
    }
}

enum GymIntentLogger {
    /// Logs the parts and returns the sentence Siri speaks back.
    @MainActor
    static func log(_ parts: [BodyPart], on date: Date?) throws -> String {
        var unique: [BodyPart] = []
        for part in parts where !unique.contains(part) { unique.append(part) }
        guard !unique.isEmpty else { throw GymIntentError.noBodyParts }
        let day = Day.key(date ?? Date())
        guard day <= Day.today else { throw GymIntentError.futureDate }

        let store = JournalStore.shared
        guard store.log(unique, on: day) else { throw GymIntentError.notSaved }

        let names = ListFormatter.localizedString(byJoining: unique.map { $0.rawValue.lowercased() })
        let when = day == Day.today ? "today" : day == Day.adding(-1, to: Day.today) ? "yesterday" : Day.full(day)
        store.notify("Siri logged \(names) for \(when).")
        return "Logged \(names) for \(when) in Gym."
    }
}

struct LogBodyPartIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Body Part"
    static let description = IntentDescription("Adds a body part to a day's workout in your Gym journal. The day's default exercises are added with blank sets.")

    @Parameter(title: "Body Part", requestValueDialog: "Which body part did you train?")
    var bodyPart: BodyPart

    @Parameter(title: "Date", description: "Leave empty for today.")
    var date: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$bodyPart) on \(\.$date)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(try GymIntentLogger.log([bodyPart], on: date))")
    }
}

struct LogWorkoutIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Workout"
    static let description = IntentDescription("Adds one or more body parts to a day's workout in your Gym journal. The day's default exercises are added with blank sets.")

    @Parameter(title: "Body Parts", requestValueDialog: "Which body parts did you train?")
    var bodyParts: [BodyPart]

    @Parameter(title: "Date", description: "Leave empty for today.")
    var date: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$bodyParts) on \(\.$date)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(try GymIntentLogger.log(bodyParts, on: date))")
    }
}

struct GymShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogBodyPartIntent(),
            phrases: [
                "Log \(\.$bodyPart) in \(.applicationName)",
                "Log \(\.$bodyPart) day in \(.applicationName)",
                "I trained \(\.$bodyPart) in \(.applicationName)",
                "Add \(\.$bodyPart) to my \(.applicationName) workout",
                "Log a workout in \(.applicationName)",
                "Log my workout in \(.applicationName)",
            ],
            shortTitle: "Log Body Part",
            systemImageName: "figure.strengthtraining.traditional"
        )
        AppShortcut(
            intent: LogWorkoutIntent(),
            phrases: [
                "Log several body parts in \(.applicationName)",
                "Log a full workout in \(.applicationName)",
            ],
            shortTitle: "Log Workout",
            systemImageName: "dumbbell"
        )
    }
}
