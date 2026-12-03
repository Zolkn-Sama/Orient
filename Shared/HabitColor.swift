import AppKit
import SwiftUI

extension Color {
    /// Couleur depuis une chaîne « #RRGGBB » ; vert par défaut si invalide.
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            self = .green
            return
        }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

extension Color {
    /// « #RRGGBB » en sRGB, pour stocker une couleur choisie librement.
    var hexString: String? {
        guard let rgb = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        let r = Int((rgb.redComponent * 255).rounded())
        let g = Int((rgb.greenComponent * 255).rounded())
        let b = Int((rgb.blueComponent * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}

nonisolated enum HabitPalette {
    static let colors: [String] = [
        "#34C759", "#30B0C7", "#007AFF", "#5856D6", "#AF52DE",
        "#FF2D55", "#FF3B30", "#FF9500", "#FFCC00", "#8E8E93",
    ]

    static let symbols: [String] = [
        "checkmark.circle", "figure.run", "dumbbell", "book", "drop",
        "bed.double", "leaf", "brain.head.profile", "pills", "fork.knife",
        "music.note", "pencil", "laptopcomputer", "heart", "sun.max",
        "moon.stars", "cup.and.saucer", "bicycle", "figure.mind.and.body", "globe",
    ]
}
