import Foundation
import Observation
import SwiftData
import SwiftUI
import UserNotifications
import WidgetKit

/// État global de l'app : contexte SwiftData courant et opérations qui modifient les habitudes.
@Observable
final class AppModel {
    static let shared = AppModel()

    let container = SharedStore.container
    /// Contexte utilisé par les vues ; remplacé quand le widget modifie le store depuis son processus.
    private(set) var context: ModelContext
    /// Change à chaque rechargement pour reconstruire les vues (et leurs `@Query`).
    private(set) var generation = 0
    var notificationsDenied = false
    /// Section affichée dans la barre latérale (conservée lors des rechargements).
    var section: AppSection = .today
    private var lastSeenExternalChange = SharedStore.lastExternalChange

    private init() {
        context = container.mainContext
    }

    // MARK: - Synchronisation

    /// Repart d'un contexte neuf pour relire les changements faits par le widget.
    func reloadFromStore() {
        lastSeenExternalChange = SharedStore.lastExternalChange
        context = ModelContext(container)
        generation += 1
    }

    /// Ne recharge que si le widget a écrit depuis la dernière lecture (évite de fermer une feuille ouverte).
    func reloadIfExternallyChanged() {
        if SharedStore.lastExternalChange > lastSeenExternalChange {
            reloadFromStore()
        }
    }

    /// À appeler après toute modification : sauvegarde, widgets, rappels.
    func commit() {
        do {
            try context.save()
        } catch {
            print("Échec de la sauvegarde : \(error)")
        }
        WidgetRefresher.reloadAll()
        ReminderScheduler.reschedule(habits: allHabits())
        SyncService.shared.localDidChange()
    }

    func allHabits() -> [Habit] {
        (try? context.fetch(FetchDescriptor<Habit>())) ?? []
    }

    // MARK: - Actions

    func toggle(_ habit: Habit, on date: Date = .now) {
        guard DayLock.isEditable(date) else { return }
        let wasDone = habit.isDone(on: date)
        habit.toggle(on: date)
        didChangeProgress(of: habit, on: date, wasDone: wasDone)
    }

    func decrement(_ habit: Habit, on date: Date = .now) {
        guard DayLock.isEditable(date) else { return }
        let wasDone = habit.isDone(on: date)
        habit.decrement(on: date)
        didChangeProgress(of: habit, on: date, wasDone: wasDone)
    }

    func markComplete(_ habit: Habit, on date: Date = .now) {
        guard DayLock.isEditable(date) else { return }
        let wasDone = habit.isDone(on: date)
        let missing = habit.target - habit.count(on: date)
        let day = Calendar.current.startOfDay(for: date)
        if missing > 0 { habit.setCount(habit.target, on: day) }
        didChangeProgress(of: habit, on: date, wasDone: wasDone)
    }

    func reset(_ habit: Habit, on date: Date = .now) {
        guard DayLock.isEditable(date) else { return }
        let wasDone = habit.isDone(on: date)
        habit.reset(on: date)
        didChangeProgress(of: habit, on: date, wasDone: wasDone)
    }

    /// Incrémenté quand une journée devient parfaite : déclenche la célébration.
    private(set) var celebrationCount = 0
    private(set) var celebrationMessage = "Journée parfaite ! 🎉"

    private func didChangeProgress(of habit: Habit, on date: Date, wasDone: Bool) {
        let tierBefore = FlameTier(streak: habit.streakInfo(asOf: date).current - (habit.isDone(on: date) && !wasDone ? 1 : 0))
        commit()
        guard habit.isDone(on: date), !wasDone else { return }
        let id = habit.id
        Task { await ReminderIdentifier.removeRemainingToday(habitID: id, now: date) }
        let tier = FlameTier(streak: habit.streakInfo(asOf: date).current)
        let todays = allHabits().filter { $0.isScheduled(on: date) }
        if tier > tierBefore {
            celebrationMessage = tier == .flame
                ? "« \(habit.name) » s'enflamme ! 🔥"
                : "« \(habit.name) » passe en \(tier.name.lowercased()) !"
            celebrationCount += 1
        } else if todays.allSatisfy({ $0.isDone(on: date) }) {
            celebrationMessage = "Journée parfaite ! 🎉"
            celebrationCount += 1
        }
    }

    // MARK: - Humeur

