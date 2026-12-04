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

/// Réponse de Max à l'humeur : ouverture selon l'humeur + retour sur hier + programme du jour.
nonisolated enum MaxMoodReply {
    enum Tone { case gentle, steady, energetic }

    static func tone(for rating: Int) -> Tone {
        switch Mood.clamp(rating) {
        case 1, 2: .gentle
        case 3: .steady
        default: .energetic
        }
    }

    static let openers: [[String]] = [
        ["Je suis là pour toi. 🤎", "Ce n'est pas grave d'avoir un jour sans.", "Merci de me le dire, on y va tout doux."],
        ["Journée un peu molle ? Je comprends.", "Pas besoin d'être parfait aujourd'hui.", "On va se remettre en route tranquillement."],
        ["Ça va, c'est une bonne base !", "Une journée normale, parfaite pour garder le rythme.", "Tranquille mais présent, j'aime ça."],
        ["Super, content de te voir comme ça !", "Belle énergie aujourd'hui !", "Ton sourire, c'est mon carburant."],
        ["Waouh, quelle forme ! 🏆", "Tu rayonnes aujourd'hui !", "Pleine forme ? J'adore !"],
    ]

    static func compose(rating: Int, context: MoodContext, day: Date, custom: String? = nil) -> String {
        let rating = Mood.clamp(rating)
        var pool = openers[rating - 1]
        if let custom, !custom.isEmpty { pool.append(custom) }
        let opener = MaxLines.pick(pool, day: day, salt: "open\(rating)")
        let tone = tone(for: rating)
        return [opener, yesterdayLine(context, tone: tone, day: day), todayLine(context, tone: tone, day: day)]
            .compactMap { $0 }
            .joined(separator: " ")
    }

    // MARK: - Hier

    static func yesterdayLine(_ c: MoodContext, tone: Tone, day: Date) -> String? {
        var line: String?
        let planned = c.yesterdayPlanned
        let done = c.yesterdayDone.count

        if planned == 0 {
            line = nil
        } else if done >= planned {
            line = switch tone {
            case .gentle: "Et hier tu as tout réussi (\(done)/\(planned)), tu peux être fier de toi."
            case .steady: "Hier, journée parfaite : \(done)/\(planned) ⭐️"
            case .energetic: "Hier c'était carton plein (\(done)/\(planned)), on recommence ?"
            }
        } else if done > 0 {
            let names = list(c.yesterdayDone)
            let missed = c.yesterdayMissed.first.map { "« \($0) »" } ?? "une habitude"
            line = switch tone {
            case .gentle: "Hier tu as quand même fait \(names), c'est déjà beaucoup."
            case .steady: "Hier : \(done)/\(planned), avec \(names) de fait."
            case .energetic: "Hier \(done)/\(planned) ; \(missed) est passée à la trappe, on se rattrape aujourd'hui ?"
            }
        } else {
            line = switch tone {
            case .gentle: "Hier a été difficile aussi, on repart sans culpabiliser."
            case .steady: "Hier, rien n'a été coché : aujourd'hui est une nouvelle page."
            case .energetic: "Hier rien de coché ? Avec cette forme, on rattrape ça !"
            }
        }

        if let frozen = c.yesterdayFrozen.first {
            let freeze = "Un gel ❄️ a sauvé ta série « \(frozen) » hier."
            line = line.map { "\($0) \(freeze)" } ?? freeze
        }
        return line
    }

    // MARK: - Aujourd'hui

    static func todayLine(_ c: MoodContext, tone: Tone, day: Date) -> String {
        if c.todayPlanned == 0 {
            return switch tone {
            case .gentle: "Rien de prévu aujourd'hui : profites-en pour te reposer."
            case .steady: "Pas d'habitude prévue aujourd'hui, journée libre !"
            case .energetic: "Rien de prévu ? Parfait pour une activité bonus !"
            }
        }
        guard let next = c.todayPending.first else {
            return "Et tu as déjà tout coché aujourd'hui 🎉"
        }
        let at = next.time.map { " à \($0)" } ?? ""
        let remaining = c.todayPending.count

        switch tone {
        case .gentle:
            let easy = c.easiest ?? next.name
            return "Aujourd'hui, si tu ne fais qu'une chose, choisis « \(easy) »."
        case .steady:
            return remaining == 1
                ? "Il te reste « \(next.name) »\(at), et la journée est bouclée."
                : "Au programme : \(remaining) habitudes, on commence par « \(next.name) »\(at) ?"
        case .energetic:
            var text = "\(remaining) habitude\(remaining > 1 ? "s" : "") au programme, dont « \(next.name) »\(at)."
            if let streak = c.topStreak, streak.days >= 3 {
                text += " Ta série « \(streak.name) » est à \(streak.days) jours 🔥"
            }
            return text
        }
    }

    /// « « A » et « B » » ou « « A », « B » et 2 autres ».
    static func list(_ names: [String]) -> String {
        let quoted = names.map { "« \($0) »" }
        switch quoted.count {
        case 0: return ""
        case 1: return quoted[0]
        case 2: return "\(quoted[0]) et \(quoted[1])"
        default: return "\(quoted[0]), \(quoted[1]) et \(quoted.count - 2) autre\(quoted.count > 3 ? "s" : "")"
        }
    }
}
