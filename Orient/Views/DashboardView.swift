import Charts
import SwiftData
import SwiftUI

/// Vue d'ensemble : niveau, indicateurs clés, tendances et séries.
struct DashboardView: View {
    @Environment(SheetRouter.self) private var router
    @Environment(AppModel.self) private var model
    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)]) private var allHabits: [Habit]

    private var habits: [Habit] { allHabits.filter(model.matchesFilter) }
    @Query(sort: \MoodEntry.day) private var moods: [MoodEntry]
    @AppStorage(AppSettings.Key.accentHex, store: AppSettings.defaults) private var accentHex = "#34C759"
    @AppStorage(AppSettings.Key.firstWeekday, store: AppSettings.defaults) private var firstWeekday = 2
    @AppStorage(AppSettings.Key.freezesEnabled, store: AppSettings.defaults) private var freezesEnabled = true

    @State private var selectedDay: Date?
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let now = Date.now
        let stats = DashboardStats(habits: habits, now: now, firstWeekday: firstWeekday)
        let accent = Color(hex: accentHex)

        ScrollView {
            if habits.isEmpty {
                ContentUnavailableView("Pas encore de données", systemImage: "chart.bar.xaxis",
                                       description: Text("Crée et valide des habitudes pour remplir ton tableau de bord."))
                    .padding(.top, 80)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    LevelCard(progress: stats.progress)

                    MaxSays(
                        pose: MaxLines.pose(forRate: stats.rate30),
                        text: MaxLines.dashboardComment(
                            progress: stats.progress,
                            bestStreak: stats.streaks.first?.current ?? 0,
                            rate30: stats.rate30,
                            moodAverage: moodAverage(now: now)
                        ),
                        title: "Max commente tes statistiques"
                    )

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: sizeClass == .compact ? 2 : 4), spacing: 12) {
                        KPITile(title: "Réussite cette semaine", value: stats.weekRate.percentText,
                                delta: stats.weekDelta, symbol: "chart.pie.fill")
                        KPITile(title: "Jours parfaits d'affilée", value: "\(stats.perfectStreak)",
                                delta: nil, symbol: "star.fill")
                        KPITile(title: "Validations totales", value: "\(stats.totalCompletions)",
                                delta: nil, symbol: "checkmark.circle.fill")
                        KPITile(title: "Record de série", value: "\(stats.bestStreak) j",
                                delta: nil, symbol: "trophy.fill")
                    }

                    card("Réussite quotidienne — 30 derniers jours") {
                        dailyChart(stats.daily, accent: accent)
                    }

                    card("Humeur avec Max — 30 derniers jours") {
                        moodChart(now: now)
                    }

                    let layout = sizeClass == .compact
                        ? AnyLayout(VStackLayout(spacing: 16))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
                    layout {
                        card("Réussite par habitude — 30 jours") {
                            habitChart(stats.perHabit)
                        }
                        card("Séries en cours") {
                            streakList(stats.streaks)
                        }
                        .frame(maxWidth: sizeClass == .compact ? .infinity : 300)
                    }

                    card("Historique global — 20 semaines") {
                        VStack(alignment: .leading, spacing: 8) {
                            HistoryGridView(
                                weeks: HistoryBuilder.weeks(count: 20, now: now, firstWeekday: firstWeekday) { day in
                                    HistoryBuilder.overallState(on: day, records: habits.map(\.record))
                                },
                                firstWeekday: firstWeekday,
                                color: accent
                            )
                            .frame(height: 130)
                            HistoryLegend(color: accent)
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    // MARK: - Graphiques

    private func dailyChart(_ points: [DashboardStats.DayPoint], accent: Color) -> some View {
        let selected = selectedDay.flatMap { day in points.first { Calendar.current.isDate($0.day, inSameDayAs: day) } }
        return Chart {
            ForEach(points) { point in
                BarMark(
                    x: .value("Jour", point.day, unit: .day),
                    y: .value("Réussite", point.rate * 100),
                    width: .ratio(0.7)
                )
                .foregroundStyle(accent.opacity(selected == nil || selected?.id == point.id ? 1 : 0.35))
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
            }
            if let selected {
                RuleMark(x: .value("Jour", selected.day, unit: .day))
                    .foregroundStyle(.secondary.opacity(0.3))
                    .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(selected.day.formatted(.dateTime.weekday(.wide).day().month()))
                                .font(.caption.weight(.semibold))
                            Text("\(selected.done)/\(selected.planned) validées · \(Int((selected.rate * 100).rounded())) %")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(6)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 6))
                    }
            }
        }
        .chartYScale(domain: 0...100)
        .chartYAxis {
            AxisMarks(values: [0, 50, 100]) { value in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                AxisValueLabel { Text("\(value.as(Int.self) ?? 0) %") }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        }
        .chartXSelection(value: $selectedDay)
        .frame(height: 180)
    }

    private func moodAverage(now: Date) -> Double? {
        let start = Calendar.current.date(byAdding: .day, value: -13, to: Calendar.current.startOfDay(for: now)) ?? now
        let recent = moods.filter { $0.day >= start }
        return recent.isEmpty ? nil : Double(recent.map(\.rating).reduce(0, +)) / Double(recent.count)
    }

    private func moodChart(now: Date) -> some View {
        let start = Calendar.current.date(byAdding: .day, value: -29, to: Calendar.current.startOfDay(for: now)) ?? now
        let recent = moods.filter { $0.day >= start }
        let average = recent.isEmpty ? nil : Double(recent.map(\.rating).reduce(0, +)) / Double(recent.count)

        return VStack(alignment: .leading, spacing: 8) {
            if recent.isEmpty {
                Text("Réponds à Max dans « Aujourd'hui » pour suivre ton humeur.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                if let average {
                    Text("Moyenne : \(Mood.emoji(Int(average.rounded()))) \(Mood.label(Int(average.rounded()))) · \(recent.count) jour(s) renseigné(s)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Chart(recent) { entry in
                    LineMark(x: .value("Jour", entry.day, unit: .day), y: .value("Humeur", entry.rating))
                        .foregroundStyle(Color.maxBrown.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Jour", entry.day, unit: .day), y: .value("Humeur", entry.rating))
                        .foregroundStyle(Color.maxBrown)
                        .symbolSize(70)
                        .annotation(position: .top, spacing: 2) {
                            Text(Mood.emoji(entry.rating)).font(.caption)
                        }
                }
                .chartXScale(domain: start...now)
                .chartYScale(domain: 0.5...5.8)
                .chartYAxis {
                    AxisMarks(values: Array(Mood.range)) { value in
                        AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                        AxisValueLabel { Text(Mood.emoji(value.as(Int.self) ?? 3)) }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                    }
                }
                .frame(height: 160)
            }
        }
    }

    private func habitChart(_ rows: [DashboardStats.HabitRate]) -> some View {
        Chart(rows) { row in
            BarMark(
                x: .value("Réussite", row.rate * 100),
                y: .value("Habitude", row.name),
                height: .ratio(0.6)
            )
            .foregroundStyle(Color(hex: row.colorHex))
            .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4))
            .annotation(position: .trailing) {
                Text("\(Int((row.rate * 100).rounded())) %")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .chartXScale(domain: 0...110)
        .chartXAxis(.hidden)
        .frame(height: max(80, CGFloat(rows.count) * 30))
    }

    private func streakList(_ rows: [DashboardStats.StreakRow]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows) { row in
                Button {
                    router.detailHabit = row.habit
                } label: {
                    HStack {
                        Image(systemName: row.habit.symbol)
                            .foregroundStyle(Color(hex: row.habit.colorHex))
                            .frame(width: 20)
                        Text(row.habit.name).lineLimit(1)
                        Spacer()
                        if freezesEnabled && row.freezes > 0 {
                            Text("❄️ \(row.freezes)").font(.caption)
                        }
                        if FlameTier(streak: row.current) == .none {
                            Text("\(row.current) j").font(.callout).foregroundStyle(.secondary).monospacedDigit()
                        } else {
                            FlameBadge(streak: row.current)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            if rows.isEmpty {
                Text("Aucune série en cours. Valide une habitude pour démarrer !")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Composants

private struct LevelCard: View {
    let progress: PlayerProgress

    var body: some View {
        HStack(spacing: 20) {
            ZStack {
                Circle().stroke(.purple.opacity(0.2), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: progress.fraction)
                    .stroke(.purple.gradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(progress.level)").font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("niveau").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 6) {
                Text(progress.title).font(.title2.weight(.bold))
                Text("\(progress.xpIntoLevel) / \(progress.xpNeeded) XP pour le niveau \(progress.level + 1)")
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                ProgressView(value: progress.fraction).tint(.purple)
                HStack(spacing: 14) {
                    Label("\(progress.totalXP) XP au total", systemImage: "sparkles")
                    if progress.xpToday > 0 {
                        Label("+\(progress.xpToday) XP aujourd'hui", systemImage: "arrow.up.circle.fill")
                            .foregroundStyle(.purple)
                    }
                    if let next = Progression.nextTitle(after: progress.level) {
                        Label("« \(next.title) » au niveau \(next.level)", systemImage: "lock.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(
            LinearGradient(colors: [.purple.opacity(0.18), .blue.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .help("XP : 10 par habitude validée + bonus de série (jusqu'à +20), +50 par palier de série, +20 par journée parfaite.")
    }
}

private struct KPITile: View {
    let title: String
    let value: String
    let delta: Double?
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title.weight(.bold))
                .monospacedDigit()
            if let delta {
                let up = delta >= 0
                Label("\(up ? "+" : "")\(Int((delta * 100).rounded())) pts vs semaine dernière",
                      systemImage: up ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2)
                    .foregroundStyle(up ? .green : .orange)
            } else {
                Text(" ").font(.caption2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Calculs

private struct DashboardStats {
    struct DayPoint: Identifiable {
        var id: Date { day }
        let day: Date
        let planned: Int
        let done: Int
        var rate: Double { planned == 0 ? 0 : Double(done) / Double(planned) }
    }

    struct HabitRate: Identifiable {
        let id: UUID
        let name: String
        let colorHex: String
        let rate: Double
    }

    struct StreakRow: Identifiable {
        var id: UUID { habit.id }
        let habit: Habit
        let current: Int
        let freezes: Int
    }

    let progress: PlayerProgress
    let daily: [DayPoint]
    let perHabit: [HabitRate]
    let streaks: [StreakRow]
    let weekRate: Double?
    let weekDelta: Double?
    let perfectStreak: Int
    let totalCompletions: Int
    let bestStreak: Int
    let rate30: Double?

    init(habits: [Habit], now: Date, firstWeekday: Int) {
        var calendar = Calendar.current
        calendar.firstWeekday = firstWeekday
        let today = calendar.startOfDay(for: now)
        let rules = AppSettings.freezeRules
        let records = habits.map(\.record)

        progress = Progression.compute(records: records, asOf: now, rules: rules)
        perfectStreak = DailySummary.perfectDayStreak(records: records, asOf: now)
        totalCompletions = habits.reduce(0) { total, habit in
            total + Set(habit.completions.map { calendar.startOfDay(for: $0) }).filter { habit.isDone(on: $0) }.count
        }

        func point(_ day: Date) -> DayPoint {
            let planned = habits.filter { $0.isScheduled(on: day) && calendar.startOfDay(for: $0.createdAt) <= day }
            return DayPoint(day: day, planned: planned.count, done: planned.filter { $0.isDone(on: day) }.count)
        }

        daily = (0..<30).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map(point)
        let past = daily.filter { $0.day < today || $0.done == $0.planned }
        let planned30 = past.reduce(0) { $0 + $1.planned }
        rate30 = planned30 == 0 ? nil : Double(past.reduce(0) { $0 + $1.done }) / Double(planned30)

        perHabit = habits.map { habit in
            let days = (0..<30).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
                .filter { habit.isScheduled(on: $0) && calendar.startOfDay(for: habit.createdAt) <= $0 }
                .filter { $0 < today || habit.isDone(on: $0) }
            let done = days.filter { habit.isDone(on: $0) }.count
            return HabitRate(id: habit.id, name: habit.name, colorHex: habit.colorHex,
                             rate: days.isEmpty ? 0 : Double(done) / Double(days.count))
        }

        let infos = habits.map { ($0, $0.streakInfo(asOf: now, rules: rules)) }
        bestStreak = infos.map(\.1.best).max() ?? 0
        streaks = infos.filter { $0.1.current > 0 }
            .sorted { $0.1.current > $1.1.current }
            .prefix(6)
            .map { StreakRow(habit: $0.0, current: $0.1.current, freezes: $0.1.freezesAvailable) }

        func rate(weekStart: Date, until end: Date) -> Double? {
            let points = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
                .filter { $0 <= end }
                .map(point)
            let planned = points.reduce(0) { $0 + $1.planned }
            guard planned > 0 else { return nil }
            return Double(points.reduce(0) { $0 + $1.done }) / Double(planned)
        }
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let lastWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek) ?? thisWeek
        weekRate = rate(weekStart: thisWeek, until: today)
        let previous = rate(weekStart: lastWeek, until: today)
        weekDelta = weekRate.flatMap { current in previous.map { current - $0 } }
    }
}

private extension Optional where Wrapped == Double {
    var percentText: String {
        map { "\(Int(($0 * 100).rounded())) %" } ?? "—"
    }
}