    func mood(on date: Date = .now) -> MoodEntry? {
        let day = Calendar.current.startOfDay(for: date)
        let next = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
        var descriptor = FetchDescriptor<MoodEntry>(predicate: #Predicate { $0.day >= day && $0.day < next })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Enregistre (ou remplace) l'humeur du jour en un clic.
    func setMood(_ rating: Int, on date: Date = .now) {
        if let entry = mood(on: date) {
            entry.rating = Mood.clamp(rating)
            entry.updatedAt = .now
        } else {
            context.insert(MoodEntry(day: date, rating: rating))
        }
        do {
            try context.save()
        } catch {
            print("Échec de la sauvegarde de l'humeur : \(error)")
        }
        SyncService.shared.localDidChange()
        // Les rappels du jour reprennent le ton adapté à l'humeur.
        ReminderScheduler.reschedule(habits: allHabits())
        WidgetRefresher.reloadAll()
    }

    // MARK: - Dossiers

    func folders() -> [HabitFolder] {
        (try? context.fetch(FetchDescriptor<HabitFolder>(sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]))) ?? []
    }

    @discardableResult
    func createFolder(name: String, symbol: String = "folder", colorHex: String = "#B0875F") -> HabitFolder {
        let folder = HabitFolder(name: name, symbol: symbol, colorHex: colorHex,
                                 sortOrder: (folders().map(\.sortOrder).max() ?? -1) + 1)
        context.insert(folder)
        try? context.save()
        SyncService.shared.localDidChange()
        return folder
    }

    /// Supprime le dossier ; ses habitudes passent dans « Sans dossier ».
    func deleteFolder(_ folder: HabitFolder) {
        let id = folder.id
        for habit in allHabits() where habit.folderID == id {
            habit.folderID = nil
            habit.touch()
        }
        if folderFilter == id { folderFilter = nil }
        context.insert(SyncTombstone(id: id, kind: "folder"))
        context.delete(folder)
        commit()
    }

    func move(_ habit: Habit, to folder: HabitFolder?) {
        habit.folderID = folder?.id
        habit.touch()
        commit()
    }

    /// Dossier affiché (nil = tous) ; appliqué aux pages Aujourd'hui, Semaine et Tableau de bord.
    var folderFilter: UUID?

    func matchesFilter(_ habit: Habit) -> Bool {
        folderFilter == nil || habit.folderID == folderFilter
    }

    func insert(_ habit: Habit) {
        habit.sortOrder = (allHabits().map(\.sortOrder).max() ?? -1) + 1
        context.insert(habit)
        commit()
    }

    /// Réordonne un sous-ensemble affiché (ex. habitudes du jour) sans perturber les autres.
    func move(_ subset: [Habit], from source: IndexSet, to destination: Int) {
        var moved = subset
        moved.move(fromOffsets: source, toOffset: destination)
        let subsetIDs = Set(subset.map(\.id))
        var iterator = moved.makeIterator()
        let ordered = Self.sorted(allHabits()).map { habit in
            subsetIDs.contains(habit.id) ? (iterator.next() ?? habit) : habit
        }
        for (index, habit) in ordered.enumerated() where habit.sortOrder != index {
            habit.sortOrder = index
            habit.touch()
        }
        commit()
    }

    static func sorted(_ habits: [Habit]) -> [Habit] {
        habits.sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
    }

    /// Les réglages (gels, couleurs…) influencent l'affichage des widgets.
    func settingsDidChange() {
        WidgetRefresher.reloadAll()
    }

    func delete(_ habit: Habit) {
        let id = habit.id
        context.insert(SyncTombstone(id: id, kind: "habit"))
        context.delete(habit)
        commit()
        Task { await ReminderIdentifier.removeAll(habitID: id) }
    }

    /// Action « Fait ✓ » d'une notification : ne décoche jamais une habitude déjà faite.
    func markDone(habitID: UUID) async {
        reloadFromStore()
        guard let habit = SharedStore.fetchHabit(id: habitID, in: context) else { return }
        let now = Date.now
        if !habit.isDone(on: now) {
            // Pour un objectif multiple, « Fait ✓ » compte une réalisation.
            habit.setCount(habit.count(on: now) + 1, on: now)
            commit()
        }
        guard habit.isDone(on: now) else { return }
        await ReminderIdentifier.removeRemainingToday(habitID: habitID, now: now)
    }

    // MARK: - Autorisation

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsDenied = settings.authorizationStatus == .denied
    }

    func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
        await refreshAuthorizationStatus()
    }
}
