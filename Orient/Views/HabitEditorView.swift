import SwiftData
import SwiftUI

struct HabitEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let habit: Habit?

    @State private var name: String
    @State private var symbol: String
    @State private var colorHex: String
    @State private var weekdays: Set<Int>
    @State private var reminderTimes: [ReminderTime]
    @State private var remindersEnabled: Bool
    @State private var dailyTarget: Int
    @State private var unit: String
    @State private var note: String
    @State private var folderID: UUID?
    @State private var creatingFolder = false
    @AppStorage(AppSettings.Key.firstWeekday, store: AppSettings.defaults) private var firstWeekday = 2

    private static let allWeekdays: Set<Int> = Set(1...7)

    init(habit: Habit?) {
        self.habit = habit
        _name = State(initialValue: habit?.name ?? "")
        _symbol = State(initialValue: habit?.symbol ?? "checkmark.circle")
        _colorHex = State(initialValue: habit?.colorHex ?? HabitPalette.colors[0])
        let days = habit?.weekdays ?? []
        _weekdays = State(initialValue: days.isEmpty ? Self.allWeekdays : Set(days))
        _reminderTimes = State(initialValue: habit?.sortedReminderTimes ?? [])
        _remindersEnabled = State(initialValue: habit?.remindersEnabled ?? true)
        _dailyTarget = State(initialValue: habit?.target ?? 1)
        _unit = State(initialValue: habit?.unit ?? "")
        _note = State(initialValue: habit?.note ?? "")
        _folderID = State(initialValue: habit?.folderID ?? AppModel.shared.folderFilter)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Nom", text: $name, prompt: Text("Ex. : Méditer 10 minutes"))
                }

                Section("Dossier") {
                    HStack {
                        Picker("Dossier", selection: $folderID) {
                            Text("Sans dossier").tag(UUID?.none)
                            ForEach(model.folders()) { folder in
                                Label(folder.name, systemImage: folder.symbol).tag(UUID?.some(folder.id))
                            }
                        }
                        Button("Nouveau…") { creatingFolder = true }
                    }
                }

                Section("Apparence") {
                    symbolPicker
                    colorPicker
                }

                Section("Objectif quotidien") {
                    Stepper(value: $dailyTarget, in: 1...100) {
                        Text(dailyTarget == 1 ? "Une fois par jour" : "\(dailyTarget) fois par jour")
                    }
                    if dailyTarget > 1 {
                        TextField("Unité", text: $unit, prompt: Text("Ex. : verres, pages, minutes"))
                    }
                }

                Section("Jours") {
                    weekdayPicker
                }

                Section("Rappels") {
                    Toggle("Rappels activés", isOn: $remindersEnabled)
                    remindersList
                }

                Section("Note") {
                    TextField("Note", text: $note, prompt: Text("Pourquoi cette habitude ? Comment la faire ?"), axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .formStyle(.grouped)

            Divider()
            footer
        }
        #if os(macOS)
        .frame(width: 460, height: 720)
        #endif
        .sheet(isPresented: $creatingFolder) {
            FolderEditorView(folder: nil) { folderID = $0.id }
        }
    }

    // MARK: - Sections

    private var symbolPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 6), count: 10), spacing: 6) {
                ForEach(HabitPalette.symbols, id: \.self) { candidate in
                    Button {
                        symbol = candidate
                    } label: {
                        Image(systemName: candidate)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(symbol == candidate ? Color(hex: colorHex).opacity(0.25) : .clear)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            TextField("Symbole SF", text: $symbol)
                .font(.caption.monospaced())
        }
    }

    private var colorPicker: some View {
        HStack(spacing: 8) {
            ForEach(HabitPalette.colors, id: \.self) { hex in
                Button {
                    colorHex = hex
                } label: {
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(width: 22, height: 22)
                        .overlay {
                            if hex == colorHex {
                                Circle().stroke(.primary, lineWidth: 2).padding(-3)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
            ColorPicker("Autre couleur", selection: customColor, supportsOpacity: false)
                .labelsHidden()
                .help("Couleur personnalisée")
        }
        .padding(.vertical, 4)
    }

    private var weekdayPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(HabitSchedule.orderedWeekdays(startingAt: firstWeekday), id: \.weekday) { day in
                    let selected = weekdays.contains(day.weekday)
                    Button {
                        toggleWeekday(day.weekday)
                    } label: {
                        Text(day.initial)
                            .font(.callout.weight(.semibold))
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(selected ? Color(hex: colorHex) : Color.secondary.opacity(0.15)))
                            .foregroundStyle(selected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(weekdays == Self.allWeekdays ? "Tous les jours" : "\(weekdays.count) jour(s) par semaine")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var remindersList: some View {
        Group {
            ForEach($reminderTimes) { $time in
                HStack {
                    DatePicker("Heure", selection: dateBinding(for: $time), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                    Spacer()
                    Button(role: .destructive) {
                        reminderTimes.removeAll { $0.id == time.id }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .help("Supprimer ce rappel")
                }
            }
            Button {
                addReminder()
            } label: {
                Label("Ajouter un horaire", systemImage: "plus.circle")
            }
        }
        .disabled(!remindersEnabled)
    }

    private var footer: some View {
        HStack {
            if let habit {
                Button("Supprimer", role: .destructive) {
                    model.delete(habit)
                    dismiss()
                }
            }
            Spacer()
            Button("Annuler", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button(habit == nil ? "Créer" : "Enregistrer") { save() }
                .keyboardShortcut(.defaultAction)
                .disabled(trimmedName.isEmpty)
        }
        .padding()
    }

    // MARK: - Actions

    private func toggleWeekday(_ weekday: Int) {
        if weekdays.contains(weekday) {
            // Au moins un jour doit rester sélectionné.
            if weekdays.count > 1 { weekdays.remove(weekday) }
        } else {
            weekdays.insert(weekday)
        }
    }

    private func addReminder() {
        let calendar = Calendar.current
        let nextHour = (calendar.component(.hour, from: .now) + 1) % 24
        reminderTimes.append(ReminderTime(hour: nextHour, minute: 0))
    }

    private func dateBinding(for time: Binding<ReminderTime>) -> Binding<Date> {
        Binding {
            Calendar.current.date(
                bySettingHour: time.wrappedValue.hour,
                minute: time.wrappedValue.minute,
                second: 0,
                of: .now
            ) ?? .now
        } set: { newValue in
            let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            time.wrappedValue.hour = components.hour ?? 0
            time.wrappedValue.minute = components.minute ?? 0
        }
    }

    private var customColor: Binding<Color> {
        Binding {
            Color(hex: colorHex)
        } set: { newValue in
            colorHex = newValue.hexString ?? colorHex
        }
    }

    private func save() {
        let target = habit ?? Habit(name: trimmedName)
        target.name = trimmedName
        target.symbol = symbol.isEmpty ? "checkmark.circle" : symbol
        target.colorHex = colorHex
        target.weekdays = weekdays == Self.allWeekdays ? [] : weekdays.sorted()
        // Dédoublonne les horaires identiques.
        var seen = Set<String>()
        target.reminderTimes = reminderTimes
            .sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
            .filter { seen.insert($0.label).inserted }
        target.remindersEnabled = remindersEnabled
        target.dailyTarget = dailyTarget
        target.unit = dailyTarget > 1 ? unit.trimmingCharacters(in: .whitespaces) : ""
        target.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        target.folderID = folderID
        target.touch()
        if habit == nil {
            model.insert(target)
        } else {
            model.commit()
        }
        dismiss()
    }
}
