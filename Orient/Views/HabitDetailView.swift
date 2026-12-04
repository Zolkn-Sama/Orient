import SwiftUI

/// Statistiques d'une habitude : séries, gels, paliers et historique.
struct HabitDetailView: View {
    let habit: Habit
    let onEdit: () -> Void

    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.Key.firstWeekday, store: AppSettings.defaults) private var firstWeekday = 2
    @AppStorage(AppSettings.Key.freezesEnabled, store: AppSettings.defaults) private var freezesEnabled = true
    @AppStorage(AppSettings.Key.freezeEarnEvery, store: AppSettings.defaults) private var freezeEarnEvery = 7

    var body: some View {
        let now = Date.now
        let info = habit.streakInfo(asOf: now)
        let color = Color(hex: habit.colorHex)

        ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            header(color: color)

            MaxSays(
                pose: info.current >= 3 ? "max-relax" : (HabitSchedule.todayRisk(info: info, isScheduledToday: habit.isScheduled(on: now), isDoneToday: habit.isDone(on: now)) == .none ? "max-hello" : "max-worried"),
                text: MaxLines.habitComment(
                    name: habit.name,
                    info: info,
                    rate30: rate30(now: now),
                    risk: HabitSchedule.todayRisk(info: info, isScheduledToday: habit.isScheduled(on: now), isDoneToday: habit.isDone(on: now))
                ),
                avatarSize: 60
            )

            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
                GridRow {
                    StatView(value: "\(info.current)", label: "série actuelle", symbol: "flame.fill", color: .orange)
                    StatView(value: "\(info.best)", label: "record", symbol: "trophy.fill", color: .purple)
                    StatView(value: rateText(days: 30, now: now), label: "réussite sur 30 j", symbol: "chart.bar.fill", color: color)
                }
                GridRow {
                    StatView(value: "\(info.freezesAvailable)", label: "gels disponibles", symbol: "snowflake", color: .cyan)
                    StatView(value: "\(info.frozenDays.count)", label: "jours sauvés", symbol: "shield.fill", color: .cyan)
                    StatView(value: "\(doneDaysCount)", label: "jours réussis", symbol: "checkmark.seal.fill", color: .green)
                }
            }

            if freezesEnabled {
                Text("❄️ Tu gagnes un gel tous les \(freezeEarnEvery) jours réussis d'affilée. Un jour prévu manqué en consomme un automatiquement au lieu de casser ta série.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            FlameProgress(streak: info.current)

            milestones(best: info.best, color: color)

            VStack(alignment: .leading, spacing: 6) {
                Text("Historique — 20 dernières semaines").font(.headline)
                HistoryGridView(
                    weeks: HistoryBuilder.weeks(count: 20, now: now, firstWeekday: firstWeekday) { day in
                        state(on: day, info: info)
                    },
                    firstWeekday: firstWeekday,
                    color: color
                )
                .frame(height: 140)
                HistoryLegend(color: color, showsFreeze: freezesEnabled)
            }

            if !habit.note.isEmpty {
                Text(habit.note)
                    .font(.callout)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
            }

            HStack {
                Spacer()
                Button("Modifier…", action: onEdit)
                Button("Fermer") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        }
        #if os(macOS)
        .frame(width: 520, height: 640)
        #endif
    }

    private func header(color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: habit.symbol)
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading) {
                Text(habit.name).font(.title2.weight(.semibold))
                Text(habit.target > 1 ? "Objectif : \(habit.progressLabel) par jour" : "Une fois par jour")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func milestones(best: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Paliers").font(.headline)
            HStack(spacing: 8) {
                ForEach(HabitSchedule.milestones, id: \.self) { milestone in
                    let reached = best >= milestone
                    VStack(spacing: 2) {
                        Image(systemName: reached ? "medal.fill" : "medal")
                            .font(.title3)
                            .foregroundStyle(reached ? AnyShapeStyle(color.gradient) : AnyShapeStyle(.tertiary))
                        Text("\(milestone) j")
                            .font(.caption2)
                            .foregroundStyle(reached ? .primary : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .help(reached ? "Atteint : \(milestone) jours d'affilée" : "Encore \(milestone - best) jour(s)")
                }
            }
        }
    }

    private func state(on day: Date, info: StreakInfo) -> HistoryCell.State {
        if info.frozenDays.contains(day) { return .frozen }
        guard habit.isScheduled(on: day) else {
            return habit.count(on: day) > 0 ? .progress(1) : .notScheduled
        }
        return .progress(Double(habit.count(on: day)) / Double(habit.target))
    }

    private var doneDaysCount: Int {
        let calendar = Calendar.current
        return Set(habit.completions.map { calendar.startOfDay(for: $0) })
            .filter { habit.isDone(on: $0) }
            .count
    }

    private func rate30(now: Date) -> Double? {
        let text = rateText(days: 30, now: now)
        return Double(text.replacingOccurrences(of: " %", with: "")).map { $0 / 100 }
    }

    private func rateText(days: Int, now: Date) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let start = max(calendar.startOfDay(for: habit.createdAt),
                        calendar.date(byAdding: .day, value: -(days - 1), to: today) ?? today)
        var scheduled = 0
        var done = 0
        var day = start
        while day <= today {
            if habit.isScheduled(on: day) {
                // Aujourd'hui ne compte que s'il est déjà réussi.
                if day < today || habit.isDone(on: day) {
                    scheduled += 1
                    if habit.isDone(on: day) { done += 1 }
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        guard scheduled > 0 else { return "—" }
        return "\(Int((Double(done) / Double(scheduled) * 100).rounded())) %"
    }
}

/// Palier de flamme actuel et progression vers le suivant.
private struct FlameProgress: View {
    let streak: Int

    var body: some View {
        let tier = FlameTier(streak: streak)
        HStack(spacing: 14) {
            Image(systemName: tier >= .blaze ? "flame.circle.fill" : "flame.fill")
                .font(.system(size: 34))
                .foregroundStyle(LinearGradient(colors: tier.colors, startPoint: .bottom, endPoint: .top))
                .opacity(tier == .none ? 0.35 : 1)
            VStack(alignment: .leading, spacing: 4) {
                Text(tier == .none ? "Flamme à allumer" : tier.name).font(.headline)
                if let next = tier.next {
                    let start = tier.threshold
                    ProgressView(value: Double(streak - start), total: Double(next.threshold - start))
                        .tint(next.colors[1])
                    Text(tier == .none
                         ? "Encore \(next.threshold - streak) jour(s) d'affilée pour allumer ta flamme 🔥"
                         : "Encore \(next.threshold - streak) jour(s) pour « \(next.name) »")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Palier maximal atteint, tu es une légende !")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(tier.colors[1].opacity(tier == .none ? 0.05 : 0.1), in: RoundedRectangle(cornerRadius: 12))
    }
}
