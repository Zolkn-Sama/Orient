import Foundation
#if canImport(AppKit)
import AppKit
#else
import UIKit
#endif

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

    /// Réponse de Max à l'humeur du jour, liée aux activités d'hier et au programme d'aujourd'hui.
    static func reply(for rating: Int, habits: [Habit], now: Date = .now) -> String {
        MaxMoodReply.compose(
            rating: rating,
            context: moodContext(habits: habits, now: now),
            day: now,
            custom: customReplies?[Mood.clamp(rating) - 1]
        )
    }

    /// Rassemble ce que Max sait d'hier et d'aujourd'hui.
    static func moodContext(habits: [Habit], now: Date) -> MoodContext {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return MoodContext() }
        let rules = AppSettings.freezeRules
        let ordered = AppModel.sorted(habits)

        func planned(on day: Date) -> [Habit] {
            ordered.filter { $0.isScheduled(on: day) && calendar.startOfDay(for: $0.createdAt) <= day }
        }

        var context = MoodContext()
        let plannedYesterday = planned(on: yesterday)
        context.yesterdayPlanned = plannedYesterday.count
        context.yesterdayDone = plannedYesterday.filter { $0.isDone(on: yesterday) }.map(\.name)
        context.yesterdayMissed = plannedYesterday.filter { !$0.isDone(on: yesterday) }.map(\.name)

        let infos = Dictionary(uniqueKeysWithValues: habits.map { ($0.id, $0.streakInfo(asOf: now, rules: rules)) })
        context.yesterdayFrozen = plannedYesterday
            .filter { infos[$0.id]?.frozenDays.contains(yesterday) ?? false }
            .map(\.name)

        let plannedToday = planned(on: today)
        context.todayPlanned = plannedToday.count
        let pending = Habit.byProximity(plannedToday.filter { !$0.isDone(on: now) }, now: now)
        context.todayPending = pending.map { MoodContext.Planned(name: $0.name, time: $0.nearestReminderLabel(to: now)) }
        context.easiest = pending.max { successRate($0, now: now) < successRate($1, now: now) }?.name
        if let best = pending.max(by: { (infos[$0.id]?.current ?? 0) < (infos[$1.id]?.current ?? 0) }),
           let days = infos[best.id]?.current, days > 0 {
            context.topStreak = (best.name, days)
        }
        return context
    }

    /// Taux de réussite sur les 14 derniers jours prévus (hors aujourd'hui).
    private static func successRate(_ habit: Habit, now: Date) -> Double {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let days = (1...14).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
            .filter { habit.isScheduled(on: $0) && calendar.startOfDay(for: habit.createdAt) <= $0 }
        guard !days.isEmpty else { return 0 }
        return Double(days.filter { habit.isDone(on: $0) }.count) / Double(days.count)
    }

    private static var cache: [String: PlatformImage] = [:]

    static func image(named name: String) -> PlatformImage? {
        if let cached = cache[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let image = PlatformImage(contentsOfFile: url.path) else { return nil }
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
