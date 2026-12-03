import AppKit
import SwiftData
import SwiftUI
import UserNotifications

@main
struct OrientApp: App {
    @State private var model = AppModel.shared

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
        ReminderScheduler.registerCategories()
        ExternalChangeObserver.start()
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .id(model.generation)
                .modelContext(model.context)
                .environment(model)
                .frame(minWidth: 720, minHeight: 520)
                .task {
                    await model.requestAuthorizationIfNeeded()
                    ReminderScheduler.reschedule(habits: model.allHabits())
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    model.reloadIfExternallyChanged()
                    ReminderScheduler.reschedule(habits: model.allHabits())
                    Task { await model.refreshAuthorizationStatus() }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    model.reloadFromStore()
                    ReminderScheduler.reschedule(habits: model.allHabits())
                }
        }
        .defaultSize(width: 980, height: 720)

        MenuBarExtra {
            MenuBarView()
                .modelContext(model.context)
                .environment(model)
        } label: {
            Image(systemName: "checkmark.circle")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environment(model)
        }
    }
}
