import SwiftData
import SwiftUI

/// Fenêtre principale : barre latérale sur Mac et iPad, onglets sur iPhone.
struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var router = SheetRouter()
    @State private var showCelebration = false
    @AppStorage(AppSettings.Key.celebrate, store: AppSettings.defaults) private var celebrate = true

    var body: some View {
        @Bindable var router = router
        root
            .environment(router)
            .overlay(alignment: .top) {
                if showCelebration {
                    CelebrationBanner(message: model.celebrationMessage)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .sheet(item: $router.editorTarget) { target in
                HabitEditorView(habit: target.habit)
            }
            .sheet(item: $router.folderTarget) { target in
                FolderEditorView(folder: target.folder)
            }
            .sheet(item: $router.detailHabit) { habit in
                HabitDetailView(habit: habit) {
                    router.detailHabit = nil
                    router.editorTarget = .edit(habit)
                }
            }
            .onChange(of: model.celebrationCount) { _, _ in
                guard celebrate else { return }
                Feedback.celebrate()
                withAnimation(.spring) { showCelebration = true }
                Task {
                    try? await Task.sleep(for: .seconds(2.5))
                    withAnimation { showCelebration = false }
                }
            }
    }

    @ViewBuilder
    private var root: some View {
        if sizeClass == .compact {
            PhoneTabs()
        } else {
            splitView
        }
    }

    private var splitView: some View {
        @Bindable var model = model
        return NavigationSplitView {
            List(selection: Binding<AppSection?>(
                get: { model.section },
                set: { if let section = $0 { model.section = section } }
            )) {
                Section {
                    ForEach(AppSection.allCases) { section in
                        Label(section.title, systemImage: section.symbol)
                            .tag(section)
                    }
                }
                FolderSidebarSection()
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    SyncStatusRow()
                        .padding(.horizontal, 4)
                    SidebarLevelBadge()
                }
                .padding(10)
            }
        } detail: {
            Group {
                switch model.section {
                case .today: TodayView()
                case .week: WeekView()
                case .dashboard: DashboardView()
                }
            }
            .navigationTitle(model.section.title)
            #if os(macOS)
            .navigationSubtitle(activeFolderName.map { "Dossier : \($0)" } ?? "")
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        router.editorTarget = .new
                    } label: {
                        Label("Nouvelle habitude", systemImage: "plus")
                    }
                    .keyboardShortcut("n")
                }
            }
        }
    }
}

/// iPhone : un onglet par page, plus un onglet « Plus » (dossiers, niveau, réglages).
private struct PhoneTabs: View {
    @Environment(AppModel.self) private var model
    @Environment(SheetRouter.self) private var router

    var body: some View {
        TabView {
            tab(.today) { TodayView() }
            tab(.week) { WeekView() }
            tab(.dashboard) { DashboardView() }
            NavigationStack {
                List {
                    Section {
                        SidebarLevelBadge()
                            .listRowInsets(EdgeInsets())
                    }
                    FolderSidebarSection()
                    Section {
                        NavigationLink {
                            SyncSettingsView()
                                .navigationTitle("Synchronisation")
                        } label: {
                            SyncStatusRow()
                        }
                        NavigationLink {
                            SettingsView()
                                .navigationTitle("Réglages")
                        } label: {
                            Label("Réglages", systemImage: "gearshape")
                        }
                    }
                }
                .navigationTitle("Plus")
            }
            .tabItem { Label("Plus", systemImage: "ellipsis.circle") }
        }
    }

    private func tab<Content: View>(_ section: AppSection, @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            content()
                .navigationTitle(section.title)
                .toolbar {
                    ToolbarItem(placement: .navigation) {
                        FolderFilterMenu()
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            router.editorTarget = .new
                        } label: {
                            Label("Nouvelle habitude", systemImage: "plus")
                        }
                    }
                }
        }
        .tabItem { Label(section.title, systemImage: section.symbol) }
    }
}

/// Choix du dossier affiché (iPhone : dans la barre de navigation).
struct FolderFilterMenu: View {
    @Environment(AppModel.self) private var model
    @Query(sort: [SortDescriptor(\HabitFolder.sortOrder), SortDescriptor(\HabitFolder.createdAt)]) private var folders: [HabitFolder]

    var body: some View {
        if !folders.isEmpty {
            Menu {
                Button {
                    model.folderFilter = nil
                } label: {
                    if model.folderFilter == nil { Label("Toutes", systemImage: "checkmark") } else { Text("Toutes") }
                }
                Divider()
                ForEach(folders) { folder in
                    Button {
                        model.folderFilter = folder.id
                    } label: {
                        if model.folderFilter == folder.id { Label(folder.name, systemImage: "checkmark") } else { Text(folder.name) }
                    }
                }
            } label: {
                Label(folders.first { $0.id == model.folderFilter }?.name ?? "Dossiers",
                      systemImage: model.folderFilter == nil ? "folder" : "folder.fill")
            }
        }
    }
}

extension ContentView {
    fileprivate var activeFolderName: String? {
        guard let id = model.folderFilter else { return nil }
        return model.folders().first { $0.id == id }?.name
    }
}

/// Rappel du niveau en bas de la barre latérale.
private struct SidebarLevelBadge: View {
    @Query private var habits: [Habit]

    var body: some View {
        let progress = Progression.compute(records: habits.map(\.record), asOf: .now, rules: AppSettings.freezeRules)
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Niveau \(progress.level)").font(.caption.weight(.bold))
                Spacer()
                Text(progress.title).font(.caption2).foregroundStyle(.secondary)
            }
            ProgressView(value: progress.fraction).tint(.purple)
            Text("\(progress.xpIntoLevel)/\(progress.xpNeeded) XP")
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct CelebrationBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: message.contains("🔥") || message.contains("flamme") || message.contains("brasier") ? "flame.fill" : "star.fill")
            .font(.headline)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(radius: 8, y: 4)
    }
}

struct NotificationsDeniedBanner: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack {
            Image(systemName: "bell.slash.fill")
            Text("Les notifications sont désactivées : les rappels ne sonneront pas.")
                .font(.callout)
            Spacer()
            Button("Ouvrir les Réglages") {
                if let url = Feedback.notificationSettingsURL {
                    openURL(url)
                }
            }
        }
        .padding(10)
        .background(.orange.opacity(0.18))
    }
}
