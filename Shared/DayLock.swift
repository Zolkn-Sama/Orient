import Foundation

/// Seule la journée en cours peut être modifiée : une journée passée est verrouillée
/// (impossible de valider le lendemain une habitude oubliée, ni d'annuler une validation passée).
nonisolated enum DayLock {
    static func isEditable(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> Bool {
        calendar.isDate(date, inSameDayAs: now)
    }

    /// Jour d'un identifiant de rappel « habitID|yyyy-MM-dd|… » ; nil si le format est inconnu.
    static func day(ofReminder identifier: String) -> String? {
        let parts = identifier.split(separator: "|")
        return parts.count >= 2 ? String(parts[1]) : nil
    }

    /// Une notification d'un jour passé ne peut plus valider l'habitude.
    static func reminderIsActionable(_ identifier: String, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let day = day(ofReminder: identifier) else { return true }
        return day == ReminderIdentifier.dayString(now, calendar: calendar)
    }
}
