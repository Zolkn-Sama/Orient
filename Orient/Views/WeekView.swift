import SwiftData
import SwiftUI

/// Semaine : résumé, bandeau des 7 jours, grille habitudes × jours et détail du jour sélectionné.
struct WeekView: View {
    @Environment(AppModel.self) private var model
    @Environment(SheetRouter.self) private var router
    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)]) private var allHabits: [Habit]
    @Query(sort: \MoodEntry.day) private var moods: [MoodEntry]

    private var habits: [Habit] { allHabits.filter(model.matchesFilter) }
    @AppStorage(AppSettings.Key.firstWeekday, store: AppSettings.defaults) private var firstWeekday = 2
    @AppStorage(AppSettings.Key.accentHex, store: AppSettings.defaults) private var accentHex = "#34C759"

    /// Décalage en semaines par rapport à la semaine actuelle (0 = cette semaine).
    @State private var weekOffset = 0
    @State private var selectedDay: Date?
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var compact: Bool { sizeClass == .compact }

    private var calendar: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    var body: some View {
        let calendar = calendar
        let today = calendar.startOfDay(for: .now)
        let days = WeekData.days(offset: weekOffset, today: today, calendar: calendar)
        let data = WeekData(habits: habits, days: days, today: today, calendar: calendar)
        let accent = Color(hex: accentHex)
        let selected = selectedDay.flatMap { day in days.contains(day) ? day : nil } ?? (days.contains(today) ? today : days[0])

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                navigator(days: days, calendar: calendar)

                if !habits.isEmpty {
                    let previous = WeekData(habits: habits, days: WeekData.days(offset: weekOffset - 1, today: today, calendar: calendar),
                                            today: today, calendar: calendar)
                    let weekMoods = moods.filter { days.contains(calendar.startOfDay(for: $0.day)) }
                    let moodAverage = weekMoods.isEmpty ? nil : Double(weekMoods.map(\.rating).reduce(0, +)) / Double(weekMoods.count)
                    MaxSays(
                        pose: MaxLines.pose(forRate: data.rate),
                        text: MaxLines.weekComment(
                            rate: data.rate,
                            delta: data.rate.flatMap { r in previous.rate.map { r - $0 } },
                            perfectDays: data.perfectDays,
                            elapsedDays: data.elapsedDays,
                            isCurrentWeek: weekOffset == 0,
                            mood: moodAverage
                        ),
                        title: "Max fait le bilan"
                    )
                }

                if habits.isEmpty {
                    ContentUnavailableView("Aucune habitude", systemImage: "calendar",
                                           description: Text("Crée une habitude pour suivre ta semaine."))
                        .padding(.top, 60)
                } else {
                    summary(data, accent: accent)
                    dayStrip(data, selected: selected, accent: accent)
                    habitGrid(data, selected: selected, accent: accent)
                    ViewThatFits {
                        WeekLegend()
                        ScrollView(.horizontal, showsIndicators: false) { WeekLegend() }
                    }
                    DayDetail(day: selected, today: today, habits: data.plannedHabits(on: selected)) { habit in
                        model.toggle(habit, on: selected)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Navigation

    private func navigator(days: [Date], calendar: Calendar) -> some View {
        let first = days.first ?? .now
        let last = days.last ?? .now
        let weekNumber = calendar.component(.weekOfYear, from: first)
        let range = "\(first.formatted(.dateTime.day().month(.wide))) – \(last.formatted(.dateTime.day().month(.wide).year()))"

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(weekOffset == 0 ? "Cette semaine" : weekOffset == -1 ? "Semaine dernière" : "Semaine \(weekNumber)")
                    .font(.title2.weight(.bold))
                Text("Semaine \(weekNumber) · \(range)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ControlGroup {
                Button {
                    weekOffset -= 1
                    selectedDay = nil
                } label: { Image(systemName: "chevron.left") }
                .help("Semaine précédente")
                Button("Aujourd'hui") {
                    weekOffset = 0
                    selectedDay = nil
                }
                .disabled(weekOffset == 0)
                Button {
                    weekOffset += 1
                    selectedDay = nil
                } label: { Image(systemName: "chevron.right") }
                .disabled(weekOffset >= 0)
                .help("Semaine suivante")
            }
            .fixedSize()
        }
    }

    // MARK: - Résumé

    private func summary(_ data: WeekData, accent: Color) -> some View {
        let progress = Progression.compute(records: habits.map(\.record), asOf: .now, rules: AppSettings.freezeRules)
        let weekXP = data.days.reduce(0) { $0 + (progress.xpByDay[$1] ?? 0) }

        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: compact ? 2 : 4), spacing: 12) {
            WeekTile(title: "Réussite", symbol: "chart.pie.fill", tint: accent) {
                HStack(spacing: 10) {
                    RingView(fraction: data.rate ?? 0, color: accent, lineWidth: 6)
                        .frame(width: 38, height: 38)
                    Text(data.rate.map { "\(Int(($0 * 100).rounded())) %" } ?? "—")
                        .font(.title.weight(.bold))
                        .monospacedDigit()
                }
            }
            WeekTile(title: "Validées", symbol: "checkmark.circle.fill", tint: .blue) {
                Text("\(data.done)").font(.title.weight(.bold)).monospacedDigit()
                    + Text(" / \(data.planned)").font(.title3).foregroundColor(.secondary)
            }
            WeekTile(title: "Jours parfaits", symbol: "star.fill", tint: .yellow) {
                Text("\(data.perfectDays)").font(.title.weight(.bold)).monospacedDigit()
                    + Text(" / \(data.elapsedDays)").font(.title3).foregroundColor(.secondary)
            }
            WeekTile(title: "XP gagnée", symbol: "sparkles", tint: .purple) {
                Text("+\(weekXP)").font(.title.weight(.bold)).monospacedDigit()
            }
        }
    }

    // MARK: - Bandeau des jours

    private func dayStrip(_ data: WeekData, selected: Date, accent: Color) -> some View {
        HStack(spacing: 8) {
            ForEach(data.days, id: \.self) { day in
                let isToday = day == data.today
                let isSelected = day == selected
                let ratio = data.ratio(on: day)
                let isFuture = day > data.today

                Button {
                    selectedDay = day
                } label: {
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated)).capitalized)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isToday ? accent : .secondary)
                        Text(day.formatted(.dateTime.day()))
                            .font(.title3.weight(.bold))
                        ZStack {
                            RingView(fraction: isFuture ? 0 : (ratio ?? 0), color: accent, lineWidth: 4)
                            if let ratio, ratio >= 1, !isFuture {
                                Image(systemName: "star.fill").font(.caption2).foregroundStyle(.yellow)
                            } else if let ratio, !isFuture {
                                Text("\(Int((ratio * 100).rounded()))").font(.system(size: 9, weight: .semibold)).monospacedDigit()
                            }
                        }
                        .frame(width: 28, height: 28)
                    }
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isSelected ? accent.opacity(0.16) : Color.secondary.opacity(0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(isToday ? accent : .clear, lineWidth: 1.5)
                    )
                    .opacity(isFuture ? 0.5 : 1)
                    .contentShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .help(isToday ? "Aujourd'hui" : day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            }
        }
        .padding(.leading, compact ? 0 : WeekData.labelWidth + 8)
        .padding(.trailing, compact ? 0 : WeekData.scoreWidth + 8)
    }

    // MARK: - Grille

    private func habitGrid(_ data: WeekData, selected: Date, accent: Color) -> some View {
        VStack(spacing: 6) {
            ForEach(habits) { habit in
                let info = data.infos[habit.id] ?? StreakInfo()
                let label = Button {
                    router.detailHabit = habit
                } label: {
                    HabitWeekLabel(habit: habit, streak: info.current)
                }
                .buttonStyle(.plain)
                let cells = ForEach(data.days, id: \.self) { day in
                    WeekCell(
                        state: data.cellState(habit, on: day, frozen: info.frozenDays),
                        color: Color(hex: habit.colorHex),
                        isSelectedDay: day == selected,
                        isFuture: day > data.today,
                        isLocked: day < data.today,
                        tooltip: data.tooltip(habit, on: day, frozen: info.frozenDays)
                    ) {
                        model.toggle(habit, on: day)
                    }
                }
                let score = data.score(habit)
                let scoreView = VStack(alignment: .trailing, spacing: 3) {
                    Text("\(score.done)/\(score.planned)")
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(score.planned > 0 && score.done >= score.planned ? Color.green : .primary)
                    ProgressView(value: score.planned == 0 ? 0 : Double(score.done) / Double(score.planned))
                        .tint(Color(hex: habit.colorHex))
                        .frame(width: 50)
                }
                .frame(width: WeekData.scoreWidth, alignment: .trailing)

                Group {
                    if compact {
                        VStack(spacing: 8) {
                            HStack { label; scoreView }
                            HStack(spacing: 5) { cells }
                        }
                    } else {
                        HStack(spacing: 8) {
                            label.frame(width: WeekData.labelWidth, alignment: .leading)
                            cells
                            scoreView
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

// MARK: - Calculs

private struct WeekData {
    static let labelWidth: CGFloat = 210
    static let scoreWidth: CGFloat = 64

    let habits: [Habit]
    let days: [Date]
    let today: Date
    let calendar: Calendar
    let infos: [UUID: StreakInfo]

    init(habits: [Habit], days: [Date], today: Date, calendar: Calendar) {
        self.habits = habits
        self.days = days
        self.today = today
        self.calendar = calendar
        let rules = AppSettings.freezeRules
        infos = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0.streakInfo(asOf: .now, rules: rules)) })
    }

    static func days(offset: Int, today: Date, calendar: Calendar) -> [Date] {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let start = calendar.date(byAdding: .weekOfYear, value: offset, to: thisWeek) ?? thisWeek
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    func isPlanned(_ habit: Habit, on day: Date) -> Bool {
        habit.isScheduled(on: day) && calendar.startOfDay(for: habit.createdAt) <= day
    }

    func plannedHabits(on day: Date) -> [Habit] {
        habits.filter { isPlanned($0, on: day) }
    }

    func ratio(on day: Date) -> Double? {
        let planned = plannedHabits(on: day)
        guard !planned.isEmpty else { return nil }
        return Double(planned.filter { $0.isDone(on: day) }.count) / Double(planned.count)
    }

    private var elapsed: [Date] { days.filter { $0 <= today } }
    var elapsedDays: Int { elapsed.count }
    var planned: Int { elapsed.reduce(0) { $0 + plannedHabits(on: $1).count } }
    var done: Int { elapsed.reduce(0) { total, day in total + plannedHabits(on: day).filter { $0.isDone(on: day) }.count } }
    var rate: Double? { planned == 0 ? nil : Double(done) / Double(planned) }
    var perfectDays: Int { elapsed.filter { ratio(on: $0) == 1 }.count }

    func score(_ habit: Habit) -> (done: Int, planned: Int) {
        let planned = days.filter { isPlanned(habit, on: $0) }.count
        let done = days.filter { $0 <= today && habit.isDone(on: $0) }.count
        return (done, planned)
    }

    func cellState(_ habit: Habit, on day: Date, frozen: Set<Date>) -> WeekCell.State {
        let planned = isPlanned(habit, on: day)
        if habit.isDone(on: day) { return .done }
        if day > today { return planned ? .upcoming : .off }
        if frozen.contains(day) { return .frozen }
        let count = habit.count(on: day)
        if count > 0 { return .partial(count, habit.target) }
        if !planned { return .off }
        return day == today ? .pending : .missed
    }

    func tooltip(_ habit: Habit, on day: Date, frozen: Set<Date>) -> String {
        let date = day.formatted(.dateTime.weekday(.wide).day().month(.wide))
        switch cellState(habit, on: day, frozen: frozen) {
        case .done: return "\(date) — validée ✓"
        case .partial(let count, let target): return "\(date) — \(count)/\(target)"
        case .frozen: return "\(date) — manquée, série sauvée par un gel ❄️"
        case .missed: return "\(date) — manquée"
        case .pending: return "\(date) — à faire aujourd'hui"
        case .upcoming: return "\(date) — à venir"
        case .off: return "\(date) — non prévue"
        }
    }
}

// MARK: - Composants

private struct WeekCell: View {
    enum State: Equatable {
        case done, frozen, missed, pending, upcoming, off
        case partial(Int, Int)
    }

    let state: State
    let color: Color
    let isSelectedDay: Bool
    let isFuture: Bool
    let isLocked: Bool
    let tooltip: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack {
                background
                content
            }
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isSelectedDay ? Color.primary.opacity(0.25) : .clear, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(isFuture || isLocked)
        .help(isLocked ? "\(tooltip) — journée terminée, verrouillée 🔒" : tooltip)
    }

    @ViewBuilder
    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        switch state {
        case .done: shape.fill(color.gradient)
        case .partial: shape.fill(color.opacity(0.18))
        case .frozen: shape.fill(Color.cyan.opacity(0.18))
        case .missed: shape.fill(Color.red.opacity(0.08))
        case .pending: shape.strokeBorder(color.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
        case .upcoming: shape.strokeBorder(Color.secondary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        case .off: shape.fill(Color.clear)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .done:
            Image(systemName: "checkmark").font(.callout.weight(.bold)).foregroundStyle(.white)
        case .partial(let count, let target):
            Text("\(count)/\(target)").font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(color)
        case .frozen:
            Image(systemName: "snowflake").foregroundStyle(.cyan)
        case .missed:
            Image(systemName: "xmark").font(.caption.weight(.semibold)).foregroundStyle(.red.opacity(0.7))
        case .pending:
            Image(systemName: "circle").font(.caption).foregroundStyle(color)
        case .upcoming:
            EmptyView()
        case .off:
            Text("—").font(.caption).foregroundStyle(.quaternary)
        }
    }
}

private struct HabitWeekLabel: View {
    let habit: Habit
    let streak: Int

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: habit.symbol)
                .font(.callout)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color(hex: habit.colorHex).gradient, in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 1) {
                Text(habit.name).font(.callout.weight(.medium)).lineLimit(1)
                HStack(spacing: 6) {
                    FlameBadge(streak: streak, compact: true)
                    if habit.target > 1 { Text("\(habit.target) \(habit.unit.isEmpty ? "fois" : habit.unit)/j") }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }
}

private struct WeekTile<Content: View>: View {
    let title: String
    let symbol: String
    let tint: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .symbolRenderingMode(.multicolor)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [tint.opacity(0.14), tint.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 12)
        )
    }
}

struct RingView: View {
    let fraction: Double
    let color: Color
    var lineWidth: CGFloat = 5

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, fraction)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring, value: fraction)
        }
    }
}

