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

    // MARK: - Réponse à l'humeur

    /// Répliques supplémentaires par humeur (1 = 😢 … 5 = 😄).
    static let moodPools: [[String]] = [
        [
            "Ce n'est pas grave d'avoir un jour sans. Je reste avec toi. 🤎",
            "On y va tout doux aujourd'hui : une seule petite chose, et c'est déjà bien.",
            "Tu veux qu'on respire ensemble ? Inspire… expire… Voilà.",
            "Un verre d'eau, un peu de lumière, et on verra la suite ensemble.",
        ],
        [
            "Journée un peu molle ? On choisit une habitude facile pour se lancer.",
            "Pas besoin d'être parfait, juste de commencer. Je compte sur toi !",
            "Et si on faisait la plus courte de tes activités pour se remettre en route ?",
            "Je te garde une place au calme, reviens me voir quand tu veux.",
        ],
        [
            "Ça va, c'est déjà une bonne base ! On avance pas à pas.",
            "Une journée normale, parfaite pour garder le rythme.",
            "On coche une ou deux habitudes et on verra où ça nous mène ?",
            "Tranquille mais présent : c'est comme ça qu'on construit une série.",
        ],
        [
            "Super ! Profitons-en pour avancer sur tes habitudes.",
            "Belle énergie ! Je sens qu'on va remplir la journée.",
            "Content de te voir comme ça ! On vise la journée parfaite ?",
            "Ton sourire, c'est mon carburant. Allez, on y va !",
        ],
        [
            "Waouh, quelle forme ! C'est le jour pour battre un record. 🏆",
            "Tu rayonnes ! On en profite pour tout cocher ?",
            "Pleine forme ? Alors on bouge, on crée, on avance !",
            "Je suis tout fier de toi. On garde cette énergie jusqu'au soir !",
        ],
    ]

    /// Réplique de Max après le choix de l'humeur. La réplique personnalisée (fichier privé) fait partie du tirage.
    static func moodReply(rating: Int, day: Date, custom: String?) -> String {
        var pool = moodPools[Mood.clamp(rating) - 1]
        if let custom, !custom.isEmpty { pool.insert(custom, at: 0) }
        return pick(pool, day: day, salt: "mood\(rating)")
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
        let streakPart: String
        switch streak {
        case 0: streakPart = ""
        case 1: streakPart = " Ta série a commencé hier, on continue ?"
        default: streakPart = " 🔥 \(streak) jours d'affilée, ne lâche rien !"
        }

        let options: [String]
        switch mood {
        case .some(1...2):
            options = [
                "Il est \(time). Juste un petit « \(habit) »\(goal), à ton rythme, sans pression. 🤎",
                "Coucou, c'est l'heure de « \(habit) ». Même un tout petit peu, ça compte.",
                "\(time) : je te rappelle « \(habit) ». Je suis fier de toi rien que pour essayer.",
            ]
        case .some(4...5):
            options = [
                "\(time) ! C'est parti pour « \(habit) »\(goal), avec toute cette énergie ! 💪",
                "Hop, « \(habit) » t'attend ! On garde le rythme ?",
                "C'est l'heure de « \(habit) ». Tu es en forme, on fonce !",
            ]
        default:
            options = [
                "Il est \(time) : c'est le moment de « \(habit) »\(goal).",
                "Petit rappel de ma part : « \(habit) » t'attend.",
                "« \(habit) », c'est maintenant ! Je te prépare une case à cocher. ✅",
            ]
        }
        return (title, pick(options, day: day, salt: "rem\(habit)\(time)") + streakPart)
    }

    /// Texte d'une notification reportée (« Plus tard »).
    static func snoozed(habit: String) -> (title: String, body: String) {
        ("Max · \(habit)", "Je reviens comme promis : on fait « \(habit) » maintenant ? ⏰")
    }

    /// Ce que Max dit dans l'app à propos du prochain rappel de la journée.
    static func nextReminder(habit: String, time: String, minutes: Int, streak: Int, mood: Int?) -> String {
        let when: String
        switch minutes {
        case ..<1: when = "C'est maintenant"
        case 1..<60: when = "Dans \(minutes) min"
        default: when = "À \(time)"
        }
        let tail: String
        if streak >= 2 {
            tail = " — \(streak) jours de série à protéger 🔥"
        } else if let mood, mood <= 2 {
            tail = ", tout en douceur"
        } else {
            tail = ""
        }
        return "\(when) : « \(habit) »\(tail)."
    }

    static func lateReminder(habit: String, time: String) -> String {
        "« \(habit) » était prévue à \(time). Pas de souci, il est encore temps !"
    }

    static func allDoneToday(day: Date) -> String {
        pick([
            "Tout est coché pour aujourd'hui. Je fais une sieste bien méritée ! 😴",
            "Journée parfaite ! Je suis fier de toi. ⭐️",
            "Rien d'autre à faire : profite de ta soirée !",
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
        guard let rate else {
            return "Pas encore de données cette semaine. On commence aujourd'hui ?"
        }
        let pct = Int((rate * 100).rounded())
        var text: String
        switch rate {
        case 0.95...:
            text = "\(pct) % cette semaine, c'est exceptionnel !"
        case 0.75..<0.95:
            text = "\(pct) % de réussite, très belle semaine !"
        case 0.5..<0.75:
            text = "\(pct) % : la moitié du chemin est faite, on peut faire encore mieux."
        default:
            text = "\(pct) % pour l'instant. Pas de panique, chaque case cochée compte."
        }
        if let delta, abs(delta) >= 0.05 {
            let pts = Int((abs(delta) * 100).rounded())
            text += delta > 0 ? " +\(pts) pts par rapport à la semaine dernière 📈" : " C'est \(pts) pts de moins que la semaine dernière, on remonte ?"
        }
        if perfectDays > 0 {
            text += " \(perfectDays) jour\(perfectDays > 1 ? "s" : "") parfait\(perfectDays > 1 ? "s" : "") ⭐️"
        }
        if isCurrentWeek, let mood, mood < 2.5 {
            text += " Et prends soin de toi, ton humeur a été basse ces jours-ci. 🤎"
        }
        return text
    }

    static func dashboardComment(progress: PlayerProgress, bestStreak: Int, rate30: Double?, moodAverage: Double?) -> String {
        var parts: [String] = []
        let missing = progress.xpNeeded - progress.xpIntoLevel
        if progress.fraction >= 0.8 {
            parts.append("Plus que \(missing) XP avant le niveau \(progress.level + 1) !")
        } else {
            parts.append("Niveau \(progress.level), « \(progress.title) ». ")
        }
        if bestStreak >= 7 {
            parts.append("Ta meilleure série en cours atteint \(bestStreak) jours 🔥")
        } else if bestStreak > 0 {
            parts.append("Ta série monte à \(bestStreak) jour\(bestStreak > 1 ? "s" : ""), encore un effort pour la semaine complète.")
        }
        if let rate30 {
            let pct = Int((rate30 * 100).rounded())
            parts.append(rate30 >= 0.7 ? "\(pct) % de réussite sur 30 jours, bravo !" : "\(pct) % sur 30 jours : on vise un peu plus haut ?")
        }
        if let moodAverage {
            if moodAverage >= 4 {
                parts.append("Et tu sembles de bonne humeur ces temps-ci 😄")
            } else if moodAverage < 2.5 {
                parts.append("Ton humeur est basse ces temps-ci, n'hésite pas à alléger tes journées. 🤎")
            }
        }
        return parts.joined(separator: " ")
    }

    static func habitComment(name: String, info: StreakInfo, rate30: Double?, risk: HabitSchedule.TodayRisk) -> String {
        switch risk {
        case .freezeWillBeUsed:
            return "Si « \(name) » n'est pas faite ce soir, j'utiliserai un gel ❄️ pour sauver ta série."
        case .streakWillBreak:
            return "Attention, ta série de \(info.current) jours est en jeu ce soir !"
        case .none:
            break
        }
        if info.current > 0 && info.current == info.best && info.best >= 3 {
            return "Record personnel en cours : \(info.current) jours ! 🏆"
        }
        if let next = HabitSchedule.milestones.first(where: { $0 > info.current }), info.current > 0, next - info.current <= 3 {
            return "Plus que \(next - info.current) jour\(next - info.current > 1 ? "s" : "") pour la médaille des \(next) jours 🏅"
        }
        if let rate30 {
            let pct = Int((rate30 * 100).rounded())
            return rate30 >= 0.8 ? "\(pct) % de réussite ce mois-ci, c'est une vraie habitude maintenant !" : "\(pct) % ce mois-ci. Un rappel à une meilleure heure aiderait peut-être ?"
        }
        return "On commence cette habitude ensemble ?"
    }

    static func greeting(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: "Bonjour !"
        case 12..<18: "Bon après-midi !"
        default: "Bonsoir !"
        }
    }
}
