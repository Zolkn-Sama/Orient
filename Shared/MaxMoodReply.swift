import Foundation

/// Ce que Max sait de la veille et de la journée pour répondre à l'humeur.
nonisolated struct MoodContext: Sendable, Equatable {
    struct Planned: Sendable, Equatable {
        var name: String
        /// Horaire de rappel le plus proche, ex. « 08:30 ».
        var time: String?
    }

    // Hier
    var yesterdayPlanned = 0
    var yesterdayDone: [String] = []
    var yesterdayMissed: [String] = []
    /// Habitudes dont la série a été sauvée par un gel hier.
    var yesterdayFrozen: [String] = []

    // Aujourd'hui
    var todayPlanned = 0
    /// Habitudes restantes, de la plus proche de l'heure actuelle à la plus lointaine.
    var todayPending: [Planned] = []
    /// L'habitude restante la plus souvent réussie (la « plus facile » pour se lancer).
    var easiest: String?
    /// Meilleure série en cours parmi les habitudes restantes.
    var topStreak: (name: String, days: Int)?

    static func == (a: MoodContext, b: MoodContext) -> Bool {
        a.yesterdayPlanned == b.yesterdayPlanned && a.yesterdayDone == b.yesterdayDone
            && a.yesterdayMissed == b.yesterdayMissed && a.yesterdayFrozen == b.yesterdayFrozen
            && a.todayPlanned == b.todayPlanned && a.todayPending == b.todayPending && a.easiest == b.easiest
            && a.topStreak?.name == b.topStreak?.name && a.topStreak?.days == b.topStreak?.days
    }
}

/// Réponse de Max à l'humeur : **une seule phrase courte**, dans l'esprit des répliques de RelaxMax
/// (« Un temps à sortir dehors ! », « Et si on faisait un peu de sport ? ») — Max propose, avec « on »,
/// en s'appuyant sur ce qui s'est passé hier ou sur ce qui reste à faire aujourd'hui.
nonisolated enum MaxMoodReply {
    enum Tone { case gentle, steady, energetic }

    static func tone(for rating: Int) -> Tone {
        switch Mood.clamp(rating) {
        case 1, 2: .gentle
        case 3: .steady
        default: .energetic
        }
    }

    static func compose(rating: Int, context c: MoodContext, day: Date, custom: String? = nil) -> String {
        let rating = Mood.clamp(rating)
        // Tout est déjà fait : rien à proposer, on félicite.
        if c.todayPlanned > 0 && c.todayPending.isEmpty {
            return MaxLines.pick(["Tout est coché, on s'offre une pause bien méritée ?",
                                  "Journée bouclée ! Un petit goûter pour fêter ça ?"],
                                 day: day, salt: "done\(rating)")
        }
        var candidates = lines(tone: tone(for: rating), context: c)
        if let custom, !custom.isEmpty { candidates.append(custom) }
        return MaxLines.pick(candidates, day: day, salt: "mood\(rating)")
    }

    /// Phrases possibles selon le contexte ; Max en choisit une par jour.
    static func lines(tone: Tone, context c: MoodContext) -> [String] {
        let next = c.todayPending.first
        let at = next?.time.map { " à \($0)" } ?? ""
        let yesterdayPerfect = c.yesterdayPlanned > 0 && c.yesterdayDone.count >= c.yesterdayPlanned
        var result: [String] = []

        switch tone {
        case .gentle:
            if let frozen = c.yesterdayFrozen.first {
                result.append("Ta série « \(frozen) » est bien au chaud grâce à un gel ❄️")
            }
            if yesterdayPerfect {
                result.append("Hier c'était parfait, aujourd'hui on souffle un peu ?")
            } else if let done = c.yesterdayDone.first {
                result.append("Bravo pour « \(done) » hier ! Aujourd'hui, on y va tout doux.")
            } else if c.yesterdayPlanned > 0 {
                result.append("Nouvelle journée, nouveau départ, on y va doucement ?")
            }
            if let easy = c.easiest ?? next?.name {
                result.append("Et si on faisait juste « \(easy) » ensemble ?")
            }
            if c.todayPlanned == 0 {
                result.append("Rien de prévu : un bon plaid et on se repose ?")
            }

        case .steady:
            if yesterdayPerfect {
                result.append("Hier 100 % ! On continue sur cette lancée ?")
            } else if let missed = c.yesterdayMissed.first, c.yesterdayPlanned > 0 {
                result.append("On rattrape « \(missed) » aujourd'hui ?")
            }
            if let next {
                result.append("Prochaine étape : « \(next.name) »\(at), on y va ?")
            }
            if c.todayPlanned == 0 {
                result.append("Journée libre ! Une petite balade, ça te dit ?")
            }

        case .energetic:
            if let streak = c.topStreak, streak.days >= 3 {
                result.append("« \(streak.name) » en est à \(streak.days) jours 🔥 On l'allonge ?")
            }
            if yesterdayPerfect {
                result.append("Carton plein hier, on remet ça ?")
            } else if let missed = c.yesterdayMissed.first, c.yesterdayPlanned > 0 {
                result.append("Avec cette forme, on rattrape « \(missed) » ?")
            }
            if let next {
                result.append("En forme ! On attaque « \(next.name) »\(at) ?")
            }
            if c.todayPlanned == 0 {
                result.append("Rien de prévu ? Et si on faisait un peu de sport ?")
            }
        }

        if result.isEmpty {
            result.append(tone == .gentle ? "Je reste avec toi aujourd'hui 🤎" : "On passe une belle journée ensemble ?")
        }
        return result
    }
}
