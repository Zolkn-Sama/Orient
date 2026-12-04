import XCTest

final class SyncMergeTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func t(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }

    private func habit(_ id: UUID = UUID(), name: String = "Lire", updated: Double = 0,
                       days: [String: SyncDay] = [:]) -> HabitDTO {
        HabitDTO(id: id, name: name, symbol: "book", colorHex: "#007AFF", weekdays: [], reminderTimes: [],
                 remindersEnabled: true, createdAt: t0, dailyTarget: 1, unit: "", note: "", sortOrder: 0,
                 folderID: nil, updatedAt: t(updated), days: days)
    }

    func testMergeIsSymmetric() {
        let id = UUID()
        let a = SyncSnapshot(habits: [habit(id, name: "Mac", updated: 5, days: ["2026-12-01": SyncDay(count: 1, stamp: t(1))])],
                             moods: [MoodDTO(day: "2026-12-01", rating: 2, updatedAt: t(3))])
        let b = SyncSnapshot(habits: [habit(id, name: "iPhone", updated: 2, days: ["2026-12-01": SyncDay(count: 0, stamp: t(4)),
                                                                                    "2026-12-02": SyncDay(count: 1, stamp: t(6))])],
                             moods: [MoodDTO(day: "2026-12-01", rating: 5, updatedAt: t(7))])
        XCTAssertEqual(SyncMerge.merge(a, b), SyncMerge.merge(b, a))
    }

    func testNewestSettingsWinAndDaysMergeIndependently() {
        let id = UUID()
        let mac = habit(id, name: "Lecture", updated: 10, days: ["2026-12-01": SyncDay(count: 1, stamp: t(1))])
        let phone = habit(id, name: "Lire", updated: 2, days: ["2026-12-01": SyncDay(count: 0, stamp: t(5)),
                                                              "2026-12-02": SyncDay(count: 1, stamp: t(6))])
        let merged = SyncMerge.merge(SyncSnapshot(habits: [mac]), SyncSnapshot(habits: [phone])).habits[0]
        XCTAssertEqual(merged.name, "Lecture", "réglages : la modification la plus récente (Mac) gagne")
        XCTAssertEqual(merged.days["2026-12-01"]?.count, 0, "décoché plus tard sur l'iPhone")
        XCTAssertEqual(merged.days["2026-12-02"]?.count, 1, "journée connue d'un seul appareil : conservée")
    }

    func testLegacyDaysWithoutStampKeepTheHighestCount() {
        let id = UUID()
        let a = habit(id, days: ["2026-11-01": SyncDay(count: 2, stamp: .distantPast)])
        let b = habit(id, days: ["2026-11-01": SyncDay(count: 1, stamp: .distantPast)])
        XCTAssertEqual(SyncMerge.merge(SyncSnapshot(habits: [a]), SyncSnapshot(habits: [b])).habits[0].days["2026-11-01"]?.count, 2)
    }

    func testDeletionPropagatesUnlessEditedAfterwards() {
        let deletedID = UUID(), revivedID = UUID()
        let other = SyncSnapshot(habits: [habit(deletedID, updated: 1), habit(revivedID, updated: 30)])
        let local = SyncSnapshot(tombstones: [TombstoneDTO(id: deletedID, kind: "habit", deletedAt: t(10)),
                                              TombstoneDTO(id: revivedID, kind: "habit", deletedAt: t(10))])
        let merged = SyncMerge.merge(local, other)
        XCTAssertEqual(merged.habits.map(\.id), [revivedID], "supprimée puis non modifiée : reste supprimée")
        XCTAssertEqual(merged.tombstones.count, 2)
    }

    func testNewHabitFromOtherDeviceIsAdded() {
        let merged = SyncMerge.merge(SyncSnapshot(habits: [habit(name: "Mac")]), SyncSnapshot(habits: [habit(name: "iPhone")]))
        XCTAssertEqual(Set(merged.habits.map(\.name)), ["Mac", "iPhone"])
    }

    func testFoldersAndMoodsNewestWins() {
        let id = UUID()
        let f1 = FolderDTO(id: id, name: "Sport", symbol: "figure.run", colorHex: "#FF9500", sortOrder: 0, createdAt: t0, updatedAt: t(1))
        var f2 = f1; f2.name = "Sport & santé"; f2.updatedAt = t(2)
        let merged = SyncMerge.merge(
            SyncSnapshot(folders: [f1], moods: [MoodDTO(day: "2026-12-04", rating: 2, updatedAt: t(9))]),
            SyncSnapshot(folders: [f2], moods: [MoodDTO(day: "2026-12-04", rating: 4, updatedAt: t(3))])
        )
        XCTAssertEqual(merged.folders.first?.name, "Sport & santé")
        XCTAssertEqual(merged.moods.first?.rating, 2)
    }

    func testRoundTripThroughHabitModel() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let model = Habit(name: "Eau", dailyTarget: 3)
        let day = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 9)) ?? .now
        model.setCount(2, on: day)
        let dto = HabitDTO(model, calendar: calendar)
        XCTAssertEqual(dto.days["2026-12-03"]?.count, 2)
        XCTAssertEqual(dto.completions(calendar: calendar).count, 2)
        XCTAssertEqual(dto.dayStamps.keys.sorted(), ["2026-12-03"])

        model.reset(on: day)
        let cleared = HabitDTO(model, calendar: calendar)
        XCTAssertEqual(cleared.days["2026-12-03"]?.count, 0, "une journée décochée reste transmise (count 0)")
    }

    func testSnapshotCodableRoundTrip() throws {
        let snapshot = SyncSnapshot(habits: [habit(days: ["2026-12-01": SyncDay(count: 1, stamp: t(2))])],
                                    moods: [MoodDTO(day: "2026-12-01", rating: 3, updatedAt: t(1))],
                                    tombstones: [TombstoneDTO(id: UUID(), kind: "folder", deletedAt: t(4))])
        let data = try JSONEncoder().encode(snapshot)
        XCTAssertEqual(try JSONDecoder().decode(SyncSnapshot.self, from: data), snapshot)
    }
}
