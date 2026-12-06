import SwiftUI

struct CalendarScreen: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var wide: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: wide ? 20 : 16) {
            stats
            if wide {
                HStack(alignment: .top, spacing: 0) {
                    MonthGrid(wide: true).padding(24)
                    Rectangle().fill(p.line).frame(width: 1)
                    DayDetails(wide: true).padding(.horizontal, 21).padding(.vertical, 26)
                        .frame(width: 290).frame(maxHeight: .infinity, alignment: .top).background(p.details)
                }
                .fixedSize(horizontal: false, vertical: true)
                .background(p.panel)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(p.line))
            } else {
                VStack(spacing: 0) {
                    MonthGrid(wide: false).padding(.horizontal, 10).padding(.vertical, 18)
                    Rectangle().fill(p.line).frame(height: 1)
                    DayDetails(wide: false).padding(.horizontal, 15).padding(.vertical, 20).background(p.details)
                }
                .background(p.panel)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(p.line))
            }
        }
    }

    private var stats: some View {
        let today = Day.today
        let prefix = store.monthKey
        let lastDay = Day.calendar.range(of: .day, in: .month, for: store.viewMonth)!.count
        let end = prefix + String(format: "-%02d", lastDay)
        let to = min(end, today)
        let from = prefix + "-01"
        let summary = Core.summarize(store.journal, from: from, to: to)
        let sessions = Core.activeSessions(store.journal, from: from, to: to)
        let most = summary.parts.values.max() ?? 0
        let favorites = most > 0 ? BodyPart.allCases.filter { summary.parts[$0] == most } : []
        let streak = Core.longestStreak(sessions)
        return StatRow(items: [
            StatCard(label: "WORKOUT DAYS", value: "\(summary.days)", unit: "this month", accent: statAccents[0]),
            StatCard(label: "FAV BODY PART", value: favorites.first?.name ?? "—",
                     unit: favorites.isEmpty ? "this month" : plural(most, "day"),
                     caption: favorites.isEmpty ? "No workouts this month." : favorites.count > 1 ? "Tied with \(favorites.dropFirst().map(\.name).joined(separator: ", "))." : nil,
                     accent: statAccents[1]),
            StatCard(label: "LONGEST STREAK", value: "\(streak)", unit: streak == 1 ? "day in a row" : "days in a row", accent: statAccents[2]),
        ])
    }
}

struct MonthGrid: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var wide: Bool

    private var days: [String] {
        let first = store.viewMonth
        let weekday = (Day.calendar.component(.weekday, from: first) + 5) % 7 // Monday = 0
        let count = Day.calendar.range(of: .day, in: .month, for: first)!.count
        let total = Int((Double(weekday + count) / 7).rounded(.up)) * 7
        let start = Day.adding(-weekday, to: Day.key(first))
        return (0..<total).map { Day.adding($0, to: start) }
    }

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(store.viewMonth.formatted(.dateTime.month(.wide))).font(.gym(wide ? 24 : 22, .bold)).foregroundStyle(p.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(store.viewMonth.formatted(.dateTime.year())).font(.gym(wide ? 18 : 17)).foregroundStyle(p.secondary).fixedSize()
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Button("Today") { withAnimation(.snappy) { store.goToToday() } }.buttonStyle(SecondaryButtonStyle(compact: true)).fixedSize()
                    Button { withAnimation(.snappy) { store.moveMonth(-1) } } label: { Image(systemName: "chevron.left").frame(width: 14) }
                        .buttonStyle(SecondaryButtonStyle(compact: true)).accessibilityLabel("Previous month")
                        .keyboardShortcut(.leftArrow, modifiers: .command)
                    Button { withAnimation(.snappy) { store.moveMonth(1) } } label: { Image(systemName: "chevron.right").frame(width: 14) }
                        .buttonStyle(SecondaryButtonStyle(compact: true)).accessibilityLabel("Next month")
                        .keyboardShortcut(.rightArrow, modifiers: .command)
                }
            }
            Text(wide ? "Double-click a date to edit your workout." : "Double-tap a date to edit your workout.")
                .font(.gym(13)).foregroundStyle(p.secondary)
                .padding(.top, 10).padding(.bottom, 18)
                .padding(.horizontal, wide ? 0 : 4)
            let columns = Array(repeating: GridItem(.flexible(), spacing: wide ? 7 : 4), count: 7)
            LazyVGrid(columns: columns, spacing: wide ? 7 : 4) {
                ForEach(["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"], id: \.self) {
                    Text($0).font(.gym(wide ? 11 : 10, .medium)).tracking(1.2).foregroundStyle(p.secondary).padding(.bottom, 8)
                }
                ForEach(days, id: \.self) { date in DayCell(date: date, wide: wide) }
            }
            .gesture(DragGesture(minimumDistance: 30).onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                withAnimation(.snappy) { store.moveMonth(value.translation.width < 0 ? 1 : -1) }
            })
            legend.padding(.top, 16)
        }
    }

    private var legend: some View {
        FlowLayout(spacing: 12, lineSpacing: 8) {
            ForEach(BodyPart.allCases) { part in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2).fill(part.colors.fg).frame(width: 8, height: 8)
                    Text(part.name).font(.gym(11)).foregroundStyle(p.secondary)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct DayCell: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var date: String
    var wide: Bool

    var body: some View {
        let session = store.session(date)
        let parts = session?.parts ?? []
        let other = !date.hasPrefix(store.monthKey)
        let selected = date == store.selected
        let isToday = date == Day.today
        let number = Int(date.suffix(2)) ?? 0
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .top) {
                Text("\(number)")
                    .font(.gym(wide ? 12 : 11, isToday ? .bold : .regular)).monospacedDigit()
                    .foregroundStyle(isToday ? Color(hex: 0x1c1c1e) : (other ? p.secondary.opacity(0.6) : p.text.opacity(0.85)))
                    .frame(width: 21, height: 21)
                    .background(Circle().fill(isToday ? Color(hex: 0xffd60a) : .clear))
                Spacer(minLength: 0)
                if !parts.isEmpty { Circle().fill(Color(hex: 0xffd60a)).frame(width: 4, height: 4).padding(.top, 5).padding(.trailing, 2) }
            }
            ForEach(parts.prefix(2)) { part in
                Pill(part, size: wide ? 9 : 7.5).frame(maxWidth: .infinity, alignment: .leading)
            }
            if parts.count > 2 {
                Text("+\(parts.count - 2) more").font(.gym(wide ? 9 : 7.5)).foregroundStyle(p.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(wide ? 7 : 4)
        .frame(maxWidth: .infinity, minHeight: wide ? 90 : 76, maxHeight: wide ? 90 : 76, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(selected ? p.daySelected : other ? p.dayOther : p.day))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
            .strokeBorder(selected ? Color(hex: 0xffd60a) : other ? p.dayOtherLine : p.dayLine, lineWidth: selected ? 1.5 : 1))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { store.openWorkout(date) }
        .simultaneousGesture(TapGesture().onEnded { store.selected = date })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Day.full(date) + (parts.isEmpty ? ", no entry" : ", " + parts.map(\.name).joined(separator: ", ")))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Double-tap to select. Use the Open workout action to edit.")
        .accessibilityAction(named: "Open workout") { store.openWorkout(date) }
        .accessibilityAction { store.selected = date }
    }
}

