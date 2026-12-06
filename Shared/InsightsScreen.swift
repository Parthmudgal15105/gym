import SwiftUI

enum InsightRange: String, CaseIterable, Identifiable {
    case all, month, days90
    var id: String { rawValue }
    var label: String { switch self { case .all: "All time"; case .month: "Calendar month"; case .days90: "Last 90 days" } }
}

struct InsightsScreen: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.palette) private var p
    var wide: Bool
    @AppStorage("gym-insight-range") private var range: InsightRange = .all
    @State private var part: BodyPart = .chest
    @State private var exerciseName = ""
    @State private var unit: WeightUnit = .kg
    @State private var resolving: ReviewItem?
    @State private var measuring = false

    private var bounds: (from: String, to: String) {
        let today = Day.today
        switch range {
        case .all: return ("", today)
        case .days90: return (Day.adding(-89, to: today), today)
        case .month:
            let lastDay = Day.calendar.range(of: .day, in: .month, for: store.viewMonth)!.count
            let end = store.monthKey + String(format: "-%02d", lastDay)
            return (store.monthKey + "-01", min(end, today))
        }
    }

    struct Choice: Identifiable { var name: String; var muscle: BodyPart; var dates: Set<String>; var complete: Set<String>; var id: String { name } }

    private var choices: [Choice] {
        var map: [String: Choice] = [:]
        var order: [String] = []
        for s in Core.activeSessions(store.journal, from: bounds.from, to: bounds.to) {
            for e in s.exercises where !e.recordedSets.isEmpty {
                if map[e.name] == nil { map[e.name] = Choice(name: e.name, muscle: e.muscle, dates: [], complete: []); order.append(e.name) }
                map[e.name]!.dates.insert(s.date)
                if e.sets.contains(where: { $0.reps != nil && ($0.unit == .bodyweight || $0.load != nil) }) { map[e.name]!.complete.insert(s.date) }
            }
        }
        return order.compactMap { map[$0] }.sorted {
            $0.complete.count != $1.complete.count ? $0.complete.count > $1.complete.count
                : $0.dates.count != $1.dates.count ? $0.dates.count > $1.dates.count : $0.name < $1.name
        }
    }

    var body: some View {
        let sessions = Core.activeSessions(store.journal, from: bounds.from, to: bounds.to)
        let summary = Core.summarize(store.journal, from: bounds.from, to: bounds.to)
        VStack(alignment: .leading, spacing: wide ? 20 : 16) {
            HStack {
                Spacer()
                SelectMenu(options: InsightRange.allCases, selection: $range) { $0.label }.frame(width: 190)
                    .accessibilityLabel("Insight period")
            }
            StatRow(items: [
                StatCard(label: "WORKOUT DAYS", value: "\(summary.days)", unit: "days", accent: statAccents[0]),
                StatCard(label: "SETS RECORDED", value: "\(summary.sets)", unit: "sets", accent: statAccents[1]),
                StatCard(label: "EXERCISES LOGGED", value: "\(summary.exercises)", unit: "exercises", accent: statAccents[2]),
            ])
            progressPanel
            bodyPartPanel(summary)
            if wide {
                HStack(alignment: .top, spacing: 20) { weeklyPanel(sessions); weightPanel }
            } else {
                weeklyPanel(sessions); weightPanel
            }
            notesPanel(sessions)
            if !store.journal.review.isEmpty { reviewPanel }
        }
        .sheet(item: $resolving) { ResolveSheet(item: $0).gymSheet(width: 460) }
        .sheet(isPresented: $measuring) { MeasurementSheet(date: Day.today).gymSheet(width: 460) }
    }

    // MARK: Exercise progress

    private var progressPanel: some View {
        let all = choices
        let available = BodyPart.allCases.filter { p in all.contains { $0.muscle == p } }
        let activePart = available.contains(part) ? part : (available.first ?? .chest)
        let list = all.filter { $0.muscle == activePart }
        let activeName = list.contains { $0.name == exerciseName } ? exerciseName : (list.first?.name ?? "")
        let units = unitsFor(activeName)
        let activeUnit = units.contains(unit) ? unit : (units.first ?? .kg)
        return VStack(alignment: .leading, spacing: 0) {
            PanelTitle(title: "Exercise progress") {
                if units.count > 1 {
                    SelectMenu(options: units, selection: Binding(get: { activeUnit }, set: { unit = $0 })) { $0.label }.frame(width: 140)
                        .accessibilityLabel("Weight unit")
                }
            }
            VStack(alignment: .leading, spacing: 16) {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(BodyPart.allCases) { bp in
                        let count = all.filter { $0.muscle == bp }.count
                        let on = bp == activePart
                        Button { part = bp; exerciseName = "" } label: {
                            HStack(spacing: 9) {
                                Text(bp.name).font(.gym(13, .medium))
                                Text("\(count)").font(.gym(11)).monospacedDigit().frame(minWidth: 19, minHeight: 19)
                                    .background(RoundedRectangle(cornerRadius: 5).fill(on ? Color(hex: 0xffd60a, opacity: 0.13) : Color(hex: 0x888888, opacity: 0.13)))
                                    .foregroundStyle(on ? p.chosenText : p.secondary)
                            }
                            .foregroundStyle(on ? p.chosenText : p.text)
                            .padding(.horizontal, 12).frame(minHeight: 40)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? p.chosen : p.soft))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? Color(hex: 0x9c8738) : p.line))
                        }
                        .buttonStyle(.plain)
                        .disabled(count == 0)
                        .opacity(count == 0 ? 0.35 : 1)
                        .accessibilityLabel("\(bp.name), \(plural(count, "exercise"))")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                if list.isEmpty {
                    Text("No exercises logged for this period.").font(.gym(13)).foregroundStyle(p.secondary)
                        .frame(maxWidth: .infinity).padding(20)
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(p.line, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: wide ? 2 : 1), spacing: Metrics.isCompact ? 8 : 10) {
                        ForEach(list) { c in
                            let on = c.name == activeName
                            Button { exerciseName = c.name } label: {
                                HStack(spacing: 13) {
                                    ExerciseArt(name: c.name, part: c.muscle, size: Metrics.isCompact ? 58 : 66, radius: 9)
                                    VStack(alignment: .leading, spacing: 7) {
                                        Text(c.name).font(.gym(14, .medium)).foregroundStyle(p.text).multilineTextAlignment(.leading)
                                        Text(plural(c.dates.count, "workout")).font(.gym(11)).foregroundStyle(p.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    ZStack {
                                        Circle().fill(on ? Color(hex: 0xffd60a) : .clear)
                                        Circle().strokeBorder(on ? Color(hex: 0xffd60a) : Color(hex: 0x888888, opacity: 0.53))
                                        if on { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(hex: 0x1c1c1e)) }
                                    }
                                    .frame(width: 20, height: 20)
                                }
                                .padding(EdgeInsets(top: 9, leading: 9, bottom: 9, trailing: 13))
                                .frame(minHeight: Metrics.isCompact ? 76 : 87)
                                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(on ? p.activeFill : p.soft))
                                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(on ? p.activeBorder : p.line))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
            }
            .padding(.bottom, 22)
            Rectangle().fill(p.line).frame(height: 1).padding(.bottom, 22)
            progressDetail(name: activeName, unit: activeUnit)
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    private func unitsFor(_ name: String) -> [WeightUnit] {
        var seen: [WeightUnit] = []
        for s in Core.activeSessions(store.journal, from: bounds.from, to: bounds.to) {
            for e in s.exercises where e.name == name { for t in e.sets where !seen.contains(t.unit) { seen.append(t.unit) } }
        }
        return seen
    }

    private func progressDetail(name: String, unit: WeightUnit) -> some View {
        let exercise = store.journal.sessions.flatMap(\.exercises).first { $0.name == name }
        let points = name.isEmpty ? [] : Core.exerciseHistory(store.journal, name: name, unit: unit, from: bounds.from, to: bounds.to)
        let visual = Group {
            if wide {
                VStack(alignment: .leading, spacing: 0) {
                    ExerciseArt(name: exercise == nil ? "" : name, part: exercise?.muscle, size: 230, radius: 0)
                    identity(exercise, name).padding(EdgeInsets(top: 4, leading: 19, bottom: 20, trailing: 19))
                }
                .frame(width: 230)
            } else {
                HStack(spacing: 0) {
                    ExerciseArt(name: exercise == nil ? "" : name, part: exercise?.muscle, size: 120, radius: 0)
                    identity(exercise, name).padding(13)
                    Spacer(minLength: 0)
                }
            }
        }
        .background(Color(hex: 0x232325))
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(Color.white.opacity(0.04)))

        let data = Group {
            if points.isEmpty {
                Text(exercise != nil ? "Add the missing weight or reps to view progress." : "No exercises logged for this period.")
                    .font(.gym(13)).foregroundStyle(p.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 120).padding(20)
                    .background(RoundedRectangle(cornerRadius: 12).fill(p.soft))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(p.line))
            } else {
                progressNumbers(points, unit: unit)
            }
        }
        return Group {
            if wide { HStack(alignment: .top, spacing: 32) { visual; data.frame(maxWidth: .infinity) } }
            else { VStack(alignment: .leading, spacing: 22) { visual; data } }
        }
    }

    private func identity(_ exercise: Exercise?, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let exercise { Pill(exercise.muscle, size: 11) }
            Text(exercise == nil ? "Exercise progress" : name).font(.gym(Metrics.isCompact ? 14 : 15, .semibold)).foregroundStyle(Color(hex: 0xf5f5f7))
        }
    }

    private func progressNumbers(_ points: [ProgressPoint], unit: WeightUnit) -> some View {
        let bw = unit == .bodyweight
        let value: (ProgressPoint) -> Double = { bw ? Double($0.reps) : ($0.load ?? 0) }
        let last = points.last!, first = points.first!
        let delta = value(last) - value(first)
        let best = points.map(value).max() ?? 0
        let suffix = bw ? "reps" : unit.rawValue
        let comparison = points.count > 1 ? "\(delta > 0 ? "+" : "")\(Core.format(delta)) \(suffix) since \(Day.short(first.date))" : Day.medium(first.date)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                metric("Latest", Core.format(value(last)), suffix)
                metric("Best", Core.format(best), suffix)
                metric("Workouts", "\(points.count)", nil)
            }
            .padding(.bottom, 18)
            .overlay(alignment: .bottom) { Rectangle().fill(p.line).frame(height: 1) }
            Text(comparison).font(.gym(12)).foregroundStyle(delta > 0 ? p.positive : p.secondary).padding(.top, 16).padding(.bottom, 8)
            TrendChart(points: points.map { TrendChart.Point(date: $0.date, value: value($0), detail: "\($0.reps) reps") })
            Text(bw ? "Most reps per workout" : "Heaviest set per workout").font(.gym(11)).foregroundStyle(p.secondary).padding(.top, 16)
        }
    }

    private func metric(_ label: String, _ value: String, _ unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(label).font(.gym(12)).foregroundStyle(p.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.gym(Metrics.isCompact ? 26 : 31, .semibold)).monospacedDigit().foregroundStyle(p.text)
                if let unit { Text(unit).font(.gym(11)).foregroundStyle(p.secondary) }
            }
            .lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Body parts

    private func bodyPartPanel(_ summary: Summary) -> some View {
        let most = summary.parts.values.max() ?? 0
        let columns = Array(repeating: GridItem(.flexible(), spacing: Metrics.isCompact ? 9 : 12), count: wide ? 7 : 2)
        return VStack(alignment: .leading, spacing: 0) {
            PanelTitle("Body parts")
            LazyVGrid(columns: columns, spacing: Metrics.isCompact ? 9 : 12) {
                ForEach(BodyPart.allCases) { part in
                    let n = summary.parts[part] ?? 0
                    let track = GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(p.line)
                            Capsule().fill(part.colors.fg).frame(width: most > 0 ? geo.size.width * CGFloat(n) / CGFloat(most) : 0)
                        }
                    }.frame(height: 3)
                    let copy = VStack(alignment: .leading, spacing: 8) {
                        Text(part.name).font(.gym(12, .medium)).foregroundStyle(n > 0 ? p.text : p.secondary)
                        HStack(alignment: .firstTextBaseline, spacing: 5) {
                            Text("\(n)").font(.gym(wide ? 25 : 22, .semibold)).monospacedDigit().foregroundStyle(n > 0 ? p.text : p.secondary)
                            Text(n == 1 ? "day" : "days").font(.gym(10)).foregroundStyle(p.secondary)
                        }
                    }
                    Group {
                        if wide {
                            VStack(alignment: .leading, spacing: 11) {
                                ExerciseArt(part: part, representative: true, size: nil, radius: 9).opacity(n > 0 ? 1 : 0.45)
                                copy.padding(.horizontal, 6)
                                track.padding(.horizontal, 6)
                            }
                            .padding(EdgeInsets(top: 7, leading: 7, bottom: 13, trailing: 7))
                        } else {
                            VStack(spacing: 8) {
                                HStack(spacing: 8) {
                                    ExerciseArt(part: part, representative: true, size: 62, radius: 9).opacity(n > 0 ? 1 : 0.45)
                                    copy
                                    Spacer(minLength: 0)
                                }
                                track
                            }
                            .padding(7)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.soft))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(p.line))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(part.name), \(plural(n, "day"))")
                }
            }
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    // MARK: Weekly / bodyweight / notes

    private func weeklyPanel(_ sessions: [Session]) -> some View {
        let latest = sessions.map(\.date).max() ?? bounds.to
        let weekday = (Day.calendar.component(.weekday, from: Day.date(latest)!) + 5) % 7
        let end = Day.adding(-weekday, to: latest)
        let weeks: [(date: String, count: Int)] = (0..<6).map { i in
            let start = Day.adding(-(5 - i) * 7, to: end)
            let stop = Day.adding(6, to: start)
            return (start, Set(sessions.filter { $0.date >= start && $0.date <= stop }.map(\.date)).count)
        }
        return VStack(alignment: .leading, spacing: 0) {
            PanelTitle("Workout days per week")
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(weeks, id: \.date) { w in
                    VStack(spacing: 8) {
                        Text("\(w.count)").font(.gym(11)).monospacedDigit().foregroundStyle(p.secondary)
                        UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5)
                            .fill(LinearGradient(colors: [Color(hex: 0xffd60a), Color(hex: 0xb89a10)], startPoint: .top, endPoint: .bottom))
                            .frame(maxWidth: 40).frame(height: max(2, CGFloat(w.count) / 7 * 125))
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Week of \(Day.short(w.date)): \(plural(w.count, "workout day"))")
                }
            }
            .frame(height: 170, alignment: .bottom)
            .overlay(alignment: .bottom) { Rectangle().fill(p.line).frame(height: 1) }
            HStack(spacing: 8) {
                ForEach(weeks, id: \.date) { w in Text(Day.short(w.date)).font(.gym(10)).foregroundStyle(p.secondary).frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.7) }
            }
            .padding(.top, 10)
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    private var weightPanel: some View {
        let ms = store.journal.measurements.filter { $0.date >= bounds.from && $0.date <= bounds.to }.sorted { $0.date < $1.date }
        return VStack(alignment: .leading, spacing: 0) {
            PanelTitle(title: "Bodyweight") { Button("Add check-in ↗") { measuring = true }.buttonStyle(TextButtonStyle(size: 13)) }
            if let last = ms.last {
                weightValue(Core.format(last.weight), "kg · " + Day.short(last.date))
                TrendChart(points: ms.map { TrendChart.Point(date: $0.date, value: $0.weight, detail: "kg") }).padding(.top, 14)
            } else {
                weightValue(store.journal.profile.baselineWeight.map(Core.format) ?? "—", "kg · undated")
                Text("Add a measurement to track changes.").font(.gym(13)).foregroundStyle(p.secondary).padding(.top, 10)
            }
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    private func weightValue(_ v: String, _ caption: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(v).font(.gym(34, .semibold)).monospacedDigit().foregroundStyle(p.text)
            Text(caption).font(.gym(12)).foregroundStyle(p.secondary)
        }
    }

    private func notesPanel(_ sessions: [Session]) -> some View {
        let pain = sessions.flatMap { s in s.exercises.filter(\.pain).map { (date: s.date, e: $0) } }.sorted { $0.date > $1.date }
        return VStack(alignment: .leading, spacing: 0) {
            PanelTitle("Training notes")
            VStack(alignment: .leading, spacing: 0) {
                if pain.isEmpty { noteItem(nil, "No discomfort logged.", nil) }
                ForEach(Array(pain.prefix(3).enumerated()), id: \.offset) { _, item in
                    noteItem("Discomfort · \(item.e.name)", item.e.notes.isEmpty ? "Discomfort was noted for this exercise." : item.e.notes, Day.medium(item.date))
                }
                noteItem("Goals", store.journal.profile.goals.isEmpty ? "No goals added." : store.journal.profile.goals, nil)
            }
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }

    private func noteItem(_ title: String?, _ body: String, _ date: String?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if let title { Text(title).font(.gym(13, .semibold)).foregroundStyle(p.text) }
            Text(body).font(.gym(13)).foregroundStyle(p.secondary).fixedSize(horizontal: false, vertical: true)
            if let date { Text(date).font(.gym(11)).foregroundStyle(p.secondary.opacity(0.8)) }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(p.line).frame(height: 1) }
    }

    // MARK: Review

    private var reviewPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            PanelTitle("Confirm workout dates", subtitle: "Confirm dates to include these sets in your stats.")
            ForEach(store.journal.review) { r in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(r.title).font(.gym(14, .semibold)).foregroundStyle(p.text)
                        Spacer()
                        Text(r.resolvedDate.map { "Assigned to " + Day.short($0) } ?? (!r.exercises.isEmpty ? "Date uncertain" : r.kind == "plan" ? "Plan, not completed" : "Unclear report"))
                            .font(.gym(11)).foregroundStyle(p.secondary)
                    }
                    Text("Reported \(Day.medium(r.reportedDate))" + (r.exercises.isEmpty ? "" : " · \(r.setCount) confirmed sets"))
                        .font(.gym(12)).foregroundStyle(p.secondary)
                    if !r.exercises.isEmpty {
                        FlowLayout(spacing: 6, lineSpacing: 6) { ForEach(r.exercises) { Pill(text: "\($0.name) · \($0.sets.count) sets", size: 10) } }
                    }
                    DisclosureGroup {
                        Text(r.notes).font(.gym(12)).foregroundStyle(p.secondary).padding(.top, 6).frame(maxWidth: .infinity, alignment: .leading)
                    } label: { Text("Original notes").font(.gym(12)).foregroundStyle(p.secondary) }
                    .tint(p.secondary)
                    if !r.exercises.isEmpty && r.resolvedDate == nil {
                        Button("Confirm workout date ↗") { resolving = r }.buttonStyle(TextButtonStyle(size: 13))
                    }
                }
                .padding(.vertical, 14)
                .overlay(alignment: .top) { Rectangle().fill(p.line).frame(height: 1) }
            }
        }
        .panel(padding: Metrics.isCompact ? 18 : 24)
    }
}

