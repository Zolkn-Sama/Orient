import Foundation
import SwiftData

/// Passage entre la base SwiftData et les données échangées (`SyncSnapshot`).
enum SyncStore {
    static func snapshot(from context: ModelContext) -> SyncSnapshot {
        let habits = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        let folders = (try? context.fetch(FetchDescriptor<HabitFolder>())) ?? []
        let moods = (try? context.fetch(FetchDescriptor<MoodEntry>())) ?? []
        let tombstones = (try? context.fetch(FetchDescriptor<SyncTombstone>())) ?? []
        return SyncSnapshot(
            habits: habits.map { HabitDTO($0) },
            folders: folders.map {
                FolderDTO(id: $0.id, name: $0.name, symbol: $0.symbol, colorHex: $0.colorHex,
                          sortOrder: $0.sortOrder, createdAt: $0.createdAt, updatedAt: $0.updatedAt)
            },
            moods: moods.map { MoodDTO(day: ReminderIdentifier.dayString($0.day), rating: $0.rating, updatedAt: $0.updatedAt) },
            tombstones: tombstones.map { TombstoneDTO(id: $0.id, kind: $0.kind, deletedAt: $0.deletedAt) }
        )
    }

    /// Applique le résultat d'une fusion. Renvoie `true` si la base a changé.
    @discardableResult
    static func apply(_ merged: SyncSnapshot, to context: ModelContext) -> Bool {
        var changed = false

        // Habitudes
        let habits = (try? context.fetch(FetchDescriptor<Habit>())) ?? []
        var habitsByID = Dictionary(habits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for dto in merged.habits {
            if let habit = habitsByID.removeValue(forKey: dto.id) {
                if HabitDTO(habit) != dto {
                    update(habit, from: dto)
                    changed = true
                }
            } else {
                let habit = Habit(name: dto.name)
                habit.id = dto.id
                update(habit, from: dto)
                context.insert(habit)
                changed = true
            }
        }
        // Les habitudes restantes ne sont plus dans le résultat : elles ont été supprimées ailleurs.
        for habit in habitsByID.values {
            context.delete(habit)
            changed = true
        }

        // Dossiers
        let folders = (try? context.fetch(FetchDescriptor<HabitFolder>())) ?? []
        var foldersByID = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for dto in merged.folders {
            let folder = foldersByID.removeValue(forKey: dto.id) ?? {
                let created = HabitFolder(name: dto.name)
                created.id = dto.id
                context.insert(created)
                changed = true
                return created
            }()
            if folder.name != dto.name || folder.symbol != dto.symbol || folder.colorHex != dto.colorHex
                || folder.sortOrder != dto.sortOrder || folder.updatedAt != dto.updatedAt {
                folder.name = dto.name
                folder.symbol = dto.symbol
                folder.colorHex = dto.colorHex
                folder.sortOrder = dto.sortOrder
                folder.createdAt = dto.createdAt
                folder.updatedAt = dto.updatedAt
                changed = true
            }
        }
        for folder in foldersByID.values {
            context.delete(folder)
            changed = true
        }

        // Humeurs (une par jour)
        let moods = (try? context.fetch(FetchDescriptor<MoodEntry>())) ?? []
        var moodsByDay = Dictionary(moods.map { (ReminderIdentifier.dayString($0.day), $0) }, uniquingKeysWith: { first, _ in first })
        for dto in merged.moods {
            if let mood = moodsByDay.removeValue(forKey: dto.day) {
                if mood.rating != dto.rating || mood.updatedAt != dto.updatedAt {
                    mood.rating = dto.rating
                    mood.updatedAt = dto.updatedAt
                    changed = true
                }
            } else if let day = SyncDates.date(fromDayKey: dto.day) {
                let mood = MoodEntry(day: day, rating: dto.rating)
                mood.updatedAt = dto.updatedAt
                context.insert(mood)
                changed = true
            }
        }

        // Traces de suppression
        let tombstones = (try? context.fetch(FetchDescriptor<SyncTombstone>())) ?? []
        let known = Set(tombstones.map(\.id))
        for dto in merged.tombstones where !known.contains(dto.id) {
            context.insert(SyncTombstone(id: dto.id, kind: dto.kind, deletedAt: dto.deletedAt))
            changed = true
        }

        return changed
    }

    private static func update(_ habit: Habit, from dto: HabitDTO) {
        habit.name = dto.name
        habit.symbol = dto.symbol
        habit.colorHex = dto.colorHex
        habit.weekdays = dto.weekdays
        habit.reminderTimes = dto.reminderTimes
        habit.remindersEnabled = dto.remindersEnabled
        habit.createdAt = dto.createdAt
        habit.dailyTarget = dto.dailyTarget
        habit.unit = dto.unit
        habit.note = dto.note
        habit.sortOrder = dto.sortOrder
        habit.folderID = dto.folderID
        habit.updatedAt = dto.updatedAt
        habit.completions = dto.completions()
        habit.dayStamps = dto.dayStamps
    }
}
