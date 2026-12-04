import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case today, week, dashboard

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Aujourd'hui"
        case .week: "Semaine"
        case .dashboard: "Tableau de bord"
        }
    }

    var symbol: String {
        switch self {
        case .today: "checklist"
        case .week: "calendar"
        case .dashboard: "chart.bar.xaxis"
        }
    }
}

/// Feuilles ouvertes depuis n'importe quelle section.
@Observable
final class SheetRouter {
    var editorTarget: EditorTarget?
    var detailHabit: Habit?
    var folderTarget: FolderTarget?
}

enum EditorTarget: Identifiable {
    case new
    case edit(Habit)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let habit): habit.id.uuidString
        }
    }

    var habit: Habit? {
        if case .edit(let habit) = self { habit } else { nil }
    }
}

/// Tri des habitudes du jour.
enum HabitSortMode: String, CaseIterable, Identifiable {
    case time, manual, name, streak

    var id: String { rawValue }

    var title: String {
        switch self {
        case .time: "Heure la plus proche"
        case .manual: "Ordre manuel"
        case .name: "Nom (A → Z)"
        case .streak: "Plus longue série"
        }
    }

    var symbol: String {
        switch self {
        case .time: "clock"
        case .manual: "hand.draw"
        case .name: "textformat"
        case .streak: "flame"
        }
    }

    func sorted(_ habits: [Habit], now: Date) -> [Habit] {
        switch self {
        case .time: Habit.byProximity(habits, now: now)
        case .manual: habits
        case .name: habits.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .streak: habits.sorted { $0.streak > $1.streak }
        }
    }
}
