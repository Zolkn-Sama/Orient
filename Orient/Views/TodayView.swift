import SwiftData
import SwiftUI

/// Habitudes du jour : check d'humeur avec Max, résumé, puis liste triée et éventuellement groupée par dossier.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(SheetRouter.self) private var router
    @Query(sort: [SortDescriptor(\Habit.sortOrder), SortDescriptor(\Habit.createdAt)]) private var allHabits: [Habit]
    @Query(sort: [SortDescriptor(\HabitFolder.sortOrder), SortDescriptor(\HabitFolder.createdAt)]) private var folders: [HabitFolder]

    @AppStorage(AppSettings.Key.showUnscheduled, store: AppSettings.defaults) private var showUnscheduled = true
    @AppStorage(AppSettings.Key.sortMode, store: AppSettings.defaults) private var sortModeRaw = HabitSortMode.time.rawValue
    @AppStorage(AppSettings.Key.groupByFolder, store: AppSettings.defaults) private var groupByFolder = true
    // Lus ici pour que la vue se mette à jour quand les réglages des gels changent.
    @AppStorage(AppSettings.Key.freezesEnabled, store: AppSettings.defaults) private var freezesEnabled = true
    @AppStorage(AppSettings.Key.freezeEarnEvery, store: AppSettings.defaults) private var freezeEarnEvery = 7
    @AppStorage(AppSettings.Key.freezeMaxStock, store: AppSettings.defaults) private var freezeMaxStock = 2

    private var sortMode: HabitSortMode { HabitSortMode(rawValue: sortModeRaw) ?? .time }
    private var habits: [Habit] { allHabits.filter(model.matchesFilter) }

    var body: some View {
        // Recalculé chaque minute : ordre par heure, statuts « en retard », prochain rappel de Max.
        TimelineView(.everyMinute) { context in
            content(now: context.date)
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let scheduled = habits.filter { $0.isScheduled(on: now) }
        let otherHabits = habits.filter { !$0.isScheduled(on: now) }

        VStack(spacing: 0) {
            if model.notificationsDenied {
                NotificationsDeniedBanner()
            }
            if allHabits.isEmpty {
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

                    if habits.isEmpty {
                        Text("Ce dossier est vide. Range des habitudes ici avec clic droit → Déplacer vers.")
                            .foregroundStyle(.secondary)
                    } else if groupByFolder && model.folderFilter == nil && !folders.isEmpty {
                        ForEach(groups(scheduled), id: \.id) { group in
                            Section {
                                rows(sortMode.sorted(group.habits, now: now), interactive: true, now: now)
                            } header: {
                                groupHeader(group, now: now)
                            }
                        }
                    } else {
                        Section {
                            if scheduled.isEmpty {
                                Text("Rien de prévu aujourd'hui 🎉").foregroundStyle(.secondary)
                            }
                            rows(sortMode.sorted(scheduled, now: now), interactive: true, now: now)
                        } header: {
                            Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide)).capitalized)
                        }
                    }

                    if showUnscheduled && !otherHabits.isEmpty {
                        Section("Pas prévues aujourd'hui") {
                            rows(otherHabits, interactive: false, now: now)
                        }
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem {
                sortMenu
            }
        }
    }

    // MARK: - Groupes par dossier

    private struct FolderGroup {
        let id: String
        let name: String
        let symbol: String
        let colorHex: String
        let habits: [Habit]
    }

    private func groups(_ scheduled: [Habit]) -> [FolderGroup] {
        var result = folders.compactMap { folder -> FolderGroup? in
            let items = scheduled.filter { $0.folderID == folder.id }
            return items.isEmpty ? nil : FolderGroup(id: folder.id.uuidString, name: folder.name, symbol: folder.symbol,
                                                     colorHex: folder.colorHex, habits: items)
        }
        let known = Set(folders.map(\.id))
        let loose = scheduled.filter { $0.folderID.map { !known.contains($0) } ?? true }
        if !loose.isEmpty {
            result.append(FolderGroup(id: "none", name: "Sans dossier", symbol: "tray", colorHex: "#8E8E93", habits: loose))
        }
        return result
    }

    private func groupHeader(_ group: FolderGroup, now: Date) -> some View {
        let done = group.habits.filter { $0.isDone(on: now) }.count
        return HStack(spacing: 6) {
            Image(systemName: group.symbol).foregroundStyle(Color(hex: group.colorHex))
            Text(group.name)
            Spacer()
            Text("\(done)/\(group.habits.count)")
                .monospacedDigit()
                .foregroundStyle(done == group.habits.count ? .green : .secondary)
        }
    }

    // MARK: - Lignes

    private func rows(_ list: [Habit], interactive: Bool, now: Date) -> some View {
        ForEach(list) { habit in
            row(for: habit, interactive: interactive, now: now)
        }
        .onMove(perform: sortMode == .manual && interactive ? { model.move(list, from: $0, to: $1) } : nil)
    }

    private var sortMenu: some View {
        Menu {
            Picker("Trier par", selection: $sortModeRaw) {
                ForEach(HabitSortMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode.rawValue)
                }
            }
            .pickerStyle(.inline)
            Divider()
            Toggle("Grouper par dossier", isOn: $groupByFolder)
            Toggle("Afficher les habitudes non prévues", isOn: $showUnscheduled)
        } label: {
            Label("Trier : \(sortMode.title)", systemImage: "arrow.up.arrow.down")
        }
        .help("Trier et grouper les habitudes (ordre manuel : glisser-déposer)")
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
            MoveToFolderMenu(habit: habit)
            Divider()
            Button("Supprimer", role: .destructive) { model.delete(habit) }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Ajoute ta première habitude", systemImage: "sparkles")
        } description: {
            Text("Suis tes activités au quotidien, gagne de l'XP, construis des séries 🔥 protégées par des gels ❄️ et reçois les rappels de Max à l'heure choisie.")
        } actions: {
            Button("Nouvelle habitude") { router.editorTarget = .new }
                .buttonStyle(.borderedProminent)
        }
    }
}
