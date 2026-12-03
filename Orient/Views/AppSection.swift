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
