import XCTest

final class HabitScheduleTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }()

    /// Lundi 7 décembre 2026.
    private func date(_ day: Int, _ hour: Int = 12, _ minute: Int = 0, month: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    // MARK: isScheduled

    func testEmptyWeekdaysMeansEveryDay() {
        for day in 7...13 {
            XCTAssertTrue(HabitSchedule.isScheduled(weekdays: [], on: date(day), calendar: calendar))
        }
    }

    func testMondayOnly() {
        XCTAssertTrue(HabitSchedule.isScheduled(weekdays: [2], on: date(7), calendar: calendar))
        for day in 8...13 {
            XCTAssertFalse(HabitSchedule.isScheduled(weekdays: [2], on: date(day), calendar: calendar))
        }
    }

    // MARK: isDone / toggle

    func testIsDoneIgnoresTimeOfDay() {
        let completions = [calendar.startOfDay(for: date(7))]
        XCTAssertTrue(HabitSchedule.isDone(completions: completions, on: date(7, 23, 59), calendar: calendar))
        XCTAssertFalse(HabitSchedule.isDone(completions: completions, on: date(8, 0, 1), calendar: calendar))
    }

    func testToggleAddsThenRemoves() {
        let habit = Habit(name: "Test")
        let now = Date.now
        habit.toggle(on: now)
        XCTAssertTrue(habit.isDone(on: now))
        habit.toggle(on: now)
        XCTAssertFalse(habit.isDone(on: now))
        XCTAssertTrue(habit.completions.isEmpty)
    }

    // MARK: streak

    func testStreakCountsConsecutiveDays() {
        let completions = [date(5), date(6), date(7)]
        XCTAssertEqual(HabitSchedule.streak(weekdays: [], completions: completions, asOf: date(7, 18), calendar: calendar), 3)
    }

    func testTodayNotDoneKeepsYesterdayStreak() {
        let completions = [date(5), date(6)]
        XCTAssertEqual(HabitSchedule.streak(weekdays: [], completions: completions, asOf: date(7, 18), calendar: calendar), 2)
    }

    func testMissedScheduledDayBreaksStreak() {
        let completions = [date(4), date(6), date(7)]
        XCTAssertEqual(HabitSchedule.streak(weekdays: [], completions: completions, asOf: date(7), calendar: calendar), 2)
    }

    func testUnscheduledDaysDoNotBreakStreak() {
        // Lundis 23 et 30 novembre, 7 décembre.
        let completions = [date(23, month: 11), date(30, month: 11), date(7)]
        XCTAssertEqual(HabitSchedule.streak(weekdays: [2], completions: completions, asOf: date(9), calendar: calendar), 3)
    }

    func testNoCompletionsMeansZero() {
        XCTAssertEqual(HabitSchedule.streak(weekdays: [], completions: [], asOf: date(7), calendar: calendar), 0)
    }

    // MARK: ReminderPlanner

    private func plan(
        weekdays: [Int] = [],
        times: [ReminderTime] = [ReminderTime(hour: 8, minute: 0), ReminderTime(hour: 20, minute: 0)],
        enabled: Bool = true,
        completions: [Date] = []
    ) -> ReminderPlan {
        ReminderPlan(habitID: UUID(), name: "Test", weekdays: weekdays, reminderTimes: times,
                     remindersEnabled: enabled, completions: completions)
    }

    func testSlotsCoverSevenDaysAndSkipPast() {
        let slots = ReminderPlanner.slots(for: [plan()], now: date(7, 9), calendar: calendar)
        // Aujourd'hui : 20h seulement (8h passé), puis 6 jours × 2.
        XCTAssertEqual(slots.count, 13)
        XCTAssertEqual(slots.first?.date, date(7, 20))
        XCTAssertTrue(slots.allSatisfy { $0.date > date(7, 9) })
    }

    func testDoneHabitSkipsTodayRemainingSlots() {
        // Critère : rappels 8h et 20h, cochée à 9h → pas de 20h aujourd'hui.
        let slots = ReminderPlanner.slots(for: [plan(completions: [date(7, 9)])], now: date(7, 9), calendar: calendar)
        XCTAssertFalse(slots.contains { calendar.isDate($0.date, inSameDayAs: date(7)) })
        XCTAssertEqual(slots.count, 12)
    }

    func testOnlyScheduledDays() {
        let slots = ReminderPlanner.slots(for: [plan(weekdays: [2])], now: date(8, 9), calendar: calendar)
        XCTAssertEqual(slots.count, 2)
        XCTAssertTrue(slots.allSatisfy { calendar.component(.weekday, from: $0.date) == 2 })
    }

    func testDisabledRemindersProduceNothing() {
        XCTAssertTrue(ReminderPlanner.slots(for: [plan(enabled: false)], now: date(7), calendar: calendar).isEmpty)
    }

    func testLimitKeepsNearestSlots() {
        let times = (0..<6).map { ReminderTime(hour: 10 + $0, minute: 0) }
        let plans = (0..<3).map { _ in plan(times: times) }
        let slots = ReminderPlanner.slots(for: plans, now: date(7, 0, 30), calendar: calendar)
        XCTAssertEqual(slots.count, 64)
        XCTAssertEqual(slots, slots.sorted { $0.date < $1.date })
        XCTAssertEqual(slots.first?.date, date(7, 10))
    }

    func testIdentifierFormat() {
        let id = UUID()
        let identifier = ReminderIdentifier.make(habitID: id, day: date(7), time: ReminderTime(hour: 8, minute: 5), calendar: calendar)
        XCTAssertEqual(identifier, "\(id.uuidString)|2026-12-07|08:05")
        XCTAssertTrue(identifier.hasPrefix(ReminderIdentifier.dayPrefix(habitID: id, day: date(7, 22), calendar: calendar)))
        XCTAssertFalse(ReminderIdentifier.isSnooze(identifier))
        XCTAssertTrue(ReminderIdentifier.isSnooze(ReminderIdentifier.snooze(habitID: id, now: date(7), calendar: calendar)))
    }
}
