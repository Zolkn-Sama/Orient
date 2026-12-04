import Foundation
import SwiftData

/// Point d'accès unique au stockage partagé entre l'app et le widget.
nonisolated enum SharedStore {
    /// Identifiant d'App Group défini dans les entitlements des deux cibles.
    static let defaultAppGroup = "group.Zolkn-sama.Orient"

    /// App Group réellement utilisé. SideStore / AltStore réinstallent l'app avec le compte Apple de la
    /// personne et renomment l'App Group ; ils indiquent le nouveau nom dans la clé `ALTAppGroups`
    /// de l'Info.plist (de l'app, et parfois seulement de l'app parente pour le widget).
    static let appGroup: String = {
        if let group = altStoreGroup(in: Bundle.main) { return group }
        // Extension (widget) : Orient.app/PlugIns/OrientWidgetExtension.appex → Orient.app
        let parent = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        if Bundle.main.bundleURL.pathExtension == "appex", let app = Bundle(url: parent),
           let group = altStoreGroup(in: app) {
            return group
        }
        return defaultAppGroup
    }()

    private static func altStoreGroup(in bundle: Bundle) -> String? {
        let groups = bundle.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        return groups.first { $0.localizedCaseInsensitiveContains("Orient") } ?? groups.first
    }

    /// Notification Darwin postée quand un autre processus (widget) modifie les données.
    static let externalChangeNotification = "Zolkn-sama.Orient.habitsDidChange"

    static let container: ModelContainer = makeContainer()

    /// Ne plante jamais : en dernier recours, un stockage en mémoire (le widget affiche alors un état vide).
    private static func makeContainer() -> ModelContainer {
        let schema = Schema([Habit.self, MoodEntry.self, HabitFolder.self, SyncTombstone.self])
        if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
            let url = groupURL.appending(path: "Habits.store")
            backupBeforeNewVersion(store: url, in: groupURL)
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

    /// Sauvegarde la base avant sa première ouverture par une nouvelle version de l'app
    /// (une nouvelle version peut faire évoluer le format de la base). Garde les 10 dernières.
    private static func backupBeforeNewVersion(store: URL, in folder: URL) {
        let fileManager = FileManager.default
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        let marker = folder.appending(path: "last-opened-build")
        let lastBuild = try? String(contentsOf: marker, encoding: .utf8)
        guard lastBuild != build, fileManager.fileExists(atPath: store.path) else {
            try? build.write(to: marker, atomically: true, encoding: .utf8)
            return
        }

        let backups = folder.appending(path: "Backups")
        let stamp = ISO8601DateFormatter().string(from: .now).replacingOccurrences(of: ":", with: "-")
        let destination = backups.appending(path: "\(stamp)-avant-build-\(build)")
        do {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
            for suffix in ["", "-wal", "-shm"] {
                let source = URL(fileURLWithPath: store.path + suffix)
                if fileManager.fileExists(atPath: source.path) {
                    try fileManager.copyItem(at: source, to: destination.appending(path: source.lastPathComponent))
                }
            }
            try build.write(to: marker, atomically: true, encoding: .utf8)
        } catch {
            print("Orient — sauvegarde impossible : \(error)")
        }

        let all = (try? fileManager.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)) ?? []
        for old in all.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).dropFirst(10) {
            try? fileManager.removeItem(at: old)
        }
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
