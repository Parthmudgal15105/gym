import SwiftUI

/// The editable copy behind the exercise sheet, for a workout exercise or a default (template) exercise.
struct ExerciseDraft: Identifiable {
    enum Mode { case workout(date: String), template(BodyPart) }
    let id = UUID()
    var mode: Mode
    var existingId: String?
    var name = ""
    var muscle: BodyPart = .chest
    var unit: WeightUnit = .kg
    var rows: [WorkoutSet] = [WorkoutSet(unit: .kg)]
    var notes = ""
    var pain = false

    static func new(for date: String, store: JournalStore) -> ExerciseDraft {
        var d = ExerciseDraft(mode: .workout(date: date))
        d.muscle = store.session(date)?.muscles.compactMap(BodyPart.normalized).first ?? .chest
        return d
    }

    init(mode: Mode) { self.mode = mode }

    init(exercise e: Exercise, date: String, store: JournalStore) {
        mode = .workout(date: date)
        existingId = e.id
        name = e.name; muscle = e.muscle; unit = e.effectiveUnit
        rows = e.sets.isEmpty ? [WorkoutSet(unit: e.effectiveUnit)] : e.sets
        notes = e.notes; pain = e.pain
    }

    init(template t: ExerciseTemplate?, part: BodyPart) {
        mode = .template(part)
        muscle = part
        if let t { existingId = t.id; name = t.name; unit = t.unit; notes = t.notes ?? "" }
    }

    var isTemplate: Bool { if case .template = mode { true } else { false } }
}

