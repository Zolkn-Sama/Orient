import XCTest

final class FreezeTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }()

    private func date(_ day: Int, month: Int = 12, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func days(_ range: ClosedRange<Int>, month: Int = 12) -> [Date] {
        range.map { date($0, month: month) }
    }

    private let rules = FreezeRules(enabled: true, earnEvery: 7, maxStock: 2, startingStock: 1)

    private func info(_ completions: [Date], asOf now: Date, weekdays: [Int] = [], target: Int = 1,
                      rules: FreezeRules? = nil) -> StreakInfo {
        HabitSchedule.streakInfo(weekdays: weekdays, completions: completions, target: target,
                                 asOf: now, rules: rules ?? self.rules, calendar: calendar)
    }

    func testMissedDayConsumesFreezeAndKeepsStreak() {
        // 1–3 faits, 4 manqué, 5–6 faits.
        let result = info(days(1...3) + days(5...6), asOf: date(6))
        XCTAssertEqual(result.current, 5)
        XCTAssertEqual(result.freezesAvailable, 0)
        XCTAssertEqual(result.frozenDays, [calendar.startOfDay(for: date(4))])
    }

    func testWithoutFreezesMissedDayBreaksStreak() {
        let result = info(days(1...3) + days(5...6), asOf: date(6), rules: .disabled)
        XCTAssertEqual(result.current, 2)
        XCTAssertEqual(result.best, 3)
        XCTAssertTrue(result.frozenDays.isEmpty)
    }

    func testSecondMissWithoutStockBreaksStreak() {
        // Gel initial utilisé le 4, plus rien pour le 6.
        let result = info(days(1...3) + [date(5)] + days(7...8), asOf: date(8))
        XCTAssertEqual(result.current, 2)
        XCTAssertEqual(result.best, 4)
    }

    func testFreezeEarnedEverySevenDaysUpToMax() {
        // 21 jours d'affilée : 1 initial + 3 gagnés, plafonné à 2.
        let result = info(days(1...21), asOf: date(21))
        XCTAssertEqual(result.current, 21)
        XCTAssertEqual(result.freezesAvailable, 2)
    }

    func testTodayNotDoneDoesNotConsumeFreeze() {
        let result = info(days(1...3), asOf: date(4, hour: 18))
        XCTAssertEqual(result.current, 3)
        XCTAssertEqual(result.freezesAvailable, 1)
    }

    func testUnscheduledDaysDoNotConsumeFreezes() {
        // Lundis uniquement : 7, 14, 21 décembre.
        let result = info([date(7), date(14), date(21)], asOf: date(25), weekdays: [2])
        XCTAssertEqual(result.current, 3)
        XCTAssertEqual(result.freezesAvailable, 1)
    }

    func testDailyTargetRequiresAllRepetitions() {
        let partial = [date(1), date(1), date(2), date(2), date(2)]
        let result = info(partial, asOf: date(2), target: 3, rules: .disabled)
        XCTAssertEqual(result.current, 1)
        XCTAssertFalse(HabitSchedule.isDone(completions: partial, on: date(1), target: 3, calendar: calendar))
        XCTAssertTrue(HabitSchedule.isDone(completions: partial, on: date(2), target: 3, calendar: calendar))
    }

    func testMultiTargetToggleIncrementsThenResets() {
        let habit = Habit(name: "Eau", dailyTarget: 2)
        let now = Date.now
        habit.toggle(on: now)
        XCTAssertEqual(habit.count(on: now), 1)
        XCTAssertFalse(habit.isDone(on: now))
        habit.toggle(on: now)
        XCTAssertTrue(habit.isDone(on: now))
        habit.toggle(on: now)
        XCTAssertEqual(habit.count(on: now), 0)
    }

    func testPerfectDayStreak() {
        let start = date(1, hour: 8)
        let a = HabitRecord(createdAt: start, weekdays: [], completions: days(1...5), target: 1)
        let b = HabitRecord(createdAt: start, weekdays: [], completions: days(3...5), target: 1)
        XCTAssertEqual(DailySummary.perfectDayStreak(records: [a, b], asOf: date(6), calendar: calendar), 3)
    }

    func testOrderedWeekdays() {
        XCTAssertEqual(HabitSchedule.orderedWeekdays(startingAt: 1).map(\.weekday), [1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(HabitSchedule.orderedWeekdays(startingAt: 2).map(\.weekday), [2, 3, 4, 5, 6, 7, 1])
    }
}
