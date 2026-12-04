import Foundation

/// Tout ce que dit Max. Le choix d'une réplique est stable sur la journée (pas de changement à chaque affichage)
/// et le ton s'adapte à l'humeur donnée le matin : doux quand ça ne va pas, énergique quand tout va bien.
nonisolated enum MaxLines {

    // MARK: - Choix déterministe

    /// Graine stable pour un jour et un contexte (`String.hashValue` change à chaque lancement : on ne l'utilise pas).
    static func seed(day: Date, salt: String, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month, .day], from: day)
        let base = (c.year ?? 0) * 372 + (c.month ?? 0) * 31 + (c.day ?? 0)
        return salt.unicodeScalars.reduce(base) { ($0 &* 31 &+ Int($1.value)) & 0x7FFF_FFFF }
    }

    static func pick(_ options: [String], day: Date, salt: String) -> String {
        guard !options.isEmpty else { return "" }
        return options[seed(day: day, salt: salt) % options.count]
    }

    // MARK: - Rappels

    /// Titre et texte d'une notification de rappel, écrits par Max.
    static func reminder(
        habit: String,
        time: String,
        streak: Int,
        target: Int = 1,
        unit: String = "",
        mood: Int?,
        day: Date
    ) -> (title: String, body: String) {
        let title = "Max · \(habit)"
        let goal = target > 1 ? " (\(target) \(unit.isEmpty ? "fois" : unit))" : ""
        let streakPart = streak >= 2 ? " 🔥 \(streak) jours !" : ""

        let options: [String]
        switch mood {
        case .some(1...2):
            options = [
                "Un petit « \(habit) » tout doux ? 🤎",
                "On fait « \(habit) » ensemble, sans pression ?",
                "Même un tout petit « \(habit) », ça compte !",
            ]
        case .some(4...5):
            options = [
                "C'est parti pour « \(habit) »\(goal) ! 💪",
                "Hop, « \(habit) » t'attend !",
                "On fonce sur « \(habit) » ?",
            ]
        default:
            options = [
                "C'est l'heure de « \(habit) »\(goal) !",
                "« \(habit) » t'attend, on y va ?",
                "\(time) : on fait « \(habit) » ? ✅",
            ]
        }
        return (title, pick(options, day: day, salt: "rem\(habit)\(time)") + streakPart)
    }

    /// Texte d'une notification reportée (« Plus tard »).
    static func snoozed(habit: String) -> (title: String, body: String) {
        ("Max · \(habit)", "Me revoilà ! On fait « \(habit) » ? ⏰")
    }

    /// Ce que Max dit dans l'app à propos du prochain rappel de la journée.
    static func nextReminder(habit: String, time: String, minutes: Int, streak: Int, mood: Int?) -> String {
        let when: String
        switch minutes {
        case ..<1: when = "C'est maintenant"
        case 1..<60: when = "Dans \(minutes) min"
        default: when = "À \(time)"
        }
        let tail = streak >= 2 ? " 🔥 \(streak)" : (mood.map { $0 <= 2 } == true ? ", tout doux" : "")
        return "\(when) : « \(habit) »\(tail)"
    }

    static func lateReminder(habit: String, time: String) -> String {
        "« \(habit) » (\(time)), il est encore temps !"
    }

    static func allDoneToday(day: Date) -> String {
        pick([
            "Tout est coché, je file faire la sieste ! 😴",
            "Journée parfaite, je suis fier de toi ! ⭐️",
            "Plus rien à faire, profite de ta soirée !",
        ], day: day, salt: "alldone")
    }

    // MARK: - Commentaires de statistiques

    /// Pose de Max adaptée à un taux de réussite.
    static func pose(forRate rate: Double?) -> String {
        guard let rate else { return Mood.defaultPose }
        switch rate {
        case ..<0.3: return "max-sad"
        case ..<0.55: return "max-worried"
        case ..<0.8: return "max-neutral"
        case ..<0.95: return "max-hello"
        default: return "max-relax"
        }
    }

    static func weekComment(rate: Double?, delta: Double?, perfectDays: Int, elapsedDays: Int, isCurrentWeek: Bool, mood: Double?) -> String {
        guard let rate else { return "Une semaine toute neuve, on la remplit ensemble ?" }
        let pct = Int((rate * 100).rounded())
        if isCurrentWeek, let mood, mood < 2.5 {
            return "Semaine pas facile, on ralentit un peu ? 🤎"
        }
        if let delta, delta >= 0.1 {
            return "+\(Int((delta * 100).rounded())) pts sur la semaine dernière, ça grimpe ! 📈"
        }
        switch rate {
        case 0.95...: return "Semaine parfaite, je suis tout fier ! ⭐️"
        case 0.75..<0.95: return "\(pct) % cette semaine, quelle régularité !"
        case 0.5..<0.75: return "\(pct) % : encore un petit effort et c'est top !"
        default: return "\(pct) % pour l'instant, on s'y remet ensemble ?"
        }
    }

    static func dashboardComment(progress: PlayerProgress, bestStreak: Int, rate30: Double?, moodAverage: Double?) -> String {
        if let moodAverage, moodAverage < 2.5 {
            return "Ces temps-ci c'est dur, on y va plus doucement ? 🤎"
        }
        if progress.fraction >= 0.8 {
            return "Plus que \(progress.xpNeeded - progress.xpIntoLevel) XP et c'est le niveau \(progress.level + 1) !"
        }
        if bestStreak >= 7 {
            return "\(bestStreak) jours de série, tu es inarrêtable 🔥"
        }
        if let rate30 {
            let pct = Int((rate30 * 100).rounded())
            return rate30 >= 0.7 ? "\(pct) % ce mois-ci, bravo champion !" : "\(pct) % ce mois-ci, on vise un peu plus haut ?"
        }
        return "Niveau \(progress.level) « \(progress.title) » : on continue comme ça !"
    }

    static func habitComment(name: String, info: StreakInfo, rate30: Double?, risk: HabitSchedule.TodayRisk) -> String {
        switch risk {
        case .freezeWillBeUsed: return "Pas fait ce soir ? Un gel ❄️ te protège."
        case .streakWillBreak: return "\(info.current) jours de série en jeu ce soir, on y va ?"
        case .none: break
        }
        if info.current > 0 && info.current == info.best && info.best >= 3 {
            return "Record en cours : \(info.current) jours ! 🏆"
        }
        if let next = HabitSchedule.milestones.first(where: { $0 > info.current }), info.current > 0, next - info.current <= 3 {
            return "Encore \(next - info.current) jour\(next - info.current > 1 ? "s" : "") et c'est la médaille des \(next) ! 🏅"
        }
        if let rate30 {
            return rate30 >= 0.8 ? "Ça devient une vraie habitude, bravo !" : "Et si on changeait l'heure du rappel ?"
        }
        return "On commence ensemble ?"
    }

    static func greeting(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: "Bonjour !"
        case 12..<18: "Bon après-midi !"
        default: "Bonsoir !"
        }
    }
}
