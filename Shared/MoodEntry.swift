import Foundation
import SwiftData

/// Humeur d'une journée (1 = très mal … 5 = en pleine forme), donnée en un clic à Max.
@Model
final class MoodEntry {
    var id: UUID = UUID()
    /// Début de la journée concernée (une seule humeur par jour).
    var day: Date = Date()
    var rating: Int = 3
    var updatedAt: Date = Date()

    init(day: Date, rating: Int) {
        self.id = UUID()
        self.day = Calendar.current.startOfDay(for: day)
        self.rating = Mood.clamp(rating)
        self.updatedAt = .now
    }
}

/// Échelle d'humeur et répliques de Max.
nonisolated enum Mood {
    static let range = 1...5

    static let emojis = ["😢", "😟", "😐", "🙂", "😄"]
    static let labels = ["Pas bien", "Bof", "Ça va", "Bien", "En pleine forme"]
    /// Pose de Max associée à chaque humeur (fichiers générés par scripts/prepare-max.sh).
    static let poses = ["max-sad", "max-worried", "max-neutral", "max-hello", "max-relax"]
    static let defaultPose = "max-hello"

    static let question = "Comment vas-tu aujourd'hui ?"

    /// Répliques par défaut si le fichier privé de Max est absent.
    static let fallbackReplies = [
        "Je suis là pour toi. Une petite pause au calme ?",
        "Une journée en douceur, ça te dit ?",
        "Prenons le temps de respirer un peu ensemble.",
        "Super ! Garde ce rythme, tu gères.",
        "Quelle énergie ! On en profite pour bouger ?",
    ]

    static func clamp(_ rating: Int) -> Int { min(range.upperBound, max(range.lowerBound, rating)) }

    static func emoji(_ rating: Int) -> String { emojis[clamp(rating) - 1] }
    static func label(_ rating: Int) -> String { labels[clamp(rating) - 1] }
    static func pose(_ rating: Int?) -> String { rating.map { poses[clamp($0) - 1] } ?? defaultPose }

    /// Lit les répliques : une ligne par humeur (ligne 1 = 😢 … ligne 5 = 😄).
    /// La question « Comment vas-tu aujourd'hui ? » en début de ligne est retirée.
    static func parseReplies(_ text: String) -> [String] {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { line -> String in
                guard line.lowercased().hasPrefix(question.lowercased()) else { return line }
                return String(line.dropFirst(question.count)).trimmingCharacters(in: .whitespaces)
            }
            .map { line in
                // Première lettre en majuscule pour un rendu homogène.
                line.prefix(1).uppercased() + line.dropFirst()
            }
        guard lines.count >= range.count else { return fallbackReplies }
        return Array(lines.prefix(range.count))
    }
}
