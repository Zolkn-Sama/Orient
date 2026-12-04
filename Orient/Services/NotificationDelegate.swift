import Foundation
import UserNotifications

nonisolated final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let content = response.notification.request.content
        guard let idString = content.userInfo["habitID"] as? String,
              let habitID = UUID(uuidString: idString) else { return }

        switch response.actionIdentifier {
        case ReminderScheduler.doneAction:
            await AppModel.shared.markDone(habitID: habitID)
        case ReminderScheduler.snoozeAction:
            await ReminderScheduler.snooze(habitID: habitID, habitName: content.userInfo["habitName"] as? String ?? content.title)
        default:
            break // Clic sur la notification : macOS ouvre l'app.
        }
    }
}
