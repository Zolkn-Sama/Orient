import AppIntents
import SwiftUI
import WidgetKit

struct HabitWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitEntry

    private var maxItems: Int {
        switch family {
        case .systemSmall: 3
        case .systemMedium: 4
        default: 8
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 5 : 7) {
            header
            if entry.habits.isEmpty {
                Spacer()
                Text("Rien de prévu aujourd'hui")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ForEach(entry.habits.prefix(maxItems)) { habit in
                    HabitWidgetRow(habit: habit, compact: family == .systemSmall)
                }
                if entry.habits.count > maxItems {
                    Text("+ \(entry.habits.count - maxItems) autre(s)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text("Aujourd'hui")
                .font(family == .systemSmall ? .subheadline.weight(.semibold) : .headline)
            if family != .systemSmall {
                Text("Niv. \(entry.progress.level)")
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(.purple.opacity(0.2), in: Capsule())
            }
            Spacer()
            Text("\(entry.doneCount)/\(entry.habits.count)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(entry.doneCount == entry.habits.count && !entry.habits.isEmpty ? .green : .secondary)
        }
    }
}

private struct HabitWidgetRow: View {
    let habit: HabitSnapshot
    let compact: Bool

    var body: some View {
        let color = Color(hex: habit.colorHex)
        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
            HStack(spacing: 7) {
                checkbox(color: color)
                if !compact {
                    Image(systemName: habit.symbol)
                        .foregroundStyle(color)
                        .frame(width: 18)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(habit.name)
                        .font(compact ? .caption : .callout)
                        .lineLimit(1)
                        .strikethrough(habit.isDone, color: .secondary)
                        .foregroundStyle(habit.isDone ? .secondary : .primary)
                    if !compact {
                        statusLine
                    }
                }
                Spacer(minLength: 0)
                if habit.target > 1 && !habit.isDone {
                    Text("\(habit.count)/\(habit.target)")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if !compact && habit.freezes > 0 {
                    Text("❄️\(habit.freezes)")
                        .font(.caption2)
                }
                if habit.streak > 0 {
                    Text(compact ? "🔥\(habit.streak)" : "🔥 \(habit.streak)")
                        .font(.caption)
                        .monospacedDigit()
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Petit indice « validée / en retard / à faire » sous le nom.
    private var statusLine: some View {
        HStack(spacing: 3) {
            Image(systemName: habit.status.symbol)
            Text(habit.status.label)
            if let reminder = habit.reminderLabel, habit.status != .done {
                Text("· \(reminder)")
            }
        }
        .font(.system(size: 9, weight: .medium))
        .foregroundStyle(habit.status.color)
    }

    @ViewBuilder
    private func checkbox(color: Color) -> some View {
        let side: CGFloat = compact ? 15 : 19
        ZStack(alignment: .topTrailing) {
            if habit.target > 1 && !habit.isDone {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.4), lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: CGFloat(habit.count) / CGFloat(habit.target))
                        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: side, height: side)
                .padding(1)
            } else {
                Image(systemName: habit.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(habit.isDone ? color : .secondary)
                    .font(compact ? .body : .title3)
            }
            // Pastille « non validée » : orange si en retard, grise sinon.
            if !habit.isDone {
                Circle()
                    .fill(habit.status == .late ? Color.orange : Color.secondary.opacity(0.6))
                    .frame(width: 6, height: 6)
                    .offset(x: 2, y: -2)
            }
        }
    }
}
