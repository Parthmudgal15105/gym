import SwiftUI

struct ProfileScreen: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var wide: Bool
    @State private var height: Double?
    @State private var experience = ""
    @State private var goals = ""
    @State private var equipment = ""
    @State private var pain = ""
    @State private var measuring: String?
    @State private var templatePart: BodyPart = .chest
    @State private var editing: ExerciseDraft?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if wide {
                HStack(alignment: .top, spacing: 20) { profileForm; measurements }
            } else {
                profileForm; measurements
            }
            defaults
        }
        .onAppear(perform: fill)
        .onChange(of: store.journal.profile) { _, _ in fill() }
        .sheet(item: Binding(get: { measuring.map { IdentifiedDate(date: $0) } }, set: { measuring = $0?.date })) {
            MeasurementSheet(date: $0.date).gymSheet(width: 460)
        }
        .sheet(item: $editing) { ExerciseEditor(draft: $0).gymSheet(width: 530) }
    }

    private func fill() {
        let pr = store.journal.profile
        height = pr.height; experience = pr.experience; goals = pr.goals; equipment = pr.equipment; pain = pr.painNote
    }

    private var profileForm: some View {
        VStack(alignment: .leading, spacing: 18) {
            PanelTitle("Training profile")
            HStack(alignment: .top, spacing: 12) {
                LabeledField(title: "Height", hint: "cm") {
                    NumberField(placeholder: "", value: $height, range: 50...260)
                }
                LabeledField(title: "Training experience") {
                    TextField("About 2.5 years", text: $experience).fieldBox()
                }
            }
            LabeledField(title: "Goals") { MultilineField(text: $goals) }
            LabeledField(title: "Equipment notes") { MultilineField(text: $equipment) }
            LabeledField(title: "Injuries or discomfort") { MultilineField(text: $pain) }
            Button("Save profile", action: save).buttonStyle(PrimaryButtonStyle())
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    private func save() {
        if let h = height, !(50...260).contains(h) { store.notify("Enter a height between 50 and 260 cm."); return }
        let ok = store.change { j in
            j.profile.height = height
            j.profile.experience = String(experience.trimmingCharacters(in: .whitespacesAndNewlines).prefix(100))
            j.profile.goals = goals.trimmingCharacters(in: .whitespacesAndNewlines)
            j.profile.equipment = equipment.trimmingCharacters(in: .whitespacesAndNewlines)
            j.profile.painNote = pain.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if ok { store.notify("Profile saved.") }
    }

    private var measurements: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelTitle(title: "Measurements") { Button("Add check-in ↗") { measuring = Day.today }.buttonStyle(TextButtonStyle(size: 13)) }
            HStack {
                Text("Starting weight · undated").font(.gym(12)).foregroundStyle(p.secondary)
                Spacer()
                Text("\(store.journal.profile.baselineWeight.map(Core.format) ?? "—") kg").font(.gym(16, .semibold)).foregroundStyle(p.text)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.soft))
            .padding(.bottom, 8)
            let list = store.journal.measurements.sorted { $0.date > $1.date }
            if list.isEmpty {
                Text("No measurements yet.").font(.gym(13)).foregroundStyle(p.secondary).padding(.vertical, 14)
            }
            ForEach(list) { m in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Day.medium(m.date)).font(.gym(14)).foregroundStyle(p.text)
                        Text([m.waist.map { "Waist \(Core.format($0)) cm" }, m.arm.map { "Arm \(Core.format($0)) cm" }].compactMap { $0 }.joined(separator: " · ").nonEmpty ?? "Bodyweight check-in")
                            .font(.gym(11)).foregroundStyle(p.secondary)
                    }
                    Spacer()
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(Core.format(m.weight)).font(.gym(18, .semibold)).monospacedDigit().foregroundStyle(p.text)
                        Text("kg").font(.gym(11)).foregroundStyle(p.secondary)
                    }
                    Button("Edit") { measuring = m.date }.buttonStyle(SecondaryButtonStyle(compact: true))
                }
                .padding(.vertical, 12)
                .overlay(alignment: .top) { Rectangle().fill(p.line).frame(height: 1) }
            }
            Text("Weight in kg. Optional waist and arm measurements in cm.").font(.gym(12)).foregroundStyle(p.secondary).padding(.top, 12)
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    private var defaults: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelTitle("Default exercises", subtitle: "Added when you select a body part for a workout.")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(BodyPart.allCases) { part in
                        let on = part == templatePart
                        Button(part.name) { templatePart = part }
                            .font(.gym(13, on ? .semibold : .regular))
                            .foregroundStyle(on ? p.navActiveText : p.secondary)
                            .padding(.horizontal, 13).padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(on ? p.navActive : p.soft))
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            .padding(.bottom, 8)
            let list = store.journal.templates(for: templatePart)
            if list.isEmpty {
                Text("Add your usual exercises for \(templatePart.name.lowercased()).").font(.gym(13)).foregroundStyle(p.secondary).padding(.vertical, 14)
            }
            ForEach(list) { t in
                HStack(spacing: Metrics.isCompact ? 11 : 16) {
                    ExerciseArt(name: t.name, part: templatePart, size: Metrics.isCompact ? 59 : 72)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(t.name).font(.gym(14)).foregroundStyle(p.text)
                        Text(t.unit.label).font(.gym(11)).foregroundStyle(p.secondary)
                    }
                    Spacer(minLength: 0)
                    Button("Edit") { editing = ExerciseDraft(template: t, part: templatePart) }.buttonStyle(SecondaryButtonStyle(compact: true))
                    Button {
                        store.change { j in j.templates?[templatePart.rawValue]?.removeAll { $0.id == t.id } }
                    } label: { Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).frame(width: 30, height: 32) }
                    .buttonStyle(.plain).foregroundStyle(p.secondary)
                    .accessibilityLabel("Remove \(t.name) default")
                }
                .padding(.vertical, 14)
                .overlay(alignment: .top) { Rectangle().fill(p.line).frame(height: 1) }
            }
            Button("Add default exercise ＋") { editing = ExerciseDraft(template: nil, part: templatePart) }
                .buttonStyle(TextButtonStyle(size: 13)).padding(.top, 10)
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }
}

