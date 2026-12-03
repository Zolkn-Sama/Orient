import Foundation

/// Données minimales d'une habitude pour les calculs multi-habitudes.
nonisolated struct HabitRecord: Sendable {
    var createdAt: Date
    var weekdays: [Int]
    var completions: [Date]
    var target: Int
}

nonisolated enum DailySummary {
    /// Jours « parfaits » consécutifs : toutes les habitudes prévues ce jour-là ont été faites.
    /// Les jours sans rien de prévu sont ignorés ; aujourd'hui non terminé ne casse pas la série.
    static func perfectDayStreak(records: [HabitRecord], asOf now: Date, calendar: Calendar = .current) -> Int {
        guard let earliest = records.map(\.createdAt).min() else { return 0 }
        let firstDay = calendar.startOfDay(for: earliest)
        var day = calendar.startOfDay(for: now)
        var isToday = true
        var count = 0

        while day >= firstDay {
            let scheduled = records.filter {
                calendar.startOfDay(for: $0.createdAt) <= day
                    && HabitSchedule.isScheduled(weekdays: $0.weekdays, on: day, calendar: calendar)
            }
            if !scheduled.isEmpty {
                let allDone = scheduled.allSatisfy {
                    HabitSchedule.isDone(completions: $0.completions, on: day, target: $0.target, calendar: calendar)
                }
                if allDone {
                    count += 1
                } else if !isToday {
                    break
                }
            }
            isToday = false
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}

extension Habit {
    var record: HabitRecord {
        HabitRecord(createdAt: createdAt, weekdays: weekdays, completions: completions, target: target)
    }
}
