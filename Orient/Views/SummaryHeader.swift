import SwiftUI

/// Carte en tête de liste : progression du jour, jours parfaits, meilleure série et gels.
struct SummaryHeader: View {
    let habits: [Habit]
    let todayHabits: [Habit]
    let date: Date

    @AppStorage(AppSettings.Key.accentHex, store: AppSettings.defaults) private var accentHex = "#34C759"

    var body: some View {
        let done = todayHabits.filter { $0.isDone(on: date) }.count
        let total = todayHabits.count
        let infos = habits.map { $0.streakInfo(asOf: date) }
        let perfect = DailySummary.perfectDayStreak(records: habits.map(\.record), asOf: date)
        let accent = Color(hex: accentHex)
        let progress = Progression.compute(records: habits.map(\.record), asOf: date, rules: AppSettings.freezeRules)

        HStack(spacing: 20) {
            ZStack {
                Circle().stroke(accent.opacity(0.2), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: total == 0 ? 0 : CGFloat(done) / CGFloat(total))
                    .stroke(accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring, value: done)
                VStack(spacing: 0) {
                    Text("\(done)/\(total)")
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                    Text("faites")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 72, height: 72)

            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                GridRow {
                    StatView(value: "\(perfect)", label: "jours parfaits", symbol: "star.fill", color: .yellow)
                    StatView(value: "\(infos.map(\.current).max() ?? 0)", label: "meilleure série en cours", symbol: "flame.fill", color: .orange)
                }
                GridRow {
                    StatView(value: "Niv. \(progress.level)", label: "+\(progress.xpToday) XP aujourd'hui", symbol: "sparkles", color: .purple)
                    StatView(value: "\(infos.map(\.freezesAvailable).reduce(0, +))", label: "gels en réserve", symbol: "snowflake", color: .cyan)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
        .padding(.vertical, 4)
    }
}

struct StatView: View {
    let value: String
    let label: String
    let symbol: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: 16)
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.headline).monospacedDigit()
                Text(label).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}
