import AppIntents
import SwiftUI
import WidgetKit

/// Petit widget : niveau, XP et prochaine habitude à valider.
struct ProgressWidget: Widget {
    let kind = "ProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            ProgressWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Progression")
        .description("Ton niveau, ton XP et la prochaine habitude à valider.")
        .supportedFamilies([.systemSmall])
    }
}

struct ProgressWidgetView: View {
    let entry: HabitEntry

    var body: some View {
        let progress = entry.progress
        let next = entry.habits.first { !$0.isDone }

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("Niv. \(progress.level)")
                    .font(.title2.weight(.bold))
                Spacer()
                if progress.xpToday > 0 {
                    Text("+\(progress.xpToday) XP")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.purple)
                }
            }
            Text(progress.title)
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(value: progress.fraction)
                .tint(.purple)
            Text("\(progress.xpIntoLevel)/\(progress.xpNeeded) XP")
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            if let next {
                Button(intent: ToggleHabitIntent(habitID: next.id)) {
                    HStack(spacing: 5) {
                        Image(systemName: "circle")
                        Text(next.name).lineLimit(1)
                        Spacer(minLength: 0)
                        if let time = next.reminderLabel {
                            Text(time).font(.caption2).foregroundStyle(next.status.color)
                        }
                    }
                    .font(.caption)
                    .padding(6)
                    .background(Color(hex: next.colorHex).opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
            } else if !entry.habits.isEmpty {
                Label("Tout est validé", systemImage: "checkmark.seal.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
    }
}
