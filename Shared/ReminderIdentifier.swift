import Foundation
import UserNotifications

/// Format des identifiants : "\(habitID)|yyyy-MM-dd|HH:mm" (ou "…|snooze-<horodatage>" pour un report).
nonisolated enum ReminderIdentifier {
    static func make(habitID: UUID, day: Date, time: ReminderTime, calendar: Calendar = .current) -> String {
        "\(dayPrefix(habitID: habitID, day: day, calendar: calendar))\(time.label)"
    }

    static func snooze(habitID: UUID, now: Date = .now, calendar: Calendar = .current) -> String {
        "\(dayPrefix(habitID: habitID, day: now, calendar: calendar))snooze-\(Int(now.timeIntervalSince1970))"
    }

    static func dayPrefix(habitID: UUID, day: Date, calendar: Calendar = .current) -> String {
        "\(habitID.uuidString)|\(dayString(day, calendar: calendar))|"
    }

    static func isSnooze(_ identifier: String) -> Bool {
        identifier.contains("|snooze-")
    }

    static func dayString(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Supprime les rappels restants du jour (y compris les reports) d'une habitude.
    /// Utilisable depuis l'app comme depuis l'extension widget.
    static func removeRemainingToday(habitID: UUID, now: Date = .now) async {
        await remove(prefix: dayPrefix(habitID: habitID, day: now))
    }

    /// Supprime toutes les notifications (en attente et affichées) d'une habitude.
    static func removeAll(habitID: UUID) async {
        await remove(prefix: "\(habitID.uuidString)|")
    }

    private static func remove(prefix: String) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        let delivered = await center.deliveredNotifications()
            .map(\.request.identifier)
            .filter { $0.hasPrefix(prefix) }
        center.removeDeliveredNotifications(withIdentifiers: delivered)
    }
}
