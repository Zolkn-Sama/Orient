import SwiftData
import SwiftUI
import UserNotifications
#if canImport(AppKit)
import AppKit
#endif

@main
struct OrientApp: App {
    @State private var model = AppModel.shared
    @Environment(\.scenePhase) private var scenePhase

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
                #if os(macOS)
                .frame(minWidth: 720, minHeight: 520)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    didBecomeActive()
                }
                #endif
                .task {
                    SyncService.shared.start()
                    WidgetRefresher.reloadAll()
                    await model.requestAuthorizationIfNeeded()
                    ReminderScheduler.reschedule(habits: model.allHabits())
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    model.reloadFromStore()
                    ReminderScheduler.reschedule(habits: model.allHabits())
                }
        }
        #if os(macOS)
        .defaultSize(width: 980, height: 720)
        #endif
        .onChange(of: scenePhase) { _, phase in
            #if os(iOS)
            // iOS : la recherche d'appareils ne fonctionne qu'au premier plan.
            if phase == .active {
                didBecomeActive()
                SyncService.shared.start()
            } else if phase == .background {
                SyncService.shared.stop()
            }
            #endif
        }

        #if os(macOS)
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
        #endif
    }

    /// Retour au premier plan : relit les changements du widget, reprogramme les rappels.
    private func didBecomeActive() {
        model.reloadIfExternallyChanged()
        ReminderScheduler.reschedule(habits: model.allHabits())
        WidgetRefresher.reloadAll()
        Task { await model.refreshAuthorizationStatus() }
    }
}
