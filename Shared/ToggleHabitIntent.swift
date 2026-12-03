import AppIntents
import SwiftData
import WidgetKit

struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Cocher une habitude"
    static let description = IntentDescription("Coche ou décoche une habitude pour aujourd'hui.")

    @Parameter(title: "Identifiant de l'habitude")
    var habitID: String

    init() {}

    init(habitID: UUID) {
        self.habitID = habitID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: habitID) else { return .result() }
        let context = ModelContext(SharedStore.container)
        guard let habit = SharedStore.fetchHabit(id: id, in: context) else { return .result() }

        let now = Date.now
        habit.toggle(on: now)
        try context.save()

        // Le reschedule complet est fait par l'app ; ici on évite seulement les rappels inutiles.
        if habit.isDone(on: now) {
            await ReminderIdentifier.removeRemainingToday(habitID: id, now: now)
        }
        WidgetRefresher.reloadAll()
        SharedStore.postExternalChange()
        return .result()
    }
}
