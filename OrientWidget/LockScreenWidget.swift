#if os(iOS)
import AppIntents
import SwiftUI
import WidgetKit

/// Écran verrouillé (iPhone) : prochaine habitude à valider d'un tap, progression du jour.
struct LockScreenWidget: Widget {
    let kind = "LockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            LockScreenView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Orient — écran verrouillé")
        .description("Valide la prochaine habitude sans déverrouiller.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct LockScreenView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HabitEntry

    private var next: HabitSnapshot? { entry.habits.first { !$0.isDone } }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(entry.doneCount), in: 0...Double(max(1, entry.habits.count))) {
                Image(systemName: "checkmark")
            } currentValueLabel: {
                Text("\(entry.doneCount)/\(entry.habits.count)")
            }
            .gaugeStyle(.accessoryCircularCapacity)

        case .accessoryInline:
            if let next {
                Text("☐ \(next.name)\(next.reminderLabel.map { " · \($0)" } ?? "")")
            } else {
                Text(entry.habits.isEmpty ? "Rien de prévu" : "✓ Tout est validé")
            }

        default:
            if let next {
                Button(intent: ToggleHabitIntent(habitID: next.id)) {
                    HStack(spacing: 6) {
                        Image(systemName: next.status == .late ? "exclamationmark.circle" : "circle")
                            .font(.title3)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(next.name).font(.headline).lineLimit(1)
                            HStack(spacing: 4) {
                                Text(next.status.label)
                                if let time = next.reminderLabel { Text("· \(time)") }
                                if next.streak >= FlameTier.minimumStreak { Text("· 🔥\(next.streak)") }
                            }
                            .font(.caption)
                            Text("\(entry.doneCount)/\(entry.habits.count) aujourd'hui").font(.caption2)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
            } else {
                VStack(alignment: .leading) {
                    Label(entry.habits.isEmpty ? "Rien de prévu" : "Tout est validé", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                    Text("Niveau \(entry.progress.level)").font(.caption)
                }
            }
        }
    }
}
#endif
