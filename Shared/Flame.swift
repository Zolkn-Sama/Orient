import SwiftUI

/// Flammes de série : elles apparaissent à partir de 3 jours d'affilée et grandissent par paliers.
nonisolated enum FlameTier: Int, CaseIterable, Comparable, Sendable {
    case none, flame, blaze, blue, legendary

    /// Série minimale pour allumer la première flamme.
    static let minimumStreak = 3

    init(streak: Int) {
        switch streak {
        case ..<Self.minimumStreak: self = .none
        case ..<7: self = .flame
        case ..<14: self = .blaze
        case ..<30: self = .blue
        default: self = .legendary
        }
    }

    /// Série nécessaire pour atteindre ce palier.
    var threshold: Int {
        switch self {
        case .none: 0
        case .flame: Self.minimumStreak
        case .blaze: 7
        case .blue: 14
        case .legendary: 30
        }
    }

    var name: String {
        switch self {
        case .none: "Pas encore de flamme"
        case .flame: "Flamme"
        case .blaze: "Brasier"
        case .blue: "Flamme bleue"
        case .legendary: "Flamme légendaire"
        }
    }

    var next: FlameTier? { FlameTier(rawValue: rawValue + 1) }

    var colors: [Color] {
        switch self {
        case .none: [.gray, .gray]
        case .flame: [.yellow, .orange]
        case .blaze: [.orange, .red]
        case .blue: [.cyan, .blue]
        case .legendary: [.pink, .purple]
        }
    }

    static func < (a: FlameTier, b: FlameTier) -> Bool { a.rawValue < b.rawValue }
}

/// Badge flamme + nombre de jours ; rien en dessous de 3 jours.
struct FlameBadge: View {
    let streak: Int
    var compact = false

    var body: some View {
        let tier = FlameTier(streak: streak)
        if tier != .none {
            HStack(spacing: 2) {
                Image(systemName: tier >= .blaze ? "flame.circle.fill" : "flame.fill")
                    .foregroundStyle(LinearGradient(colors: tier.colors, startPoint: .bottom, endPoint: .top))
                    .font(compact ? .caption : .callout)
                Text("\(streak)")
                    .font((compact ? Font.caption : .callout).weight(.semibold))
                    .monospacedDigit()
            }
            .padding(.horizontal, compact ? 0 : 6)
            .padding(.vertical, compact ? 0 : 2)
            .background {
                if !compact && tier >= .blaze {
                    Capsule().fill(tier.colors[1].opacity(0.15))
                }
            }
            .help("\(tier.name) : \(streak) jours d'affilée")
            .accessibilityLabel("\(tier.name), série de \(streak) jours")
        }
    }
}
