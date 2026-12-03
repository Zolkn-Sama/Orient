import SwiftData
import WidgetKit

struct HabitSnapshot: Identifiable {
    let id: UUID
    let name: String
    let symbol: String
    let colorHex: String
    let isDone: Bool
    let streak: Int
    var count = 0
    var target = 1
    var freezes = 0
    var status: HabitStatus = .todo
    var reminderLabel: String?
}

struct HabitEntry: TimelineEntry {
    let date: Date
    let habits: [HabitSnapshot]
    var progress = PlayerProgress()

    var doneCount: Int { habits.filter(\.isDone).count }

    static let placeholder = HabitEntry(date: .now, habits: [
        HabitSnapshot(id: UUID(), name: "Courir", symbol: "figure.run", colorHex: "#FF9500", isDone: false, streak: 4,
                      status: .late, reminderLabel: "08:00"),
        HabitSnapshot(id: UUID(), name: "Boire de l'eau", symbol: "drop", colorHex: "#30B0C7", isDone: false, streak: 30,
                      count: 5, target: 8, reminderLabel: "12:00"),
        HabitSnapshot(id: UUID(), name: "Lire", symbol: "book", colorHex: "#007AFF", isDone: false, streak: 0, freezes: 1,
                      reminderLabel: "21:00"),
        HabitSnapshot(id: UUID(), name: "Méditer", symbol: "brain.head.profile", colorHex: "#AF52DE", isDone: true, streak: 12,
                      status: .done),
    ], progress: PlayerProgress(totalXP: 420, level: 4, levelStartXP: 300, nextLevelXP: 600, xpToday: 35))
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> HabitEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        if context.isPreview {
            completion(.placeholder)
        } else {
            completion(HabitEntryFactory.entries(now: .now, count: 1).first ?? .placeholder)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        let now = Date.now
        let entries = HabitEntryFactory.entries(now: now, count: nil)
        completion(Timeline(entries: entries, policy: .after(WidgetDates.nextMidnight(after: now))))
    }
}

/// Construit les entrées : une maintenant, puis toutes les 30 min jusqu'à minuit,
/// pour que l'ordre « plus proche de l'heure actuelle » et les statuts « en retard » suivent la journée.
enum HabitEntryFactory {
    static let step: TimeInterval = 30 * 60

    static func entries(now: Date, count: Int?) -> [HabitEntry] {
        let context = ModelContext(SharedStore.container)
        let rules = AppSettings.freezeRules
        let descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)])
        let habits = (try? context.fetch(descriptor)) ?? []
        let progress = Progression.compute(records: habits.map(\.record), asOf: now, rules: rules)
        let infos = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0.streakInfo(asOf: now, rules: rules)) })

        let midnight = WidgetDates.nextMidnight(after: now)
        var dates = [now]
        while let last = dates.last, last.addingTimeInterval(step) < midnight, count.map({ dates.count < $0 }) ?? true {
            dates.append(last.addingTimeInterval(step))
        }

        return dates.map { date in
            let todays = Habit.byProximity(habits.filter { $0.isScheduled(on: date) }, now: date)
            let snapshots = todays.map { habit in
                let info = infos[habit.id] ?? StreakInfo()
                return HabitSnapshot(
                    id: habit.id,
                    name: habit.name,
                    symbol: habit.symbol,
                    colorHex: habit.colorHex,
                    isDone: habit.isDone(on: date),
                    streak: info.current,
                    count: habit.count(on: date),
                    target: habit.target,
                    freezes: info.freezesAvailable,
                    status: habit.status(on: date),
                    reminderLabel: habit.nearestReminderLabel(to: date)
                )
            }
            return HabitEntry(date: date, habits: snapshots, progress: progress)
        }
    }
}

enum WidgetDates {
    static func nextMidnight(after date: Date, calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: date, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
            ?? calendar.startOfDay(for: date.addingTimeInterval(24 * 3600))
    }
}
