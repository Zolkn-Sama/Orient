import SwiftUI

/// Fenêtre Réglages (⌘,).
struct SettingsView: View {
    var body: some View {
        #if os(macOS)
        TabView {
            GeneralSettings()
                .tabItem { Label("Général", systemImage: "gearshape") }
            StreakSettings()
                .tabItem { Label("Séries & gels", systemImage: "flame") }
            SyncSettingsView()
                .tabItem { Label("Synchronisation", systemImage: "arrow.triangle.2.circlepath") }
        }
        .frame(width: 460)
        .padding(.vertical, 8)
        #else
        List {
            NavigationLink("Général") { GeneralSettings().navigationTitle("Général") }
            NavigationLink("Séries & gels") { StreakSettings().navigationTitle("Séries & gels") }
            NavigationLink("Synchronisation") { SyncSettingsView().navigationTitle("Synchronisation") }
        }
        #endif
    }
}

private struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppSettings.Key.firstWeekday, store: AppSettings.defaults) private var firstWeekday = 2
    @AppStorage(AppSettings.Key.showUnscheduled, store: AppSettings.defaults) private var showUnscheduled = true
    @AppStorage(AppSettings.Key.celebrate, store: AppSettings.defaults) private var celebrate = true
    @AppStorage(AppSettings.Key.accentHex, store: AppSettings.defaults) private var accentHex = "#34C759"
    @AppStorage(AppSettings.Key.maxEnabled, store: AppSettings.defaults) private var maxEnabled = true
    @AppStorage(AppSettings.Key.groupByFolder, store: AppSettings.defaults) private var groupByFolder = true

    var body: some View {
        Form {
            Toggle("Afficher les commentaires de Max sur les pages", isOn: $maxEnabled)
            Toggle("Grouper les habitudes du jour par dossier", isOn: $groupByFolder)
            Picker("Premier jour de la semaine", selection: $firstWeekday) {
                Text("Lundi").tag(2)
                Text("Dimanche").tag(1)
            }
            Toggle("Afficher les habitudes non prévues aujourd'hui", isOn: $showUnscheduled)
            Toggle("Célébrer les journées parfaites (son + bannière)", isOn: $celebrate)

            LabeledContent("Couleur principale") {
                HStack(spacing: 6) {
                    ForEach(HabitPalette.colors, id: \.self) { hex in
                        Button {
                            accentHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 18, height: 18)
                                .overlay {
                                    if hex == accentHex { Circle().stroke(.primary, lineWidth: 2).padding(-3) }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Text("Utilisée pour l'anneau de progression et le widget Historique.")
                .font(.caption)
                .foregroundStyle(.secondary)

            LabeledContent("Version") {
                Text(appVersion).monospacedDigit().textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
        .onChange(of: firstWeekday) { model.settingsDidChange() }
        .onChange(of: accentHex) { model.settingsDidChange() }
    }
}

private var appVersion: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return "\(version) (build \(build))"
}

private struct StreakSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage(AppSettings.Key.freezesEnabled, store: AppSettings.defaults) private var freezesEnabled = true
    @AppStorage(AppSettings.Key.freezeEarnEvery, store: AppSettings.defaults) private var freezeEarnEvery = 7
    @AppStorage(AppSettings.Key.freezeMaxStock, store: AppSettings.defaults) private var freezeMaxStock = 2

    var body: some View {
        Form {
            Section {
                Toggle("Gels automatiques ❄️", isOn: $freezesEnabled)
                Stepper("Gagner un gel tous les \(freezeEarnEvery) jours réussis", value: $freezeEarnEvery, in: 1...30)
                    .disabled(!freezesEnabled)
                Stepper("Réserve maximale : \(freezeMaxStock) gel(s)", value: $freezeMaxStock, in: 1...10)
                    .disabled(!freezesEnabled)
            } footer: {
                Text("Quand tu ne peux pas faire une activité un jour prévu, un gel est utilisé automatiquement et ta série 🔥 continue. Chaque habitude commence avec un gel et en gagne d'autres au fil des jours réussis d'affilée. Les jours non prévus ne cassent jamais une série.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onChange(of: freezesEnabled) { model.settingsDidChange() }
        .onChange(of: freezeEarnEvery) { model.settingsDidChange() }
        .onChange(of: freezeMaxStock) { model.settingsDidChange() }
    }
}
