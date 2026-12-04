import Foundation
import SwiftData

nonisolated struct ReminderTime: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var hour: Int      // 0–23
    var minute: Int    // 0–59

    /// Format « HH:mm », utilisé dans les identifiants de notification et l'affichage.
    var label: String { String(format: "%02d:%02d", hour, minute) }
}

@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var symbol: String = "checkmark.circle"
    var colorHex: String = "#34C759"
    var weekdays: [Int] = []
    var reminderTimes: [ReminderTime] = []
    var remindersEnabled: Bool = true
    /// Une entrée par réalisation ; plusieurs le même jour si `dailyTarget` > 1.
    var completions: [Date] = []
    var createdAt: Date = Date()
    /// Nombre de réalisations nécessaires pour valider la journée (ex. 8 verres d'eau).
    var dailyTarget: Int = 1
    /// Unité affichée avec l'objectif (ex. « verres »).
    var unit: String = ""
    var note: String = ""
    /// Ordre manuel dans la liste.
    var sortOrder: Int = 0
    /// Dossier de rangement (nil = « Sans dossier »).
    var folderID: UUID?
    /// Dernière modification des réglages de l'habitude (synchronisation : la plus récente gagne).
    var updatedAt: Date = Date()
    /// Dernière modification de chaque journée, clé « yyyy-MM-dd » (synchronisation jour par jour).
    var dayStamps: [String: Date] = [:]

    init(
        name: String,
        symbol: String = "checkmark.circle",
        colorHex: String = "#34C759",
        weekdays: [Int] = [],
        reminderTimes: [ReminderTime] = [],
        remindersEnabled: Bool = true,
        dailyTarget: Int = 1
    ) {
        self.id = UUID()
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.weekdays = weekdays
        self.reminderTimes = reminderTimes
        self.remindersEnabled = remindersEnabled
        self.completions = []
        self.createdAt = Date()
        self.dailyTarget = dailyTarget
    }

    var target: Int { max(1, dailyTarget) }

    func isScheduled(on date: Date) -> Bool {
        HabitSchedule.isScheduled(weekdays: weekdays, on: date)
    }

    func count(on date: Date) -> Int {
        HabitSchedule.count(completions: completions, on: date)
    }

    func isDone(on date: Date) -> Bool {
        HabitSchedule.isDone(completions: completions, on: date, target: target)
    }

    /// Objectif simple : coche / décoche. Objectif multiple : +1, puis remise à zéro une fois atteint.
    func toggle(on date: Date) {
        if isDone(on: date) {
            reset(on: date)
        } else {
            completions.append(Calendar.current.startOfDay(for: date))
            touchDay(date)
        }
    }

    /// Fixe le nombre de réalisations d'un jour (utilisé par « marquer comme fait » et les intents).
    func setCount(_ count: Int, on date: Date) {
        let calendar = Calendar.current
        completions.removeAll { calendar.isDate($0, inSameDayAs: date) }
        completions.append(contentsOf: Array(repeating: calendar.startOfDay(for: date), count: max(0, count)))
        touchDay(date)
    }

    /// Note qu'une journée vient d'être modifiée sur cet appareil.
    func touchDay(_ date: Date, at stamp: Date = .now) {
        dayStamps[ReminderIdentifier.dayString(date)] = stamp
    }

    /// Note que les réglages de l'habitude viennent d'être modifiés.
    func touch(at stamp: Date = .now) {
        updatedAt = stamp
    }

    /// Retire une réalisation du jour.
    func decrement(on date: Date) {
        let calendar = Calendar.current
        if let index = completions.lastIndex(where: { calendar.isDate($0, inSameDayAs: date) }) {
            completions.remove(at: index)
            touchDay(date)
        }
    }

    func reset(on date: Date) {
        let calendar = Calendar.current
        completions.removeAll { calendar.isDate($0, inSameDayAs: date) }
        touchDay(date)
    }

    func streakInfo(asOf now: Date = .now, rules: FreezeRules = AppSettings.freezeRules) -> StreakInfo {
        HabitSchedule.streakInfo(weekdays: weekdays, completions: completions, target: target, asOf: now, rules: rules)
    }

    var streak: Int { streakInfo().current }

    var sortedReminderTimes: [ReminderTime] {
        reminderTimes.sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }

    var progressLabel: String {
        unit.isEmpty ? "\(target)" : "\(target) \(unit)"
    }
}
