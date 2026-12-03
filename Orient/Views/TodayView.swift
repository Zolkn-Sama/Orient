import SwiftData
import SwiftUI

/// Habitudes du jour, triées par ordre manuel ou par proximité avec l'heure actuelle.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(SheetRouter.self) private var router
    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)]) private var habits: [Habit]

    @AppStorage(AppSettings.Key.showUnscheduled, store: AppSettings.defaults) private var showUnscheduled = true
    @AppStorage(AppSettings.Key.sortByTime, store: AppSettings.defaults) private var sortByTime = true
    // Lus ici pour que la vue se mette à jour quand les réglages des gels changent.
    @AppStorage(AppSettings.Key.freezesEnabled, store: AppSettings.defaults) private var freezesEnabled = true
    @AppStorage(AppSettings.Key.freezeEarnEvery, store: AppSettings.defaults) private var freezeEarnEvery = 7
    @AppStorage(AppSettings.Key.freezeMaxStock, store: AppSettings.defaults) private var freezeMaxStock = 2

    var body: some View {
        // Recalculé chaque minute : ordre par heure et statuts « en retard ».
        TimelineView(.everyMinute) { context in
            content(now: context.date)
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let scheduled = habits.filter { $0.isScheduled(on: now) }
        let todayHabits = sortByTime ? Habit.byProximity(scheduled, now: now) : scheduled
        let otherHabits = habits.filter { !$0.isScheduled(on: now) }

        VStack(spacing: 0) {
            if model.notificationsDenied {
                NotificationsDeniedBanner()
            }
            if habits.isEmpty {
                ScrollView {
                    MaxMoodCard().padding(20)
                    emptyState
                }
            } else {
                List {
                    MaxMoodCard()
                        .listRowSeparator(.hidden)

                    SummaryHeader(habits: habits, todayHabits: scheduled, date: now)
                        .listRowSeparator(.hidden)

                    Section {
                        if todayHabits.isEmpty {
                            Text("Rien de prévu aujourd'hui 🎉")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(todayHabits) { habit in
                            row(for: habit, interactive: true, now: now)
                        }
                        .onMove(perform: sortByTime ? nil : { model.move(todayHabits, from: $0, to: $1) })
                    } header: {
                        HStack {
                            Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                            Spacer()
                            Toggle(isOn: $sortByTime) {
                                Label("Par heure", systemImage: "clock")
                            }
                            .toggleStyle(.button)
                            .controlSize(.small)
                            .help("Trier par l'heure la plus proche (sinon ordre manuel, glisser-déposer)")
                        }
                    }

                    if showUnscheduled && !otherHabits.isEmpty {
                        Section("Pas prévues aujourd'hui") {
                            ForEach(otherHabits) { habit in
                                row(for: habit, interactive: false, now: now)
                            }
                            .onMove { model.move(otherHabits, from: $0, to: $1) }
                        }
                    }
                }
            }
        }
    }

    private func row(for habit: Habit, interactive: Bool, now: Date) -> some View {
        HabitRowView(habit: habit, date: now, interactive: interactive) {
            model.toggle(habit, on: now)
        }
        .contentShape(Rectangle())
        .onTapGesture { router.detailHabit = habit }
        .contextMenu {
            if interactive {
                if habit.target > 1 {
                    Button("Ajouter une fois (+1)") { model.toggle(habit, on: now) }
                        .disabled(habit.isDone(on: now))
                    Button("Retirer une fois (−1)") { model.decrement(habit, on: now) }
                        .disabled(habit.count(on: now) == 0)
                }
                Button("Marquer comme fait") { model.markComplete(habit, on: now) }
                    .disabled(habit.isDone(on: now))
                Button("Remettre à zéro aujourd'hui") { model.reset(habit, on: now) }
                    .disabled(habit.count(on: now) == 0)
                Divider()
            }
            Button("Détails et statistiques") { router.detailHabit = habit }
            Button("Modifier…") { router.editorTarget = .edit(habit) }
            Divider()
            Button("Supprimer", role: .destructive) { model.delete(habit) }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Ajoute ta première habitude", systemImage: "sparkles")
        } description: {
            Text("Suis tes activités au quotidien, gagne de l'XP, construis des séries 🔥 protégées par des gels ❄️ et reçois des rappels à l'heure choisie.")
        } actions: {
            Button("Nouvelle habitude") { router.editorTarget = .new }
                .buttonStyle(.borderedProminent)
        }
    }
}