struct IdentifiedDate: Identifiable { var date: String; var id: String { date } }

extension String { var nonEmpty: String? { isEmpty ? nil : self } }

struct MeasurementSheet: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    @Environment(\.dismiss) private var dismiss
    @State var date: String
    @State private var day = Date()
    @State private var weight: Double?
    @State private var waist: Double?
    @State private var arm: Double?
    @State private var error = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Add measurement").font(.gym(22, .bold)).foregroundStyle(p.text)
                    Spacer()
                    IconButton(label: "Close check-in") { dismiss() }
                }
                LabeledField(title: "Date") {
                    DatePicker("Date", selection: $day, in: ...Date(), displayedComponents: .date).labelsHidden()
                        .onChange(of: day) { _, d in load(Day.key(d)) }
                }
                LabeledField(title: "Bodyweight", hint: "kg") { NumberField(placeholder: "", value: $weight, range: 20...400) }
                HStack(alignment: .top, spacing: 12) {
                    LabeledField(title: "Waist", hint: "cm · optional") { NumberField(placeholder: "", value: $waist, range: 0.1...300) }
                    LabeledField(title: "Arm", hint: "cm · optional") { NumberField(placeholder: "", value: $arm, range: 0.1...300) }
                }
                if !error.isEmpty { Text(error).font(.gym(13)).foregroundStyle(Color(hex: 0xff8a7a)) }
                Button("Save check-in", action: save).buttonStyle(PrimaryButtonStyle(fullWidth: true)).keyboardShortcut(.defaultAction)
            }
            .padding(Metrics.isCompact ? 18 : 28)
        }
        .keyboardDoneButton()
        .background(p.panel)
        .onAppear { day = Day.date(date) ?? Date(); load(date) }
    }

    private func load(_ key: String) {
        date = key
        let m = store.journal.measurements.first { $0.date == key }
        weight = m?.weight; waist = m?.waist; arm = m?.arm
    }

    private func save() {
        guard let w = weight, (20...400).contains(w) else { error = "Enter a bodyweight between 20 and 400 kg."; return }
        for v in [waist, arm].compactMap({ $0 }) where !(v > 0 && v <= 300) { error = "Enter measurements up to 300 cm."; return }
        let d = Day.key(day)
        let ok = store.change { j in
            j.measurements.removeAll { $0.date == d }
            j.measurements.append(Measurement(date: d, weight: w, waist: waist, arm: arm))
        }
        if ok { store.notify("Check-in saved."); dismiss() }
    }
}

struct ResolveSheet: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    @Environment(\.dismiss) private var dismiss
    var item: ReviewItem
    @State private var day = Date()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Confirm workout date").font(.gym(22, .bold)).foregroundStyle(p.text)
                Spacer()
                IconButton(label: "Close date confirmation") { dismiss() }
            }
            Text("\(item.setCount) recovered \(item.setCount == 1 ? "set was" : "sets were") reported \(Day.long(item.reportedDate)). Choose the workout date you remember. The original report will be preserved.")
                .font(.gym(13)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true)
            LabeledField(title: "Workout date") {
                DatePicker("Workout date", selection: $day, displayedComponents: .date).labelsHidden()
            }
            Button("Confirm date") {
                if store.change({ try Core.resolveReview(&$0, id: item.id, date: Day.key(day)) }) {
                    store.notify("Date confirmed. These sets now appear in your totals.")
                    dismiss()
                }
            }
            .buttonStyle(PrimaryButtonStyle(fullWidth: true))
            Spacer(minLength: 0)
        }
        .padding(Metrics.isCompact ? 18 : 28)
        .background(p.panel)
        .onAppear { day = Day.date(item.reportedDate) ?? Date() }
    }
}