struct DayDetails: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var wide: Bool

    var body: some View {
        let date = store.selected
        let s = store.session(date)
        let parts = s?.parts ?? []
        let logged = s?.exercises.filter { !$0.recordedSets.isEmpty } ?? []
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                Text(Day.heading(date)).font(.gym(wide ? 20 : 18, .bold)).foregroundStyle(p.text)
                Spacer(minLength: 0)
                if !wide { openButton }
            }
            Group {
                if let s, !parts.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            ExerciseArt(name: s.exercises.first?.name ?? "", part: parts.first, representative: true, size: wide ? 88 : 64)
                            VStack(alignment: .leading, spacing: 8) {
                                Text(parts.map(\.name).joined(separator: " + ")).font(.gym(14, .semibold)).foregroundStyle(p.text)
                                FlowLayout(spacing: 5, lineSpacing: 5) { ForEach(parts) { Pill($0, size: 10) } }
                            }
                        }
                        HStack(spacing: 0) {
                            summaryNumber(logged.count, "exercises logged")
                            summaryNumber(s.recordedSetCount, "sets recorded")
                        }
                        .padding(.vertical, 14)
                        .overlay(alignment: .top) { Rectangle().fill(p.line).frame(height: 1) }
                        .overlay(alignment: .bottom) { Rectangle().fill(p.line).frame(height: 1) }
                        ForEach(logged.prefix(3)) { e in
                            HStack(spacing: 10) {
                                ExerciseArt(name: e.name, part: e.muscle, size: 42, radius: 8)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(e.name).font(.gym(13, .semibold)).foregroundStyle(p.text).lineLimit(2)
                                    Text("\(plural(e.sets.count, "set")) · \(e.sets.first?.unit == .bodyweight ? "Bodyweight" : e.sets.first?.unit.label ?? "")")
                                        .font(.gym(11)).foregroundStyle(p.secondary)
                                }
                            }
                        }
                        if !s.notes.isEmpty {
                            Text(s.notes).font(.gym(12)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else {
                    if wide {
                        VStack(spacing: 15) {
                            ExerciseArt(size: 148, radius: 22)
                            Text("No workout logged").font(.gym(16, .semibold)).foregroundStyle(p.text)
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        HStack(spacing: 15) {
                            ExerciseArt(size: 64, radius: 12)
                            Text("No workout logged").font(.gym(15, .semibold)).foregroundStyle(p.text)
                        }
                    }
                }
            }
            .padding(.vertical, wide ? 19 : 14)
            if wide { openButton.frame(maxWidth: .infinity) }
            if store.pendingReviewSets > 0 {
                Button("Confirm \(store.pendingReviewSets) undated sets ↗") {
                    store.page = .insights
                }
                .buttonStyle(TextButtonStyle(size: 12))
                .padding(.top, 12)
            }
        }
    }

    private var openButton: some View {
        Button { store.openWorkout(store.selected) } label: {
            HStack(spacing: 10) { Text("Open workout"); Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .bold)) }
        }
        .buttonStyle(PrimaryButtonStyle(fullWidth: wide))
    }

    private func summaryNumber(_ n: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(n)").font(.gym(24, .semibold)).monospacedDigit().foregroundStyle(p.text)
            Text(label).font(.gym(11)).foregroundStyle(p.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Wraps children onto new lines like CSS `flex-wrap`.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? .infinity, subviews)
        let width = rows.map { $0.width }.max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + CGFloat(max(0, rows.count - 1)) * lineSpacing
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(bounds.width, subviews) {
            var x = bounds.minX
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row { var items: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }
    private func arrange(_ maxWidth: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for (i, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            let extra = rows[rows.count - 1].items.isEmpty ? size.width : size.width + spacing
            if rows[rows.count - 1].width + extra > maxWidth, !rows[rows.count - 1].items.isEmpty {
                rows.append(Row())
            }
            let last = rows.count - 1
            rows[last].width += rows[last].items.isEmpty ? size.width : size.width + spacing
            rows[last].height = max(rows[last].height, size.height)
            rows[last].items.append(i)
        }
        return rows
    }
}