struct ExerciseEditor: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    @Environment(\.dismiss) private var dismiss
    @State var draft: ExerciseDraft
    @State private var error = ""
    @State private var notesOpen = false
    @FocusState private var nameFocused: Bool

    private var title: String {
        draft.isTemplate ? (draft.existingId == nil ? "Add default exercise" : "Edit default exercise")
            : (draft.existingId == nil ? "Add exercise" : "Edit exercise")
    }

    private var suggestions: [String] {
        let q = draft.name.trimmingCharacters(in: .whitespaces).lowercased()
        guard nameFocused, !q.isEmpty else { return [] }
        let all = Set(Core.exerciseNames(store.journal) + (store.journal.templates ?? [:]).values.flatMap { $0.map(\.name) })
        return all.filter { $0.lowercased().contains(q) && $0.lowercased() != q }.sorted().prefix(5).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(title).font(.gym(22, .bold)).foregroundStyle(p.text)
                    Spacer()
                    IconButton(label: "Close exercise") { dismiss() }
                }
                preview
                LabeledField(title: "Exercise") {
                    TextField("e.g. Incline barbell bench press", text: $draft.name)
                        .focused($nameFocused)
                        .autocorrectionDisabled()
                        .fieldBox()
                        .onSubmit(applyTemplateMatch)
                    if !suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(suggestions, id: \.self) { s in
                                Button { draft.name = s; applyTemplateMatch(); nameFocused = false } label: {
                                    HStack(spacing: 10) {
                                        ExerciseArt(name: s, size: 28, radius: 6)
                                        Text(s).font(.gym(14)).foregroundStyle(p.text)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 10).padding(.vertical, 6).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 9).fill(p.raised))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(p.inputLine))
                    }
                }
                HStack(alignment: .top, spacing: 12) {
                    LabeledField(title: "Body part") {
                        SelectMenu(options: BodyPart.allCases, selection: $draft.muscle) { $0.name }.disabled(draft.isTemplate)
                    }
                    LabeledField(title: "Weight unit") {
                        SelectMenu(options: WeightUnit.allCases, selection: $draft.unit) { $0.label }
                    }
                }
                if !draft.isTemplate {
                    setRows
                    DisclosureGroup(isExpanded: $notesOpen) {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Discomfort during this exercise", isOn: $draft.pain).font(.gym(14)).foregroundStyle(p.text).tint(Color(hex: 0xffd60a))
                            MultilineField(placeholder: "Where it hurt, form notes, or anything to remember…", text: $draft.notes)
                        }
                        .padding(.top, 10)
                    } label: { Text("Notes").font(.gym(14)).foregroundStyle(p.secondary) }
                    .tint(p.secondary)
                }
                if !error.isEmpty { Text(error).font(.gym(13)).foregroundStyle(Color(hex: 0xff8a7a)) }
                Button(draft.isTemplate ? "Save default" : "Save exercise", action: save)
                    .buttonStyle(PrimaryButtonStyle(fullWidth: true))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(Metrics.isCompact ? 18 : 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneButton()
        .background(p.panel)
        .onAppear { notesOpen = !draft.notes.isEmpty || draft.pain }
        .onChange(of: draft.unit) { _, unit in
            for i in draft.rows.indices { draft.rows[i].unit = unit; if unit == .bodyweight { draft.rows[i].load = nil } }
        }
    }

    private var preview: some View {
        HStack(spacing: 16) {
            ExerciseArt(name: draft.name, part: draft.muscle, size: Metrics.isCompact ? 82 : 108)
            VStack(alignment: .leading, spacing: 5) {
                Text(draft.name.trimmingCharacters(in: .whitespaces).isEmpty ? "New exercise" : draft.name)
                    .font(.gym(15, .semibold)).foregroundStyle(p.text)
                Text("\(draft.muscle.name) · \(draft.unit.label)").font(.gym(12)).foregroundStyle(p.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(p.soft))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(p.line))
    }

    private var setRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("SET").frame(width: 26, alignment: .leading)
                Text(draft.unit == .bodyweight ? "BODYWEIGHT" : "WEIGHT").frame(maxWidth: .infinity, alignment: .leading)
                Text("REPS").frame(maxWidth: .infinity, alignment: .leading)
                Color.clear.frame(width: 24)
            }
            .font(.gym(10, .medium)).tracking(0.8).foregroundStyle(p.secondary)
            ForEach(draft.rows.indices, id: \.self) { i in
                HStack(spacing: 10) {
                    Text("\(i + 1)").font(.gym(13)).monospacedDigit().foregroundStyle(p.secondary).frame(width: 26, alignment: .leading)
                    NumberField(placeholder: draft.unit == .bodyweight ? "Bodyweight" : "Weight", value: $draft.rows[i].load, range: 0...10000)
                        .disabled(draft.unit == .bodyweight)
                        .accessibilityLabel("Set \(i + 1) weight")
                    NumberField(placeholder: "Reps", value: $draft.rows[i].reps.asDouble, range: 1...1000, integer: true)
                        .accessibilityLabel("Set \(i + 1) reps")
                    Button {
                        draft.rows.remove(at: i)
                        if draft.rows.isEmpty { draft.rows = [WorkoutSet(unit: draft.unit)] }
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(p.secondary).frame(width: 24, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove set \(i + 1)")
                }
            }
            Button("Add set ＋") { draft.rows.append(WorkoutSet(unit: draft.unit)) }.buttonStyle(TextButtonStyle(size: 13)).padding(.top, 4)
        }
    }

    /// Picking a known default fills in its body part and unit, as the web app did.
    private func applyTemplateMatch() {
        guard draft.existingId == nil else { return }
        let name = draft.name.lowercased()
        for part in BodyPart.allCases {
            if let t = store.journal.templates(for: part).first(where: { $0.name.lowercased() == name }) {
                if !draft.isTemplate { draft.muscle = part }
                draft.unit = t.unit
                return
            }
        }
    }

    private func save() {
        let name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { error = "Give this exercise a name."; return }
        let notes = draft.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        switch draft.mode {
        case .template(let part):
            if store.journal.templates(for: part).contains(where: { $0.id != draft.existingId && $0.name.lowercased() == name.lowercased() }) {
                error = "\(name) is already a default for \(part.name.lowercased())."
                return
            }
            let ok = store.change { j in
                var list = j.templates(for: part)
                let t = ExerciseTemplate(id: draft.existingId ?? UUID().uuidString.lowercased(), name: name, unit: draft.unit, notes: notes)
                if let i = list.firstIndex(where: { $0.id == draft.existingId }) { list[i] = t } else { list.append(t) }
                if j.templates == nil { j.templates = [:] }
                j.templates![part.rawValue] = list
            }
            if ok { store.notify("Default updated for future workouts."); dismiss() }
        case .workout(let date):
            for row in draft.rows {
                if let l = row.load, !(0...10000).contains(l) { error = "Enter a weight between 0 and 10,000."; return }
                if let r = row.reps, !(1...1000).contains(r) { error = "Enter reps between 1 and 1,000."; return }
            }
            let sets = draft.rows.map { WorkoutSet(load: draft.unit == .bodyweight ? nil : $0.load, reps: $0.reps, unit: draft.unit) }.filter(\.isRecorded)
            let exercise = Exercise(id: draft.existingId ?? "exercise-" + UUID().uuidString.lowercased(), name: name, muscle: draft.muscle,
                                    unit: draft.unit, sets: sets, notes: notes, pain: draft.pain)
            if store.saveExercise(exercise, on: date) { dismiss() }
        }
    }
}
