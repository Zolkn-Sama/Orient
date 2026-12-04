import Foundation
import SwiftData

/// Point d'accès unique au stockage partagé entre l'app et le widget.
nonisolated enum SharedStore {
    /// Identifiant d'App Group — doit correspondre aux entitlements des deux cibles.
    static let appGroup = "group.Zolkn-sama.Orient"

    /// Notification Darwin postée quand un autre processus (widget) modifie les données.
    static let externalChangeNotification = "Zolkn-sama.Orient.habitsDidChange"

    static let container: ModelContainer = makeContainer()

    /// Ne plante jamais : en dernier recours, un stockage en mémoire (le widget affiche alors un état vide).
    private static func makeContainer() -> ModelContainer {
        let schema = Schema([Habit.self, MoodEntry.self, HabitFolder.self])
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            let url = groupURL.appending(path: "Habits.store")
            do {
                return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: url)])
            } catch {
                print("Orient — store partagé indisponible : \(error)")
            }
        }
        do {
            return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema)])
        } catch {
            print("Orient — store local indisponible : \(error)")
        }
        return try! ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)])
    }

    private static let lastChangeKey = "lastExternalChange"

    /// Horodatage de la dernière modification faite hors de l'app (widget, raccourci…).
    static var lastExternalChange: Date {
        let interval = UserDefaults(suiteName: appGroup)?.double(forKey: lastChangeKey) ?? 0
        return Date(timeIntervalSince1970: interval)
    }

    static func postExternalChange() {
        UserDefaults(suiteName: appGroup)?.set(Date.now.timeIntervalSince1970, forKey: lastChangeKey)
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(externalChangeNotification as CFString),
            nil, nil, true
        )
    }

    static func fetchHabit(id: UUID, in context: ModelContext) -> Habit? {
        var descriptor = FetchDescriptor<Habit>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}
