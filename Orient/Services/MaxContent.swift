import AppKit

/// Illustrations et répliques de Max, embarquées depuis Orient/Max/ (contenu privé, non versionné).
/// Si elles sont absentes (build sans ces fichiers), l'app utilise un emoji et des répliques par défaut.
enum MaxContent {
    /// Répliques personnelles (fichier privé RépliqueMax.txt), une par humeur ; nil si absent.
    static let customReplies: [String]? = {
        guard let url = Bundle.main.url(forResource: "RepliquesMax", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let replies = Mood.parseReplies(text)
        return replies == Mood.fallbackReplies ? nil : replies
    }()

    /// Réponse de Max à l'humeur du jour : la réplique personnelle s'ajoute aux répliques de Max.
    static func reply(for rating: Int, on day: Date = .now) -> String {
        MaxLines.moodReply(rating: rating, day: day, custom: customReplies?[Mood.clamp(rating) - 1])
    }

    private static var cache: [String: NSImage] = [:]

    static func image(named name: String) -> NSImage? {
        if let cached = cache[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = NSImage(contentsOf: url) else { return nil }
        cache[name] = image
        return image
    }
}

/// Ce que Max dit du prochain rappel de la journée, d'après les horaires choisis par la personne.
enum MaxReminderLine {
    static func make(habits: [Habit], mood: Int?, now: Date = .now) -> String? {
        let todays = habits.filter { $0.isScheduled(on: now) }
        guard !todays.isEmpty else { return nil }
        let pending = todays.filter { !$0.isDone(on: now) }
        if pending.isEmpty { return MaxLines.allDoneToday(day: now) }

        let calendar = Calendar.current
        let c = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)

        // Prochain horaire à venir.
        let upcoming = pending.flatMap { habit in
            habit.remindersEnabled ? habit.reminderTimes.map { (habit, $0) } : []
        }
        .filter { $0.1.hour * 60 + $0.1.minute >= nowMinutes }
        .min { ($0.1.hour, $0.1.minute) < ($1.1.hour, $1.1.minute) }

        if let (habit, time) = upcoming {
            return MaxLines.nextReminder(
                habit: habit.name, time: time.label,
                minutes: time.hour * 60 + time.minute - nowMinutes,
                streak: habit.streak, mood: mood
            )
        }

        // Sinon, le rappel déjà passé le plus récent.
        let late = pending.flatMap { habit in
            habit.remindersEnabled ? habit.reminderTimes.map { (habit, $0) } : []
        }
        .max { ($0.1.hour, $0.1.minute) < ($1.1.hour, $1.1.minute) }
        if let (habit, time) = late {
            return MaxLines.lateReminder(habit: habit.name, time: time.label)
        }
        return "Il te reste \(pending.count) habitude\(pending.count > 1 ? "s" : "") à cocher aujourd'hui."
    }
}
