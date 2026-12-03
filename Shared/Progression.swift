import Foundation

/// Niveau du joueur, calculé à partir de tout l'historique (aucun état stocké).
nonisolated struct PlayerProgress: Equatable, Sendable {
    var totalXP = 0
    var level = 1
    var levelStartXP = 0
    var nextLevelXP = 100
    var xpToday = 0
    /// XP gagnée par jour (début de journée).
    var xpByDay: [Date: Int] = [:]

    var xpIntoLevel: Int { totalXP - levelStartXP }
    var xpNeeded: Int { nextLevelXP - levelStartXP }
    var fraction: Double { xpNeeded == 0 ? 0 : Double(xpIntoLevel) / Double(xpNeeded) }
    var title: String { Progression.title(for: level) }
}

/// Barème d'expérience :
/// - jour prévu réussi : 10 XP + bonus de continuité (+1 par jour de série au-delà du premier, max +20) ;
/// - palier de série atteint (3, 7, 14, 30… jours) : +50 XP ;
/// - journée parfaite (toutes les habitudes prévues faites) : +20 XP.
nonisolated enum Progression {
    static let baseXP = 10
    static let maxStreakBonus = 20
    static let milestoneXP = 50
    static let perfectDayXP = 20

    static let titles: [(level: Int, title: String)] = [
        (1, "Débutant"), (3, "Apprenti"), (5, "Régulier"), (8, "Assidu"),
        (12, "Discipliné"), (16, "Expert"), (20, "Maître"), (30, "Légende"),
    ]

    /// XP cumulée nécessaire pour atteindre `level` : 0, 100, 300, 600, 1000…
    static func xpRequired(forLevel level: Int) -> Int {
        50 * (level - 1) * level
    }

    /// Prochain titre à débloquer, s'il y en a un.
    static func nextTitle(after level: Int) -> (level: Int, title: String)? {
        titles.first { $0.level > level }
    }

    static func title(for level: Int) -> String {
        titles.last { $0.level <= level }?.title ?? "Débutant"
    }

    static func xp(forSuccessWithStreak streak: Int) -> Int {
        baseXP + min(max(0, streak - 1), maxStreakBonus)
    }

    static func compute(
        records: [HabitRecord],
        asOf now: Date,
        rules: FreezeRules,
        calendar: Calendar = .current
    ) -> PlayerProgress {
        let today = calendar.startOfDay(for: now)
        var total = 0
        var todayXP = 0
        var byDay: [Date: Int] = [:]

        func add(_ xp: Int, on day: Date) {
            total += xp
            byDay[day, default: 0] += xp
            if day == today { todayXP += xp }
        }

        for record in records {
            HabitSchedule.streakInfo(
                weekdays: record.weekdays, completions: record.completions, target: record.target,
                asOf: now, rules: rules, calendar: calendar
            ) { day, outcome in
                guard case .success(let streak) = outcome else { return }
                add(xp(forSuccessWithStreak: streak), on: day)
                if HabitSchedule.milestones.contains(streak) {
                    add(milestoneXP, on: day)
                }
            }
        }

        for day in perfectDays(records: records, upTo: today, calendar: calendar) {
            add(perfectDayXP, on: day)
        }

        var level = 1
        while xpRequired(forLevel: level + 1) <= total { level += 1 }
        return PlayerProgress(
            totalXP: total,
            level: level,
            levelStartXP: xpRequired(forLevel: level),
            nextLevelXP: xpRequired(forLevel: level + 1),
            xpToday: todayXP,
            xpByDay: byDay
        )
    }

    /// Jours où toutes les habitudes prévues (et déjà créées) ont été faites.
    static func perfectDays(records: [HabitRecord], upTo today: Date, calendar: Calendar = .current) -> [Date] {
        guard let earliest = records.map(\.createdAt).min() else { return [] }
        var result: [Date] = []
        var day = calendar.startOfDay(for: earliest)
        while day <= today {
            let scheduled = records.filter {
                calendar.startOfDay(for: $0.createdAt) <= day
                    && HabitSchedule.isScheduled(weekdays: $0.weekdays, on: day, calendar: calendar)
            }
            if !scheduled.isEmpty && scheduled.allSatisfy({
                HabitSchedule.isDone(completions: $0.completions, on: day, target: $0.target, calendar: calendar)
            }) {
                result.append(day)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }
}
