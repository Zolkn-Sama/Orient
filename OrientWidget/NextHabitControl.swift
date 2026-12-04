import AppIntents
import SwiftData
import SwiftUI
import WidgetKit

struct NextHabitValue: Sendable {
    var id: UUID?
    var name: String
    var symbol: String
    var isDone: Bool
}

/// Contrôle (Centre de contrôle / barre des menus, macOS 26+) : valide la prochaine habitude,
/// c'est-à-dire la plus proche de l'heure actuelle parmi celles qui restent à faire.
@available(macOS 26.0, iOS 18.0, *)
struct NextHabitControl: ControlWidget {
    static let kind = "Zolkn-sama.Orient.NextHabit"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: Provider()) { value in
            ControlWidgetToggle(
                isOn: value.isDone,
                action: value.id.map { SetHabitDoneIntent(habitID: $0) } ?? SetHabitDoneIntent()
            ) {
                Label(value.name, systemImage: value.symbol)
            } valueLabel: { isOn in
                Label(isOn ? "Validée" : "À faire", systemImage: isOn ? "checkmark.circle.fill" : "circle")
            }
        }
        .displayName("Prochaine habitude")
        .description("Valide l'habitude la plus proche de l'heure actuelle.")
    }

    struct Provider: ControlValueProvider {
        var previewValue: NextHabitValue {
            NextHabitValue(id: nil, name: "Méditer", symbol: "brain.head.profile", isDone: false)
        }

        func currentValue() async throws -> NextHabitValue {
            let now = Date.now
            let context = ModelContext(SharedStore.container)
            let habits = ((try? context.fetch(FetchDescriptor<Habit>())) ?? []).filter { $0.isScheduled(on: now) }
            guard let habit = Habit.byProximity(habits, now: now).first else {
                return NextHabitValue(id: nil, name: "Rien de prévu", symbol: "checkmark.seal", isDone: true)
            }
            return NextHabitValue(id: habit.id, name: habit.name, symbol: habit.symbol, isDone: habit.isDone(on: now))
        }
    }
}
