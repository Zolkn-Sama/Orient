import Foundation
import SwiftData

/// Dossier pour ranger les habitudes (ex. « Sport », « Bien-être », « Travail »).
@Model
final class HabitFolder {
    var id: UUID = UUID()
    var name: String = ""
    var symbol: String = "folder"
    var colorHex: String = "#B0875F"
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    /// Dernière modification (synchronisation : la plus récente gagne).
    var updatedAt: Date = Date()

    init(name: String, symbol: String = "folder", colorHex: String = "#B0875F", sortOrder: Int = 0) {
        self.id = UUID()
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = .now
    }

    static let suggestedSymbols = [
        "folder", "figure.run", "heart", "leaf", "brain.head.profile", "book",
        "briefcase", "house", "paintpalette", "moon.stars", "fork.knife", "person.2",
    ]
}
