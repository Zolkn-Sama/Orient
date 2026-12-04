import SwiftData
import SwiftUI

/// Check d'humeur avec Max : une question, cinq émojis, un clic, et Max répond.
struct MaxMoodCard: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \MoodEntry.day, order: .reverse) private var moods: [MoodEntry]
    @Query private var habits: [Habit]
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var hovered: Int?

    private var today: MoodEntry? {
        moods.first { Calendar.current.isDateInToday($0.day) }
    }

    private var compact: Bool { sizeClass == .compact }

    var body: some View {
        let rating = today?.rating
        let avatar = MaxAvatar(pose: Mood.pose(rating), size: compact ? 70 : 120)
            .id(Mood.pose(rating))
            .transition(.scale(scale: 0.85).combined(with: .opacity))

        Group {
            if compact {
                // iPhone : Max et sa bulle en haut, les émojis sur toute la largeur en dessous.
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .center, spacing: 12) {
                        avatar
                        bubble(rating: rating)
                    }
                    emojiRow(rating: rating)
                    footer(rating: rating)
                }
            } else {
                HStack(alignment: .center, spacing: 16) {
                    avatar
                    VStack(alignment: .leading, spacing: 12) {
                        bubble(rating: rating)
                        emojiRow(rating: rating)
                        footer(rating: rating)
                    }
                }
            }
        }
        .padding(compact ? 12 : 16)
        .background(
            LinearGradient(colors: [Color.maxCream, Color.maxCream.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 18)
        )
        .padding(.vertical, 4)
    }

    private func bubble(rating: Int?) -> some View {
        SpeechBubble {
            VStack(alignment: .leading, spacing: 4) {
                Text(rating == nil ? "Max · \(MaxLines.greeting(at: .now))" : "Max")
                    .font(.caption.weight(.bold)).foregroundStyle(Color.maxBrown)
                Text(rating.map { MaxContent.reply(for: $0, habits: habits) } ?? Mood.question)
                    .font(compact ? .callout.weight(.medium) : .title3.weight(.medium))
                    .fixedSize(horizontal: false, vertical: true)
                    .id(rating ?? 0)
                    .textSelection(.enabled)
                    .transition(.opacity)
            }
        }
    }

    private func emojiRow(rating: Int?) -> some View {
        HStack(spacing: compact ? 0 : 8) {
            ForEach(Mood.range, id: \.self) { value in
                EmojiButton(
                    emoji: Mood.emoji(value),
                    label: Mood.label(value),
                    isSelected: rating == value,
                    isDimmed: rating != nil && rating != value && hovered != value,
                    compact: compact
                ) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                        model.setMood(value)
                    }
                }
                .onHover { hovered = $0 ? value : (hovered == value ? nil : hovered) }
                if compact && value < Mood.range.upperBound { Spacer(minLength: 4) }
            }
            if !compact { Spacer(minLength: 0) }
        }
    }

    @ViewBuilder
    private func footer(rating: Int?) -> some View {
        if let line = MaxReminderLine.make(habits: habits, mood: rating) {
            Label(line, systemImage: "bell.badge")
                .font(compact ? .footnote : .callout)
                .foregroundStyle(Color.maxBrown)
                .fixedSize(horizontal: false, vertical: true)
        }
        Text(rating.map { "Humeur du jour : \(Mood.label($0)) · \(compact ? "touche" : "clique") un autre émoji pour changer" }
             ?? (compact ? "Un geste suffit pour répondre à Max." : "Un clic suffit pour répondre à Max."))
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

/// Illustration de Max, ou un ourson emoji si les illustrations ne sont pas embarquées.
struct MaxAvatar: View {
    let pose: String
    var size: CGFloat = 120

    var body: some View {
        if let image = MaxContent.image(named: pose) {
            Image(platformImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .shadow(color: .black.opacity(0.12), radius: 6, y: 4)
        } else {
            Text("🧸")
                .font(.system(size: size * 0.6))
                .frame(width: size, height: size)
        }
    }
}

private struct EmojiButton: View {
    let emoji: String
    let label: String
    let isSelected: Bool
    let isDimmed: Bool
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(emoji)
                .font(.system(size: compact ? 24 : 30))
                .frame(width: compact ? 40 : 50, height: compact ? 40 : 50)
                .background(
                    Circle().fill(isSelected ? Color.maxBrown.opacity(0.22) : Color.white.opacity(0.55))
                )
                .overlay(Circle().strokeBorder(isSelected ? Color.maxBrown : .clear, lineWidth: 2))
                .scaleEffect(isSelected ? 1.12 : 1)
                .opacity(isDimmed ? 0.45 : 1)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Max qui commente : avatar + bulle. Utilisé sur toutes les pages.
struct MaxSays: View {
    let pose: String
    let text: String
    var title: String = "Max"
    var avatarSize: CGFloat = 72

    @AppStorage(AppSettings.Key.maxEnabled, store: AppSettings.defaults) private var maxEnabled = true

    var body: some View {
        if maxEnabled {
            HStack(alignment: .center, spacing: 14) {
                MaxAvatar(pose: pose, size: avatarSize)
                SpeechBubble {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.caption.weight(.bold)).foregroundStyle(Color.maxBrown)
                        Text(text)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(12)
            .background(Color.maxCream.opacity(0.7), in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

struct SpeechBubble<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
            .overlay(alignment: .leading) {
                // Petite pointe vers Max.
                Image(systemName: "arrowtriangle.left.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.background.opacity(0.85))
                    .offset(x: -9)
            }
    }
}

extension Color {
    /// Palette de la maquette RelaxMax.
    static let maxBrown = Color(red: 0.69, green: 0.53, blue: 0.38)
    static let maxCream = Color(red: 0.98, green: 0.92, blue: 0.85)
}
