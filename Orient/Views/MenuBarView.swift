import SwiftData
import SwiftUI

/// Accès rapide depuis la barre des menus : habitudes du jour, les plus proches de l'heure actuelle en premier.
struct MenuBarView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openWindow) private var openWindow
    @Query private var habits: [Habit]

    var body: some View {
        let now = Date.now
        let todays = Habit.byProximity(habits.filter { $0.isScheduled(on: now) }, now: now)
        let done = todays.filter { $0.isDone(on: now) }.count
        let progress = Progression.compute(records: habits.map(\.record), asOf: now, rules: AppSettings.freezeRules)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Aujourd'hui").font(.headline)
                Spacer()
                Text("\(done)/\(todays.count)")
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(done == todays.count && !todays.isEmpty ? .green : .secondary)
            }

            if todays.isEmpty {
                Text("Rien de prévu aujourd'hui 🎉")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            ForEach(todays) { habit in
                let status = habit.status(on: now)
                Button {
                    model.toggle(habit, on: now)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: habit.isDone(on: now) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(habit.isDone(on: now) ? Color(hex: habit.colorHex) : .secondary)
                            .font(.title3)
                        Image(systemName: habit.symbol)
                            .foregroundStyle(Color(hex: habit.colorHex))
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(habit.name).lineLimit(1)
                            HStack(spacing: 3) {
                                Image(systemName: status.symbol)
                                Text(status.label)
                                if let time = habit.nearestReminderLabel(to: now), status != .done {
                                    Text("· \(time)")
                                }
                            }
                            .font(.caption2)
                            .foregroundStyle(status.color)
                        }
                        Spacer()
                        if habit.target > 1 {
                            Text("\(habit.count(on: now))/\(habit.target)")
                                .font(.caption)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        let streak = habit.streak
                        if streak > 0 {
                            Text("🔥 \(streak)").font(.caption).monospacedDigit()
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Niveau \(progress.level) · \(progress.title)").font(.caption.weight(.semibold))
                    Spacer()
                    Text("\(progress.xpIntoLevel)/\(progress.xpNeeded) XP")
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: progress.fraction).tint(.purple)
            }

            HStack {
                Button("Ouvrir Orient") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Spacer()
                Button("Quitter") { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 320)
    }
}
