import SwiftData
import SwiftUI
import WidgetKit

struct HistoryEntry: TimelineEntry {
    let date: Date
    let weeks: [[HistoryCell]]
    let firstWeekday: Int
    let accentHex: String
    let perfectStreak: Int
}

struct HistoryProvider: TimelineProvider {
    static let weekCount = 12

    func placeholder(in context: Context) -> HistoryEntry {
        makeEntry(now: .now, records: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (HistoryEntry) -> Void) {
        completion(makeEntry(now: .now, records: fetchRecords()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HistoryEntry>) -> Void) {
        let now = Date.now
        let entry = makeEntry(now: now, records: fetchRecords())
        completion(Timeline(entries: [entry], policy: .after(WidgetDates.nextMidnight(after: now))))
    }

    private func fetchRecords() -> [HabitRecord] {
        let context = ModelContext(SharedStore.container)
        return ((try? context.fetch(FetchDescriptor<Habit>())) ?? []).map(\.record)
    }

    private func makeEntry(now: Date, records: [HabitRecord]) -> HistoryEntry {
        let firstWeekday = AppSettings.firstWeekday
        let weeks = HistoryBuilder.weeks(count: Self.weekCount, now: now, firstWeekday: firstWeekday) { day in
            HistoryBuilder.overallState(on: day, records: records)
        }
        return HistoryEntry(
            date: now,
            weeks: weeks,
            firstWeekday: firstWeekday,
            accentHex: AppSettings.accentHex,
            perfectStreak: DailySummary.perfectDayStreak(records: records, asOf: now)
        )
    }
}

struct HistoryWidgetView: View {
    let entry: HistoryEntry

    var body: some View {
        let color = Color(hex: entry.accentHex)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Historique")
                    .font(.headline)
                Spacer()
                if entry.perfectStreak > 0 {
                    Text("⭐️ \(entry.perfectStreak) jour(s) parfait(s)")
                        .font(.caption.weight(.semibold))
                } else {
                    Text("12 dernières semaines")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HistoryGridView(weeks: entry.weeks, firstWeekday: entry.firstWeekday, color: color)
            HistoryLegend(color: color)
        }
    }
}

struct HistoryWidget: Widget {
    let kind = "HistoryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HistoryProvider()) { entry in
            HistoryWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Historique")
        .description("Ta régularité sur les 12 dernières semaines.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
