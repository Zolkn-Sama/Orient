import Foundation
import UserNotifications

/// Programme des notifications ponctuelles (jamais `repeats: true`) pour les 7 prochains jours,
/// afin de pouvoir sauter un créneau quand l'habitude est déjà faite.
enum ReminderScheduler {
    nonisolated static let categoryID = "HABIT_REMINDER"
    nonisolated static let doneAction = "DONE"
    nonisolated static let snoozeAction = "SNOOZE"
    nonisolated static let snoozeDelay: TimeInterval = 15 * 60

    /// Chaîne les reprogrammations pour qu'elles ne s'entrelacent pas.
    private static var currentTask: Task<Void, Never>?

    static func registerCategories() {
        let done = UNNotificationAction(identifier: doneAction, title: "Fait ✓", options: [])
        let snooze = UNNotificationAction(identifier: snoozeAction, title: "Plus tard (15 min)", options: [])
        let category = UNNotificationCategory(
            identifier: categoryID,
            actions: [done, snooze],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    static func reschedule(habits: [Habit], now: Date = .now) {
        let mood = AppModel.shared.mood(on: now)?.rating
        let rules = AppSettings.freezeRules
        let plans = habits.map {
            ReminderPlan(
                habitID: $0.id,
                name: $0.name,
                weekdays: $0.weekdays,
                reminderTimes: $0.reminderTimes,
                remindersEnabled: $0.remindersEnabled,
                completions: $0.completions,
                dailyTarget: $0.target,
                streak: $0.streakInfo(asOf: now, rules: rules).current,
                moodToday: mood
            )
        }
        let previous = currentTask
        currentTask = Task {
            await previous?.value
            await apply(plans: plans, now: now)
        }
    }

    nonisolated private static func apply(plans: [ReminderPlan], now: Date) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)

        // On garde les reports (« Plus tard ») en cours : ils ne sont pas recalculables.
        let snoozes = pending.filter(ReminderIdentifier.isSnooze)
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { !ReminderIdentifier.isSnooze($0) })

        let slots = ReminderPlanner.slots(for: plans, now: now, limit: ReminderPlanner.maxPending - snoozes.count)
        for slot in slots {
            let text = MaxLines.reminder(
                habit: slot.habitName, time: slot.timeLabel, streak: slot.streak,
                mood: slot.moodToday, day: slot.date
            )
            let content = makeContent(habitID: slot.habitID, habitName: slot.habitName, title: text.title, body: text.body)
            let trigger = UNCalendarNotificationTrigger(dateMatching: slot.components, repeats: false)
            let request = UNNotificationRequest(identifier: slot.identifier, content: content, trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                print("Impossible de programmer \(slot.identifier) : \(error)")
            }
        }
    }

    nonisolated static func snooze(habitID: UUID, habitName: String) async {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: snoozeDelay, repeats: false)
        let request = UNNotificationRequest(
            identifier: ReminderIdentifier.snooze(habitID: habitID),
            content: {
                let text = MaxLines.snoozed(habit: habitName)
                return makeContent(habitID: habitID, habitName: habitName, title: text.title, body: text.body)
            }(),
            trigger: trigger
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    nonisolated private static func makeContent(habitID: UUID, habitName: String, title: String, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.categoryIdentifier = categoryID
        content.threadIdentifier = habitID.uuidString
        content.userInfo = ["habitID": habitID.uuidString, "habitName": habitName]
        return content
    }
}
