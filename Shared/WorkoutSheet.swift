import SwiftUI

struct WorkoutSheet: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    @Environment(\.dismiss) private var dismiss
    let date: String

    @State private var expanded: Set<String> = []
    @State private var draftRows: [String: Int] = [:]
    @State private var notes = ""
    @State private var notesOpen = false
    @State private var editing: ExerciseDraft?
    @State private var pending: PendingConfirm?
    @FocusState private var notesFocused: Bool
    @State private var keyboardShown = false

    private var session: Session? { store.session(date) }

    var body: some View {
        let s = session
        let parts = s?.parts ?? []
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        Text(Day.full(date)).font(.gym(12, .semibold)).tracking(1.6).foregroundStyle(p.secondary)
                        Spacer()
                        IconButton(label: "Close workout") { dismiss() }
                    }
                    HStack(alignment: .firstTextBaseline) {
                        Text("Workout").font(.gym(Metrics.isCompact ? 26 : 28, .bold)).tracking(-0.6).foregroundStyle(p.text)
                        Spacer()
                        Text(store.saveFailed ? "Not saved" : "Saved").font(.gym(11)).foregroundStyle(p.secondary)
                    }
                    .padding(.top, 4).padding(.bottom, 16)
                    if let s, !s.exercises.isEmpty {
                        Text("\(plural(s.exercises.count, "exercise")) · \(s.recordedSetCount) sets logged")
                            .font(.gym(12)).foregroundStyle(p.secondary).padding(.bottom, 16)
                    }
                    Rectangle().fill(p.line).frame(height: 1).padding(.bottom, 18)
                    partGrid(parts)
                    HStack {
                        Spacer()
                        Button("Edit defaults ↗") {
                            dismiss()
                            store.page = .profile
                        }
                        .buttonStyle(TextButtonStyle(size: 12))
                    }
                    .padding(.top, 12)
                    Rectangle().fill(p.line).frame(height: 1).padding(.vertical, 20)
                    HStack {
                        Text("Exercises").font(.gym(18, .semibold)).foregroundStyle(p.text)
                        Spacer()
                        Button("Add exercise ＋") { editing = ExerciseDraft.new(for: date, store: store) }.buttonStyle(TextButtonStyle(size: 14))
                    }
                    let exercises = s?.exercises ?? []
                    if exercises.isEmpty {
                        Text("No exercises added.").font(.gym(13)).foregroundStyle(p.secondary)
                            .frame(maxWidth: .infinity).padding(.vertical, 28)
                            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(p.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                            .padding(.top, 15)
                    }
                    ForEach(Array(exercises.enumerated()), id: \.element.id) { i, e in
                        exerciseCard(e, position: i).padding(.top, 13)
                    }
                    Rectangle().fill(p.line).frame(height: 1).padding(.top, 22).padding(.bottom, 18)
                    DisclosureGroup(isExpanded: $notesOpen) {
                        MultilineField(placeholder: "Finished early, missed calves, felt strong…", text: $notes, lines: 2)
                            .focused($notesFocused)
                            .padding(.top, 10)
                            .onChange(of: notesFocused) { _, focused in if !focused { saveNotes() } }
                    } label: {
                        Text("Workout notes").font(.gym(14)).foregroundStyle(p.secondary)
                    }
                    .tint(p.secondary)
                }
                .padding(Metrics.isCompact ? 18 : 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            if !keyboardShown {
            HStack {
                Text(parts.isEmpty ? "Select body parts" : plural(parts.count, "body part")).font(.gym(12)).foregroundStyle(p.secondary)
                Spacer()
                Button { saveNotes(); dismiss() } label: {
                    HStack(spacing: 10) { Text("Done"); Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, Metrics.isCompact ? 18 : 28).padding(.vertical, 14)
            .background(p.panel)
            .overlay(alignment: .top) { Rectangle().fill(p.line).frame(height: 1) }
            }
        }
        .trackKeyboard($keyboardShown)
        .background(p.panel)
        .onAppear {
            notes = session?.notes ?? ""
            notesOpen = !notes.isEmpty
            if let first = session?.exercises.first, first.sets.isEmpty { expanded.insert(first.id) }
        }
        .onDisappear { saveNotes() }
        .sheet(item: $editing) { draft in
            ExerciseEditor(draft: draft)
                .gymSheet(width: 530)
        }
        .confirm($pending)
        #if os(macOS)
        .frame(width: 800, height: 760)
        #endif
    }

    private func saveNotes() { store.setNotes(notes, on: date) }

    // MARK: Body parts

    private func partGrid(_ chosen: [BodyPart]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: Metrics.isCompact ? 8 : 9), count: Metrics.isCompact ? 4 : 7)
        return LazyVGrid(columns: columns, spacing: Metrics.isCompact ? 8 : 9) {
            ForEach(BodyPart.allCases) { part in
                let on = chosen.contains(part)
                Button { toggle(part) } label: {
                    VStack(spacing: 7) {
                        ExerciseArt(part: part, representative: true, size: nil, radius: 9)
                            .overlay(alignment: .topTrailing) {
                                ZStack {
                                    Circle().fill(on ? Color(hex: 0xffd60a) : Color(hex: 0x242426, opacity: 0.8))
                                    Circle().strokeBorder(on ? Color(hex: 0xffd60a) : Color(hex: 0x777777), lineWidth: 1)
                                    if on { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Color(hex: 0x1c1c1e)) }
                                }
                                .frame(width: 19, height: 19).padding(6)
                            }
                        Text(part.name).font(.gym(12, .medium)).lineLimit(1).minimumScaleFactor(0.8)
                            .foregroundStyle(on ? p.chosenText : p.text.opacity(0.8))
                    }
                    .padding(EdgeInsets(top: 5, leading: 5, bottom: 9, trailing: 5))
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(on ? p.chosen : p.raised))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(on ? Color(hex: 0xffd60a) : p.inputLine, lineWidth: on ? 1.5 : 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(part.name)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    private func toggle(_ part: BodyPart) {
        let s = session
        if let s, s.parts.contains(part), s.exercises.contains(where: { $0.muscle == part && !$0.sets.isEmpty }) {
            pending = PendingConfirm(title: "Remove \(part.name.lowercased()) from this workout?",
                                     message: "This also removes the recorded exercises and sets for this body part on this day. Your other days and defaults stay as they are.",
                                     actionLabel: "Remove") { withAnimation(.snappy) { store.togglePart(part, on: date) } }
        } else {
            withAnimation(.snappy) { store.togglePart(part, on: date) }
        }
    }

    // MARK: Exercise cards

    private func exerciseCard(_ e: Exercise, position: Int) -> some View {
        let isOpen = expanded.contains(e.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { if isOpen { expanded.remove(e.id) } else { expanded.insert(e.id) } }
            } label: {
                HStack(spacing: Metrics.isCompact ? 12 : 16) {
                    ExerciseArt(name: e.name, part: e.muscle, size: Metrics.isCompact ? 76 : 100, radius: 10)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(String(format: "EXERCISE %02d", position + 1)).font(.gym(9, .medium)).tracking(1.3).foregroundStyle(p.secondary)
                        Text(e.name).font(.gym(Metrics.isCompact ? 14 : 15, .semibold)).foregroundStyle(p.text).padding(.top, 6)
                            .multilineTextAlignment(.leading)
                        Text("\(e.muscle.name) · \(e.effectiveUnit.label)").font(.gym(12)).foregroundStyle(p.secondary).padding(.top, 5)
                        Text(e.sets.isEmpty ? "No sets logged" : e.sets.map(Core.setDescription).joined(separator: " · "))
                            .font(.gym(12)).foregroundStyle(e.sets.isEmpty ? p.secondary.opacity(0.7) : p.secondary)
                            .italic(e.sets.isEmpty)
                            .padding(.top, 8).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold)).foregroundStyle(p.secondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0)).frame(width: 24)
                }
                .padding(Metrics.isCompact ? 12 : 16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isOpen ? "Collapse sets" : "Expand to enter sets")
            if isOpen {
                Rectangle().fill(p.line).frame(height: 1)
                VStack(spacing: 8) {
                    let rows = max(e.sets.count, 1) + (draftRows[e.id] ?? 0)
                    ForEach(0..<rows, id: \.self) { i in setRow(e, index: i) }
                }
                .padding(.horizontal, Metrics.isCompact ? 12 : 18).padding(.top, 11)
                HStack {
                    Button("Add set ＋") { draftRows[e.id, default: 0] += 1 }.buttonStyle(SecondaryButtonStyle(compact: true))
                    Spacer()
                    Button("Notes & details") { editing = ExerciseDraft(exercise: e, date: date, store: store) }.buttonStyle(TextButtonStyle(size: 12))
                    Button("Remove") { remove(e) }.buttonStyle(TextButtonStyle(size: 12)).padding(.leading, 10)
                }
                .padding(.horizontal, Metrics.isCompact ? 12 : 18).padding(.top, 13).padding(.bottom, 15)
                .background(p.soft.opacity(0.0))
            }
            if e.pain || !e.notes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    if e.pain {
                        Text("Discomfort noted").font(.gym(11, .semibold)).foregroundStyle(Color(hex: 0xffb4a8))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: 0x4a2b28)))
                    }
                    if !e.notes.isEmpty { Text(e.notes).font(.gym(12)).foregroundStyle(p.secondary) }
                }
                .padding(.horizontal, Metrics.isCompact ? 12 : 18).padding(.bottom, 14)
            }
        }
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(p.raised))
        .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(p.inputLine))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private func setRow(_ e: Exercise, index i: Int) -> some View {
        let unit = e.effectiveUnit
        let set = i < e.sets.count ? e.sets[i] : nil
        return HStack(alignment: .bottom, spacing: Metrics.isCompact ? 8 : 12) {
            Text("\(i + 1)").font(.gym(13)).monospacedDigit().foregroundStyle(p.secondary).frame(width: 22, height: 42)
            VStack(alignment: .leading, spacing: 6) {
                Text(unit == .bodyweight ? "BODYWEIGHT" : unit.rawValue.uppercased()).font(.gym(9, .medium)).tracking(0.7).foregroundStyle(p.secondary)
                NumberField(placeholder: "—", value: Binding(get: { set?.load }, set: { v in
                    store.setValue(exercise: e.id, on: date, index: i, load: .some(v), reps: nil)
                    consumeDraft(e, index: i)
                }), range: 0...10000)
                .disabled(unit == .bodyweight)
                .accessibilityLabel("\(e.name) set \(i + 1) weight")
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("REPS").font(.gym(9, .medium)).tracking(0.7).foregroundStyle(p.secondary)
                NumberField(placeholder: "—", value: Binding(get: { set?.reps.map(Double.init) }, set: { v in
                    store.setValue(exercise: e.id, on: date, index: i, load: nil, reps: .some(v.map { Int($0) }))
                    consumeDraft(e, index: i)
                }), range: 1...1000, integer: true)
                .accessibilityLabel("\(e.name) set \(i + 1) reps")
            }
            Button { removeSet(e, index: i) } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(p.secondary).frame(width: 24, height: 42)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove set \(i + 1)")
        }
    }

    /// A draft row becomes a real set once a value is saved into it.
    private func consumeDraft(_ e: Exercise, index: Int) {
        guard let drafts = draftRows[e.id], drafts > 0, index >= max(e.sets.count, 1) else { return }
        let realAfter = index + 1
        let extra = max(0, max(e.sets.count, 1) + drafts - max(realAfter, 1))
        draftRows[e.id] = extra
    }

    private func removeSet(_ e: Exercise, index i: Int) {
        if i >= e.sets.count {
            if let d = draftRows[e.id], d > 0 { draftRows[e.id] = d - 1 }
            return
        }
        let apply = { store.updateExercise(e.id, on: date) { $0.sets.remove(at: i) } }
        if e.sets[i].isRecorded {
            pending = PendingConfirm(title: "Remove this set?", message: "The weight and reps for this set will be removed.", actionLabel: "Remove", action: apply)
        } else { apply() }
    }

    private func remove(_ e: Exercise) {
        let apply = { withAnimation(.snappy) { store.removeExercise(e.id, on: date) } }
        if !e.sets.isEmpty {
            pending = PendingConfirm(title: "Remove this exercise?", message: "The sets for \(e.name) on this day will be removed. Your default routine will stay as it is.", actionLabel: "Remove", action: apply)
        } else { apply() }
    }
}

extension View {
    /// Presents sheets with the right size on each platform.
    @ViewBuilder func gymSheet(width: CGFloat) -> some View {
        #if os(macOS)
        self.frame(width: width).frame(minHeight: 420)
        #else
        self.presentationDetents([.large]).presentationDragIndicator(.visible).presentationCornerRadius(22)
        #endif
    }
}
