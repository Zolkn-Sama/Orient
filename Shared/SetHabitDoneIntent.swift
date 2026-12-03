import AppIntents
import SwiftData
import WidgetKit

/// Valide (ou dévalide) une habitude ; utilisé par le contrôle du Centre de contrôle.
struct SetHabitDoneIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Valider une habitude"

    @Parameter(title: "Identifiant de l'habitude")
    var habitID: String

    @Parameter(title: "Validée")
    var value: Bool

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
        if value && !habit.isDone(on: now) {
            habit.completions.append(Calendar.current.startOfDay(for: now))
        } else if !value {
            habit.reset(on: now)
        }
        try context.save()

        if habit.isDone(on: now) {
            await ReminderIdentifier.removeRemainingToday(habitID: id, now: now)
        }
        WidgetRefresher.reloadAll()
        SharedStore.postExternalChange()
        return .result()
    }
}
