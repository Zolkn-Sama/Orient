import AppKit
import SwiftData
import SwiftUI

/// Fenêtre principale : barre latérale (Aujourd'hui / Semaine / Tableau de bord).
struct ContentView: View {
    @Environment(AppModel.self) private var model
    @State private var router = SheetRouter()
    @State private var showCelebration = false
    @AppStorage(AppSettings.Key.celebrate, store: AppSettings.defaults) private var celebrate = true

    var body: some View {
        @Bindable var model = model
        NavigationSplitView {
            List(selection: $model.section) {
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
                SidebarLevelBadge()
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
            .navigationSubtitle(activeFolderName.map { "Dossier : \($0)" } ?? "")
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
            NSSound(named: "Glass")?.play()
            withAnimation(.spring) { showCelebration = true }
            Task {
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { showCelebration = false }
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
                if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                    openURL(url)
                }
            }
        }
        .padding(10)
        .background(.orange.opacity(0.18))
    }
}
