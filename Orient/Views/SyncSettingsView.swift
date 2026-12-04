import SwiftUI

/// Réglages → Synchronisation : appairage par code et état des échanges entre appareils.
struct SyncSettingsView: View {
    @State private var sync = SyncService.shared
    @State private var selectedDevice: SyncService.NearbyDevice?
    @State private var code = ""

    var body: some View {
        Form {
            Section {
                SyncStatusRow(showsDetail: true)
                if let message = sync.lastMessage {
                    Text(message).font(.caption).foregroundStyle(.secondary)
                }
            } header: {
                Text("Synchronisation entre appareils")
            } footer: {
                Text("Orient se synchronise directement entre tes appareils, en Bluetooth ou en Wi-Fi local, quand l'app est ouverte sur les deux et qu'ils sont proches. Rien ne passe par Internet ni par un serveur, et les échanges sont chiffrés.")
                    .font(.caption)
            }

            switch sync.phase {
            case .hostingPairing(let code):
                Section("Appairage") {
                    VStack(spacing: 10) {
                        Text("Saisis ce code sur ton autre appareil")
                            .font(.callout)
                        Text(code.prefix(3) + " " + code.suffix(3))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .textSelection(.enabled)
                        ProgressView().controlSize(.small)
                        Text("Réglages → Synchronisation → « Entrer un code »")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    Button("Annuler", role: .cancel) { sync.cancelPairing() }
                }

            case .joiningPairing:
                Section("Appareils qui affichent un code") {
                    if sync.nearbyPairingDevices.isEmpty {
                        HStack {
                            ProgressView().controlSize(.small)
                            Text("Recherche… Sur l'autre appareil, choisis « Afficher un code ».")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ForEach(sync.nearbyPairingDevices) { device in
                        Button {
                            selectedDevice = device
                            code = ""
                        } label: {
                            Label(device.name, systemImage: deviceSymbol(device.name))
                        }
                    }
                    if let device = selectedDevice {
                        HStack {
                            TextField("Code à 6 chiffres", text: $code)
                                .font(.title3.monospacedDigit())
                                #if os(iOS)
                                .keyboardType(.numberPad)
                                #endif
                            Button("Appairer avec \(device.name)") { sync.join(device, code: code) }
                                .buttonStyle(.borderedProminent)
                                .disabled(code.filter(\.isNumber).count != 6)
                        }
                    }
                    Button("Annuler", role: .cancel) { sync.cancelPairing() }
                }

            default:
                Section {
                    Button {
                        sync.beginHostingPairing()
                    } label: {
                        Label("Afficher un code d'appairage", systemImage: "number.square")
                    }
                    Button {
                        selectedDevice = nil
                        sync.beginJoiningPairing()
                    } label: {
                        Label("Entrer un code", systemImage: "keyboard")
                    }
                } header: {
                    Text(sync.isPaired ? "Ajouter un appareil" : "Appairer un appareil")
                } footer: {
                    Text("Sur le premier appareil, affiche un code ; sur le second, choisis « Entrer un code » puis saisis-le. À faire une seule fois.")
                        .font(.caption)
                }

                if sync.isPaired {
                    Section {
                        if case .connected = sync.phase {
                            Button {
                                sync.syncNow()
                            } label: {
                                Label("Synchroniser maintenant", systemImage: "arrow.triangle.2.circlepath")
                            }
                        }
                        Button(role: .destructive) {
                            sync.unpair()
                        } label: {
                            Label("Oublier les appareils appairés", systemImage: "xmark.circle")
                        }
                    } footer: {
                        if !sync.pairedNames.isEmpty {
                            Text("Appairé avec : \(sync.pairedNames.joined(separator: ", "))")
                                .font(.caption)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func deviceSymbol(_ name: String) -> String {
        let lower = name.lowercased()
        if lower.contains("iphone") { return "iphone" }
        if lower.contains("ipad") { return "ipad" }
        return "laptopcomputer"
    }
}

/// État de la synchronisation en une ligne (barre latérale, onglet Plus, réglages).
struct SyncStatusRow: View {
    var showsDetail = false
    @State private var sync = SyncService.shared

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .symbolEffect(.pulse, isActive: sync.phase == .searching)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(showsDetail ? .callout.weight(.medium) : .caption.weight(.medium))
                if let detail {
                    Text(detail).font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var symbol: String {
        switch sync.phase {
        case .off: "arrow.triangle.2.circlepath"
        case .searching: "antenna.radiowaves.left.and.right"
        case .connected: "checkmark.icloud"
        case .hostingPairing, .joiningPairing: "link"
        }
    }

    private var color: Color {
        switch sync.phase {
        case .connected: .green
        case .searching: .blue
        default: .secondary
        }
    }

    private var title: String {
        switch sync.phase {
        case .off: "Synchronisation désactivée"
        case .searching: "Recherche de tes appareils…"
        case .connected(let names): "Connecté à \(names.joined(separator: ", "))"
        case .hostingPairing: "Appairage en cours"
        case .joiningPairing: "Recherche d'un code…"
        }
    }

    private var detail: String? {
        if case .off = sync.phase { return showsDetail ? "Aucun appareil appairé" : nil }
        guard let last = sync.lastSync else { return nil }
        return "Dernière synchro \(last.formatted(.relative(presentation: .named)))"
    }
}
