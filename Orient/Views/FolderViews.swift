import SwiftData
import SwiftUI

/// Section « Dossiers » de la barre latérale : un clic filtre les pages, clic droit pour gérer.
struct FolderSidebarSection: View {
    @Environment(AppModel.self) private var model
    @Environment(SheetRouter.self) private var router
    @Query(sort: [SortDescriptor(\HabitFolder.sortOrder), SortDescriptor(\HabitFolder.createdAt)]) private var folders: [HabitFolder]
    @Query private var habits: [Habit]

    var body: some View {
        Section("Dossiers") {
            folderRow(name: "Toutes les habitudes", symbol: "tray.full", color: .secondary,
                      count: habits.count, isActive: model.folderFilter == nil) {
                model.folderFilter = nil
            }
            ForEach(folders) { folder in
                folderRow(name: folder.name, symbol: folder.symbol, color: Color(hex: folder.colorHex),
                          count: habits.filter { $0.folderID == folder.id }.count,
                          isActive: model.folderFilter == folder.id) {
                    model.folderFilter = model.folderFilter == folder.id ? nil : folder.id
                }
                .contextMenu {
                    Button("Modifier le dossier…") { router.folderTarget = .edit(folder) }
                    Divider()
                    Button("Supprimer le dossier", role: .destructive) { model.deleteFolder(folder) }
                }
            }
            let loose = habits.filter { $0.folderID == nil }.count
            if !folders.isEmpty && loose > 0 {
                HStack {
                    Label("Sans dossier", systemImage: "tray").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(loose)").foregroundStyle(.tertiary).monospacedDigit()
                }
                .font(.callout)
            }
            Button {
                router.folderTarget = .new
            } label: {
                Label("Nouveau dossier", systemImage: "folder.badge.plus")
            }
            .buttonStyle(.borderless)
        }
    }

    private func folderRow(name: String, symbol: String, color: Color, count: Int, isActive: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Label {
                    Text(name).lineLimit(1)
                } icon: {
                    Image(systemName: symbol).foregroundStyle(color)
                }
                Spacer()
                Text("\(count)").foregroundStyle(.tertiary).monospacedDigit()
            }
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .background(isActive ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isActive ? "Filtre actif — cliquer pour tout afficher" : "Afficher seulement ce dossier")
    }
}

enum FolderTarget: Identifiable {
    case new
    case edit(HabitFolder)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let folder): folder.id.uuidString
        }
    }

    var folder: HabitFolder? {
        if case .edit(let folder) = self { folder } else { nil }
    }
}

/// Création / modification d'un dossier.
struct FolderEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let folder: HabitFolder?
    /// Appelé avec le dossier créé (pour le sélectionner dans l'éditeur d'habitude).
    var onCreate: ((HabitFolder) -> Void)?

    @State private var name: String
    @State private var symbol: String
    @State private var colorHex: String

    init(folder: HabitFolder?, onCreate: ((HabitFolder) -> Void)? = nil) {
        self.folder = folder
        self.onCreate = onCreate
        _name = State(initialValue: folder?.name ?? "")
        _symbol = State(initialValue: folder?.symbol ?? "folder")
        _colorHex = State(initialValue: folder?.colorHex ?? "#B0875F")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(folder == nil ? "Nouveau dossier" : "Modifier le dossier").font(.headline)
            TextField("Nom", text: $name, prompt: Text("Ex. : Sport, Bien-être, Travail"))
                .textFieldStyle(.roundedBorder)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(32), spacing: 6), count: 6), spacing: 6) {
                ForEach(HabitFolder.suggestedSymbols, id: \.self) { candidate in
                    Button { symbol = candidate } label: {
                        Image(systemName: candidate)
                            .frame(width: 30, height: 30)
                            .background(RoundedRectangle(cornerRadius: 6)
                                .fill(symbol == candidate ? Color(hex: colorHex).opacity(0.25) : .clear))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                ForEach(["#B0875F"] + HabitPalette.colors, id: \.self) { hex in
                    Button { colorHex = hex } label: {
                        Circle().fill(Color(hex: hex)).frame(width: 20, height: 20)
                            .overlay { if hex == colorHex { Circle().stroke(.primary, lineWidth: 2).padding(-3) } }
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(folder == nil ? "Créer" : "Enregistrer") { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        #if os(macOS)
        .frame(width: 360)
        #endif
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let folder {
            folder.name = trimmed
            folder.symbol = symbol
            folder.colorHex = colorHex
            folder.updatedAt = .now
            model.commit()
        } else {
            let created = model.createFolder(name: trimmed, symbol: symbol, colorHex: colorHex)
            onCreate?(created)
        }
        dismiss()
    }
}

/// Menu « Déplacer vers » pour le clic droit sur une habitude.
struct MoveToFolderMenu: View {
    @Environment(AppModel.self) private var model
    let habit: Habit
    @Query(sort: [SortDescriptor(\HabitFolder.sortOrder), SortDescriptor(\HabitFolder.createdAt)]) private var folders: [HabitFolder]

    var body: some View {
        Menu("Déplacer vers") {
            Button {
                model.move(habit, to: nil)
            } label: {
                if habit.folderID == nil { Label("Sans dossier", systemImage: "checkmark") } else { Text("Sans dossier") }
            }
            if !folders.isEmpty { Divider() }
            ForEach(folders) { folder in
                Button {
                    model.move(habit, to: folder)
                } label: {
                    if habit.folderID == folder.id { Label(folder.name, systemImage: "checkmark") } else { Text(folder.name) }
                }
            }
        }
    }
}
