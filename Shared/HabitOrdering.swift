import SwiftUI

/// État d'une habitude aujourd'hui, affiché comme petit indice « validé / non validé ».
nonisolated enum HabitStatus: Sendable, Equatable {
    case done
    /// Un horaire de rappel est passé et l'habitude n'est pas faite.
    case late
    /// Pas encore faite, horaire à venir (ou aucun horaire).
    case todo

    var label: String {
        switch self {
        case .done: "Validée"
        case .late: "En retard"
        case .todo: "À faire"
        }
    }

    var symbol: String {
        switch self {
        case .done: "checkmark.circle.fill"
        case .late: "exclamationmark.circle.fill"
        case .todo: "circle.dotted"
        }
    }

    var color: Color {
        switch self {
        case .done: .green
        case .late: .orange
        case .todo: .secondary
        }
    }
}

/// Données minimales pour classer les habitudes selon l'heure actuelle.
nonisolated struct TimedHabit: Sendable {
    var isDone: Bool
    /// Horaires en minutes depuis minuit.
    var reminderMinutes: [Int]
    var sortOrder: Int
}

nonisolated enum HabitOrdering {
    /// Distance (en minutes) entre maintenant et l'horaire le plus proche ; nil sans horaire.
    static func distance(_ habit: TimedHabit, nowMinutes: Int) -> Int? {
        habit.reminderMinutes.map { abs($0 - nowMinutes) }.min()
    }

    /// À faire d'abord, puis les plus proches de l'heure actuelle, puis celles sans horaire, puis les faites.
    static func indicesByProximity(_ habits: [TimedHabit], now: Date, calendar: Calendar = .current) -> [Int] {
        let c = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return habits.indices.sorted { a, b in
            let ha = habits[a], hb = habits[b]
            if ha.isDone != hb.isDone { return !ha.isDone }
            let da = distance(ha, nowMinutes: nowMinutes) ?? Int.max
            let db = distance(hb, nowMinutes: nowMinutes) ?? Int.max
            if da != db { return da < db }
            return ha.sortOrder < hb.sortOrder
        }
    }

    static func status(isDone: Bool, reminderMinutes: [Int], now: Date, calendar: Calendar = .current) -> HabitStatus {
        if isDone { return .done }
        let c = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return reminderMinutes.contains { $0 <= nowMinutes } ? .late : .todo
    }
}

extension Habit {
    var reminderMinutes: [Int] {
        remindersEnabled ? reminderTimes.map { $0.hour * 60 + $0.minute } : []
    }

    func timed(on date: Date) -> TimedHabit {
        TimedHabit(isDone: isDone(on: date), reminderMinutes: reminderMinutes, sortOrder: sortOrder)
    }

    func status(on date: Date) -> HabitStatus {
        HabitOrdering.status(isDone: isDone(on: date), reminderMinutes: reminderMinutes, now: date)
    }

    /// Prochain horaire (ou le plus proche) pour l'affichage, ex. « 08:30 ».
    func nearestReminderLabel(to date: Date) -> String? {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let now = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return reminderTimes
            .filter { _ in remindersEnabled }
            .min { abs($0.hour * 60 + $0.minute - now) < abs($1.hour * 60 + $1.minute - now) }?
            .label
    }

    static func byProximity(_ habits: [Habit], now: Date) -> [Habit] {
        HabitOrdering.indicesByProximity(habits.map { $0.timed(on: now) }, now: now).map { habits[$0] }
    }
}
