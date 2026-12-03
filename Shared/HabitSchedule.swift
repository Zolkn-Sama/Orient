import Foundation

nonisolated struct StreakInfo: Equatable, Sendable {
    var current = 0
    var best = 0
    /// Gels encore disponibles aujourd'hui.
    var freezesAvailable = 0
    /// Jours prévus manqués mais sauvés par un gel (début de journée).
    var frozenDays: Set<Date> = []
}

/// Logique de calendrier pure (sans SwiftData) : testable avec un `Calendar` et une date injectés.
nonisolated enum HabitSchedule {

    /// `weekdays` suit la convention `Calendar` (1 = dimanche … 7 = samedi). Vide = tous les jours.
    static func isScheduled(weekdays: [Int], on date: Date, calendar: Calendar = .current) -> Bool {
        weekdays.isEmpty || weekdays.contains(calendar.component(.weekday, from: date))
    }

    /// Nombre de fois où l'habitude a été faite ce jour-là.
    static func count(completions: [Date], on date: Date, calendar: Calendar = .current) -> Int {
        completions.filter { calendar.isDate($0, inSameDayAs: date) }.count
    }

    static func isDone(completions: [Date], on date: Date, target: Int = 1, calendar: Calendar = .current) -> Bool {
        count(completions: completions, on: date, calendar: calendar) >= max(1, target)
    }

    /// Série courante (sans gels). Voir `streakInfo` pour la version complète.
    static func streak(
        weekdays: [Int],
        completions: [Date],
        target: Int = 1,
        asOf now: Date,
        calendar: Calendar = .current
    ) -> Int {
        streakInfo(weekdays: weekdays, completions: completions, target: target, asOf: now,
                   rules: .disabled, calendar: calendar).current
    }

    /// Résultat d'un jour prévu lors du rejeu de l'historique.
    enum DayOutcome {
        /// Réussi ; `streak` = série après ce jour.
        case success(streak: Int)
        /// Manqué mais sauvé par un gel.
        case frozen
        /// Manqué sans gel : la série retombe à 0.
        case broken
        /// Aujourd'hui, pas encore réussi : rien n'est décidé avant minuit.
        case pending
    }

    /// Rejoue l'historique jour par jour depuis la première réussite :
    /// - jour prévu réussi : la série augmente, et un gel est gagné tous les `earnEvery` jours ;
    /// - jour prévu manqué : le gel n'est consommé qu'une fois la journée **terminée** (au passage
    ///   au jour suivant), sinon la série retombe à 0 ;
    /// - jour non prévu : sans effet.
    @discardableResult
    static func streakInfo(
        weekdays: [Int],
        completions: [Date],
        target: Int = 1,
        asOf now: Date,
        rules: FreezeRules,
        calendar: Calendar = .current,
        onDay: (Date, DayOutcome) -> Void = { _, _ in }
    ) -> StreakInfo {
        var counts: [Date: Int] = [:]
        for completion in completions {
            counts[calendar.startOfDay(for: completion), default: 0] += 1
        }
        let goal = max(1, target)
        let today = calendar.startOfDay(for: now)
        var info = StreakInfo(freezesAvailable: rules.enabled ? rules.startingStock : 0)

        guard let firstDone = counts.filter({ $0.value >= goal }).keys.min() else { return info }

        var day = firstDone
        var successesSinceEarn = 0

        while day <= today {
            if isScheduled(weekdays: weekdays, on: day, calendar: calendar) {
                if counts[day, default: 0] >= goal {
                    info.current += 1
                    info.best = max(info.best, info.current)
                    if rules.enabled {
                        successesSinceEarn += 1
                        if successesSinceEarn >= rules.earnEvery {
                            successesSinceEarn = 0
                            info.freezesAvailable = min(rules.maxStock, info.freezesAvailable + 1)
                        }
                    }
                    onDay(day, .success(streak: info.current))
                } else if day == today {
                    onDay(day, .pending)
                } else if rules.enabled && info.freezesAvailable > 0 && info.current > 0 {
                    info.freezesAvailable -= 1
                    info.frozenDays.insert(day)
                    onDay(day, .frozen)
                } else {
                    info.current = 0
                    successesSinceEarn = 0
                    onDay(day, .broken)
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return info
    }

    /// Ce qui arrivera à minuit si l'habitude prévue aujourd'hui n'est pas faite.
    enum TodayRisk: Equatable {
        case none
        /// Un gel sera consommé à minuit.
        case freezeWillBeUsed
        /// Aucun gel : la série sera perdue à minuit.
        case streakWillBreak
    }

    static func todayRisk(info: StreakInfo, isScheduledToday: Bool, isDoneToday: Bool) -> TodayRisk {
        guard isScheduledToday, !isDoneToday, info.current > 0 else { return .none }
        return info.freezesAvailable > 0 ? .freezeWillBeUsed : .streakWillBreak
    }

    /// Ordre d'affichage des jours (lundi → dimanche) avec leur initiale.
    static let displayWeekdays: [(weekday: Int, initial: String)] = [
        (2, "L"), (3, "M"), (4, "M"), (5, "J"), (6, "V"), (7, "S"), (1, "D"),
    ]

    /// Jours de la semaine en commençant par `firstWeekday` (1 = dimanche, 2 = lundi).
    static func orderedWeekdays(startingAt firstWeekday: Int) -> [(weekday: Int, initial: String)] {
        guard let start = displayWeekdays.firstIndex(where: { $0.weekday == firstWeekday }) else { return displayWeekdays }
        return Array(displayWeekdays[start...] + displayWeekdays[..<start])
    }

    /// Paliers de série célébrés dans l'app.
    static let milestones = [3, 7, 14, 30, 60, 100, 200, 365]
}
