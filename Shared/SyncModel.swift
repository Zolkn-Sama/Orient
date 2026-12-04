import Foundation

// MARK: - Données échangées entre appareils

/// Une journée d'une habitude : nombre de réalisations et date de la dernière modification.
nonisolated struct SyncDay: Codable, Equatable, Sendable {
    var count: Int
    /// `distantPast` pour les données antérieures à la synchronisation.
    var stamp: Date
}

nonisolated struct HabitDTO: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var name: String
    var symbol: String
    var colorHex: String
    var weekdays: [Int]
    var reminderTimes: [ReminderTime]
    var remindersEnabled: Bool
    var createdAt: Date
    var dailyTarget: Int
    var unit: String
    var note: String
    var sortOrder: Int
    var folderID: UUID?
    var updatedAt: Date
    /// Clé « yyyy-MM-dd ».
    var days: [String: SyncDay]

    /// Date de la modification la plus récente (réglages ou journée).
    var lastChange: Date {
        max(updatedAt, days.values.map(\.stamp).max() ?? .distantPast)
    }
}

nonisolated struct FolderDTO: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var name: String
    var symbol: String
    var colorHex: String
    var sortOrder: Int
    var createdAt: Date
    var updatedAt: Date
}

nonisolated struct MoodDTO: Codable, Equatable, Sendable {
    /// Clé « yyyy-MM-dd ».
    var day: String
    var rating: Int
    var updatedAt: Date
}

nonisolated struct TombstoneDTO: Codable, Equatable, Sendable {
    var id: UUID
    var kind: String
    var deletedAt: Date
}

/// Tout ce qu'un appareil sait, envoyé à l'autre à chaque échange.
nonisolated struct SyncSnapshot: Codable, Equatable, Sendable {
    var habits: [HabitDTO] = []
    var folders: [FolderDTO] = []
    var moods: [MoodDTO] = []
    var tombstones: [TombstoneDTO] = []
}

// MARK: - Fusion

/// Fusion déterministe et symétrique : `merge(a, b) == merge(b, a)`, donc les deux appareils
/// aboutissent au même résultat après un échange, quel que soit l'ordre.
nonisolated enum SyncMerge {
    static func merge(_ a: SyncSnapshot, _ b: SyncSnapshot) -> SyncSnapshot {
        let tombstones = mergeTombstones(a.tombstones + b.tombstones)
        let deleted = Dictionary(uniqueKeysWithValues: tombstones.map { ($0.id, $0.deletedAt) })

        let habits = mergeByID(a.habits, b.habits, merge: mergeHabit)
            .filter { habit in deleted[habit.id].map { $0 < habit.lastChange } ?? true }
        let folders = mergeByID(a.folders, b.folders) { newest($0, $1, \.updatedAt) }
            .filter { folder in deleted[folder.id].map { $0 < folder.updatedAt } ?? true }

        var moods: [String: MoodDTO] = [:]
        for mood in a.moods + b.moods {
            moods[mood.day] = moods[mood.day].map { newest($0, mood, \.updatedAt) } ?? mood
        }

        return SyncSnapshot(
            habits: habits.sorted { $0.id.uuidString < $1.id.uuidString },
            folders: folders.sorted { $0.id.uuidString < $1.id.uuidString },
            moods: moods.values.sorted { $0.day < $1.day },
            tombstones: tombstones
        )
    }

    /// Réglages : la version la plus récente ; journées : la plus récente, jour par jour.
    static func mergeHabit(_ a: HabitDTO, _ b: HabitDTO) -> HabitDTO {
        var result = newest(a, b, \.updatedAt)
        var days = a.days
        for (key, day) in b.days {
            guard let other = days[key] else { days[key] = day; continue }
            if day.stamp != other.stamp {
                days[key] = day.stamp > other.stamp ? day : other
            } else {
                days[key] = SyncDay(count: max(day.count, other.count), stamp: day.stamp)
            }
        }
        result.days = days
        result.updatedAt = max(a.updatedAt, b.updatedAt)
        return result
    }

    static func mergeTombstones(_ all: [TombstoneDTO]) -> [TombstoneDTO] {
        var byID: [UUID: TombstoneDTO] = [:]
        for tombstone in all {
            byID[tombstone.id] = byID[tombstone.id].map { newest($0, tombstone, \.deletedAt) } ?? tombstone
        }
        return byID.values.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    private static func mergeByID<T: Identifiable>(_ a: [T], _ b: [T], merge: (T, T) -> T) -> [T] where T.ID == UUID {
        var byID = Dictionary(uniqueKeysWithValues: a.map { ($0.id, $0) })
        for item in b {
            byID[item.id] = byID[item.id].map { merge($0, item) } ?? item
        }
        return Array(byID.values)
    }

    /// La plus récente ; en cas d'égalité, un choix stable (encodage JSON le plus grand) pour rester symétrique.
    private static func newest<T: Encodable>(_ a: T, _ b: T, _ date: KeyPath<T, Date>) -> T {
        if a[keyPath: date] != b[keyPath: date] { return a[keyPath: date] > b[keyPath: date] ? a : b }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let ea = (try? encoder.encode(a)) ?? Data()
        let eb = (try? encoder.encode(b)) ?? Data()
        return ea.lexicographicallyPrecedes(eb) ? b : a
    }
}

// MARK: - Conversion depuis / vers SwiftData

extension HabitDTO {
    init(_ habit: Habit, calendar: Calendar = .current) {
        var days: [String: SyncDay] = [:]
        for completion in habit.completions {
            let key = ReminderIdentifier.dayString(completion, calendar: calendar)
            days[key, default: SyncDay(count: 0, stamp: .distantPast)].count += 1
        }
        // Journées modifiées sans réalisation (décochées) : elles comptent aussi pour la fusion.
        for (key, stamp) in habit.dayStamps {
            days[key, default: SyncDay(count: 0, stamp: stamp)].stamp = stamp
        }
        self.init(
            id: habit.id, name: habit.name, symbol: habit.symbol, colorHex: habit.colorHex,
            weekdays: habit.weekdays, reminderTimes: habit.reminderTimes, remindersEnabled: habit.remindersEnabled,
            createdAt: habit.createdAt, dailyTarget: habit.dailyTarget, unit: habit.unit, note: habit.note,
            sortOrder: habit.sortOrder, folderID: habit.folderID, updatedAt: habit.updatedAt, days: days
        )
    }

    /// Réalisations (une date par réalisation) reconstruites depuis les journées.
    func completions(calendar: Calendar = .current) -> [Date] {
        days.sorted { $0.key < $1.key }.flatMap { key, day -> [Date] in
            guard day.count > 0, let date = SyncDates.date(fromDayKey: key, calendar: calendar) else { return [] }
            return Array(repeating: date, count: day.count)
        }
    }

    /// Dates de modification des journées, au format de `Habit.dayStamps`.
    var dayStamps: [String: Date] {
        days.compactMapValues { $0.stamp == .distantPast ? nil : $0.stamp }
    }
}

nonisolated enum SyncDates {
    /// « yyyy-MM-dd » → début de journée.
    static func date(fromDayKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
