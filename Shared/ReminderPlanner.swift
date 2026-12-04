import Foundation

/// Données nécessaires pour planifier les rappels d'une habitude (indépendant de SwiftData).
nonisolated struct ReminderPlan: Sendable {
    var habitID: UUID
    var name: String
    var weekdays: [Int]
    var reminderTimes: [ReminderTime]
    var remindersEnabled: Bool
    var completions: [Date]
    var dailyTarget: Int = 1
    /// Série en cours, pour que Max en parle dans le rappel.
    var streak: Int = 0
    /// Humeur donnée à Max aujourd'hui (ton des rappels du jour).
    var moodToday: Int?
}

nonisolated struct ReminderSlot: Equatable, Sendable {
    var identifier: String
    var habitID: UUID
    var habitName: String
    var date: Date
    var components: DateComponents
    var timeLabel: String = ""
    var streak: Int = 0
    var isToday: Bool = false
    var moodToday: Int?
}

/// Génère les créneaux ponctuels des prochains jours. Pure et déterministe.
nonisolated enum ReminderPlanner {
    static let daysAhead = 7
    static let maxPending = 64

    static func slots(
        for plans: [ReminderPlan],
        now: Date,
        calendar: Calendar = .current,
        limit: Int = maxPending
    ) -> [ReminderSlot] {
        let today = calendar.startOfDay(for: now)
        var result: [ReminderSlot] = []

        for plan in plans where plan.remindersEnabled && !plan.reminderTimes.isEmpty {
            for offset in 0..<daysAhead {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
                guard HabitSchedule.isScheduled(weekdays: plan.weekdays, on: day, calendar: calendar) else { continue }
                // Habitude déjà faite aujourd'hui : on saute les créneaux restants du jour.
                if offset == 0 && HabitSchedule.isDone(completions: plan.completions, on: day, target: plan.dailyTarget, calendar: calendar) {
                    continue
                }
                for time in plan.reminderTimes {
                    guard let date = calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day),
                          date > now else { continue }
                    result.append(ReminderSlot(
                        identifier: ReminderIdentifier.make(habitID: plan.habitID, day: day, time: time, calendar: calendar),
                        habitID: plan.habitID,
                        habitName: plan.name,
                        date: date,
                        components: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                        timeLabel: time.label,
                        streak: plan.streak,
                        isToday: offset == 0,
                        moodToday: offset == 0 ? plan.moodToday : nil
                    ))
                }
            }
        }

        result.sort { $0.date < $1.date }
        return Array(result.prefix(max(0, limit)))
    }
}