private struct WeekLegend: View {
    var body: some View {
        HStack(spacing: 14) {
            item(Image(systemName: "checkmark.square.fill").foregroundStyle(.green), "Validée")
            item(Image(systemName: "xmark").foregroundStyle(.red.opacity(0.7)), "Manquée")
            item(Image(systemName: "snowflake").foregroundStyle(.cyan), "Sauvée par un gel")
            item(Image(systemName: "circle.dashed").foregroundStyle(.secondary), "À faire / à venir")
            item(Text("—").foregroundStyle(.tertiary), "Non prévue")
            Spacer()
            Label("Seule la journée en cours se valide ; les jours passés sont verrouillés.", systemImage: "lock.fill")
                .foregroundStyle(.secondary)
        }
        .font(.caption)
    }

    private func item(_ icon: some View, _ label: String) -> some View {
        HStack(spacing: 4) {
            icon
            Text(label)
        }
    }
}

/// Liste des habitudes prévues le jour sélectionné, avec validation.
private struct DayDetail: View {
    let day: Date
    let today: Date
    let habits: [Habit]
    let onToggle: (Habit) -> Void

    var body: some View {
        let isFuture = day > today
        let done = habits.filter { $0.isDone(on: day) }.count

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(day == today ? "Aujourd'hui" : day.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                    .font(.headline)
                if day < today {
                    Label("Verrouillée", systemImage: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !habits.isEmpty {
                    Text("\(done)/\(habits.count) validées")
                        .font(.callout)
                        .monospacedDigit()
                        .foregroundStyle(done == habits.count ? .green : .secondary)
                }
            }
            if habits.isEmpty {
                Text("Aucune habitude prévue ce jour-là.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 8)], spacing: 8) {
                    ForEach(habits) { habit in
                        let isDone = habit.isDone(on: day)
                        Button { onToggle(habit) } label: {
                            HStack(spacing: 8) {
                                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isDone ? Color(hex: habit.colorHex) : .secondary)
                                Image(systemName: habit.symbol)
                                    .foregroundStyle(Color(hex: habit.colorHex))
                                Text(habit.name).lineLimit(1)
                                Spacer(minLength: 0)
                                if habit.target > 1 {
                                    Text("\(habit.count(on: day))/\(habit.target)")
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(10)
                            .background(Color.secondary.opacity(isDone ? 0.04 : 0.08), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(isFuture || day < today)
                    }
                }
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
    }
}
