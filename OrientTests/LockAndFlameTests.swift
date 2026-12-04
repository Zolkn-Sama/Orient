import XCTest

final class LockAndFlameTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }()

    private func date(_ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    // MARK: Verrou des jours passés

    func testOnlyTodayIsEditable() {
        let now = date(5, hour: 0, minute: 5)
        XCTAssertTrue(DayLock.isEditable(date(5, hour: 23), now: now, calendar: calendar))
        XCTAssertFalse(DayLock.isEditable(date(4, hour: 23, minute: 59), now: now, calendar: calendar), "hier est verrouillé")
        XCTAssertFalse(DayLock.isEditable(date(6), now: now, calendar: calendar), "demain n'est pas encore ouvert")
    }

    func testYesterdaysNotificationCannotValidateToday() {
        let id = UUID()
        let yesterdays = ReminderIdentifier.make(habitID: id, day: date(4), time: ReminderTime(hour: 20, minute: 0), calendar: calendar)
        let todays = ReminderIdentifier.make(habitID: id, day: date(5), time: ReminderTime(hour: 8, minute: 0), calendar: calendar)
        let now = date(5, hour: 9)
        XCTAssertFalse(DayLock.reminderIsActionable(yesterdays, now: now, calendar: calendar))
        XCTAssertTrue(DayLock.reminderIsActionable(todays, now: now, calendar: calendar))
        XCTAssertTrue(DayLock.reminderIsActionable(ReminderIdentifier.snooze(habitID: id, now: now, calendar: calendar), now: now, calendar: calendar))
    }

    // MARK: Flammes

    func testFlameAppearsFromThreeDays() {
        XCTAssertEqual(FlameTier(streak: 0), .none)
        XCTAssertEqual(FlameTier(streak: 2), .none)
        XCTAssertEqual(FlameTier(streak: 3), .flame)
        XCTAssertEqual(FlameTier(streak: 7), .blaze)
        XCTAssertEqual(FlameTier(streak: 14), .blue)
        XCTAssertEqual(FlameTier(streak: 30), .legendary)
        XCTAssertEqual(FlameTier(streak: 365), .legendary)
    }

    func testFlameTiersChain() {
        XCTAssertEqual(FlameTier.none.next, .flame)
        XCTAssertEqual(FlameTier.blue.next?.threshold, 30)
        XCTAssertNil(FlameTier.legendary.next)
        XCTAssertTrue(FlameTier.flame < .blaze)
    }
}
