import Foundation

/// Écoute la notification Darwin postée par le widget pour relire le store dans l'app.
enum ExternalChangeObserver {
    static func start() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            { _, _, _, _, _ in
                Task { @MainActor in
                    AppModel.shared.reloadIfExternallyChanged()
                    ReminderScheduler.reschedule(habits: AppModel.shared.allHabits())
                    // Une validation faite dans le widget part aussi vers les autres appareils.
                    SyncService.shared.localDidChange()
                }
            },
            SharedStore.externalChangeNotification as CFString,
            nil,
            .deliverImmediately
        )
    }
}
