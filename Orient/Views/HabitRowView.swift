import SwiftUI

struct HabitRowView: View {
    let habit: Habit
    let date: Date
    let interactive: Bool
    let onToggle: () -> Void

    private var count: Int { habit.count(on: date) }
    private var isDone: Bool { habit.isDone(on: date) }
    private var color: Color { Color(hex: habit.colorHex) }

    var body: some View {
        let info = habit.streakInfo(asOf: date)

        HStack(spacing: 12) {
            if interactive {
                Button(action: onToggle) { checkbox }
                    .buttonStyle(.plain)
                    .help(helpText)
            }

            Image(systemName: habit.symbol)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .strikethrough(interactive && isDone, color: .secondary)
                    .foregroundStyle(interactive && isDone ? .secondary : .primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if interactive {
                    statusLine(info: info)
                }
            }

            Spacer()

            if interactive && habit.target > 1 {
                Text("\(count)/\(habit.target)")
                    .font(.callout.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(isDone ? color : .secondary)
            }

            if info.freezesAvailable > 0 {
                Label("\(info.freezesAvailable)", systemImage: "snowflake")
                    .font(.caption)
                    .foregroundStyle(.cyan)
                    .labelStyle(.titleAndIcon)
                    .help("\(info.freezesAvailable) gel(s) disponible(s) : un jour manqué ne cassera pas la série")
            }

            if info.current > 0 {
                Text("🔥 \(info.current)")
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                    .help("Série : \(info.current) jour(s) prévu(s) d'affilée — record : \(info.best)")
            }
        }
        .padding(.vertical, 4)
        .opacity(interactive ? 1 : 0.6)
    }

    /// Indice « validée / en retard / à faire » et ce qui se passera à minuit.
    private func statusLine(info: StreakInfo) -> some View {
        let status = habit.status(on: date)
        let risk = HabitSchedule.todayRisk(info: info, isScheduledToday: true, isDoneToday: isDone)
        return HStack(spacing: 6) {
            Label(status.label, systemImage: status.symbol)
                .foregroundStyle(status.color)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(status.color.opacity(0.12), in: Capsule())
            switch risk {
            case .freezeWillBeUsed:
                Label("Un gel sera utilisé à minuit", systemImage: "snowflake")
                    .foregroundStyle(.cyan)
            case .streakWillBreak:
                Label("Série en jeu ce soir", systemImage: "flame")
                    .foregroundStyle(.orange)
            case .none:
                EmptyView()
            }
        }
        .font(.caption2.weight(.medium))
        .labelStyle(.titleAndIcon)
    }

    @ViewBuilder
    private var checkbox: some View {
        if habit.target > 1 && !isDone {
            ZStack {
                Circle().stroke(.secondary.opacity(0.4), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: CGFloat(count) / CGFloat(habit.target))
                    .stroke(color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "plus")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(color)
            }
            .frame(width: 20, height: 20)
            .padding(2)
        } else {
            Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isDone ? color : .secondary)
                .contentTransition(.symbolEffect(.replace))
        }
    }

    private var helpText: String {
        if isDone { return habit.target > 1 ? "Remettre à zéro" : "Décocher" }
        return habit.target > 1 ? "Ajouter une fois" : "Cocher"
    }

    private var subtitle: String? {
        var parts: [String] = []
        if habit.target > 1 {
            parts.append("Objectif : \(habit.progressLabel)")
        }
        if !habit.weekdays.isEmpty {
            parts.append(HabitSchedule.displayWeekdays
                .filter { habit.weekdays.contains($0.weekday) }
                .map(\.initial)
                .joined(separator: " "))
        }
        if habit.remindersEnabled && !habit.reminderTimes.isEmpty {
            parts.append("⏰ " + habit.sortedReminderTimes.map(\.label).joined(separator: ", "))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