/// Small labelled bar chart for the last eight values, as in the web app's trend view.
struct TrendChart: View {
    @Environment(\.palette) private var p
    struct Point: Identifiable { var date: String; var value: Double; var detail: String; var id: String { date } }
    var points: [Point]

    var body: some View {
        let list = Array(points.suffix(8))
        let maxV = max(list.map(\.value).max() ?? 1, 1)
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(list) { pt in
                    VStack(spacing: 8) {
                        Text(Core.format(pt.value)).font(.gym(12, .semibold)).monospacedDigit().foregroundStyle(p.accentText).lineLimit(1).minimumScaleFactor(0.7)
                        UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5)
                            .fill(LinearGradient(colors: [Color(hex: 0xffd60a), Color(hex: 0x6b5a0c)], startPoint: .top, endPoint: .bottom))
                            .frame(maxWidth: 36).frame(height: max(3, pt.value / maxV * 100))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(minHeight: 133, alignment: .bottom)
            .overlay(alignment: .bottom) { Rectangle().fill(p.line).frame(height: 1) }
            HStack(alignment: .top, spacing: 10) {
                ForEach(list) { pt in
                    VStack(spacing: 2) {
                        Text(Day.short(pt.date)).font(.gym(10)).foregroundStyle(p.secondary)
                        Text(pt.detail).font(.gym(9)).foregroundStyle(p.secondary.opacity(0.75))
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(list.map { "\(Day.short($0.date)): \(Core.format($0.value))" }.joined(separator: ", "))
    }
}
