import XCTest

final class ProgressionTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }()

    private func date(_ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    private let rules = FreezeRules(enabled: true, earnEvery: 7, maxStock: 2, startingStock: 1)

    // MARK: Gels

    func testFreezeIsOnlyConsumedOnceTheDayIsOver() {
        let completions = [date(1), date(2), date(3)]
        // Le 4 à 23h59 : rien n'est consommé, la journée n'est pas finie.
        let evening = HabitSchedule.streakInfo(weekdays: [], completions: completions, asOf: date(4, hour: 23, minute: 59),
                                               rules: rules, calendar: calendar)
        XCTAssertEqual(evening.freezesAvailable, 1)
        XCTAssertTrue(evening.frozenDays.isEmpty)
        XCTAssertEqual(HabitSchedule.todayRisk(info: evening, isScheduledToday: true, isDoneToday: false), .freezeWillBeUsed)

        // Le 5 à 0h01 : le 4 est terminé, le gel est utilisé et la série continue.
        let nextMorning = HabitSchedule.streakInfo(weekdays: [], completions: completions, asOf: date(5, hour: 0, minute: 1),
                                                   rules: rules, calendar: calendar)
        XCTAssertEqual(nextMorning.freezesAvailable, 0)
        XCTAssertEqual(nextMorning.current, 3)
        XCTAssertEqual(nextMorning.frozenDays, [calendar.startOfDay(for: date(4))])
    }

    func testRiskWhenNoFreezeLeft() {
        let info = StreakInfo(current: 4, best: 4, freezesAvailable: 0)
        XCTAssertEqual(HabitSchedule.todayRisk(info: info, isScheduledToday: true, isDoneToday: false), .streakWillBreak)
        XCTAssertEqual(HabitSchedule.todayRisk(info: info, isScheduledToday: true, isDoneToday: true), .none)
        XCTAssertEqual(HabitSchedule.todayRisk(info: info, isScheduledToday: false, isDoneToday: false), .none)
    }

    // MARK: XP & niveaux

    func testLevelThresholds() {
        XCTAssertEqual(Progression.xpRequired(forLevel: 1), 0)
        XCTAssertEqual(Progression.xpRequired(forLevel: 2), 100)
        XCTAssertEqual(Progression.xpRequired(forLevel: 3), 300)
        XCTAssertEqual(Progression.title(for: 1), "Débutant")
        XCTAssertEqual(Progression.title(for: 6), "Régulier")
        XCTAssertEqual(Progression.nextTitle(after: 5)?.level, 8)
    }

    func testXPRewardsContinuity() {
        // 3 jours d'affilée : 10 + 11 + 12, +50 au palier de 3 jours, +20 × 3 journées parfaites.
        let record = HabitRecord(createdAt: date(1, hour: 8), weekdays: [], completions: [date(1), date(2), date(3)], target: 1)
        let progress = Progression.compute(records: [record], asOf: date(3, hour: 20), rules: rules, calendar: calendar)
        XCTAssertEqual(progress.totalXP, 33 + 50 + 60)
        XCTAssertEqual(progress.level, 2)
        XCTAssertEqual(progress.xpToday, 12 + 50 + 20)
    }

    func testBrokenStreakResetsBonus() {
        let record = HabitRecord(createdAt: date(1, hour: 8), weekdays: [], completions: [date(1), date(2), date(4)], target: 1)
        let progress = Progression.compute(records: [record], asOf: date(4, hour: 20), rules: .disabled, calendar: calendar)
        // 10 + 11, puis série cassée le 3 → 10 ; 3 journées parfaites.
        XCTAssertEqual(progress.totalXP, 31 + 60)
    }

    // MARK: Ordre par heure & statut

    func testProximityOrdering() {
        let habits = [
            TimedHabit(isDone: false, reminderMinutes: [20 * 60], sortOrder: 0),   // 20h
            TimedHabit(isDone: true, reminderMinutes: [13 * 60], sortOrder: 1),    // faite
            TimedHabit(isDone: false, reminderMinutes: [], sortOrder: 2),          // sans horaire
            TimedHabit(isDone: false, reminderMinutes: [12 * 60 + 30], sortOrder: 3), // 12h30
            TimedHabit(isDone: false, reminderMinutes: [8 * 60, 14 * 60], sortOrder: 4), // 14h la plus proche
        ]
        let order = HabitOrdering.indicesByProximity(habits, now: date(3, hour: 13), calendar: calendar)
        XCTAssertEqual(order, [3, 4, 0, 2, 1])
    }

    func testStatus() {
        let now = date(3, hour: 13)
        XCTAssertEqual(HabitOrdering.status(isDone: true, reminderMinutes: [8 * 60], now: now, calendar: calendar), .done)
        XCTAssertEqual(HabitOrdering.status(isDone: false, reminderMinutes: [8 * 60], now: now, calendar: calendar), .late)
        XCTAssertEqual(HabitOrdering.status(isDone: false, reminderMinutes: [18 * 60], now: now, calendar: calendar), .todo)
        XCTAssertEqual(HabitOrdering.status(isDone: false, reminderMinutes: [], now: now, calendar: calendar), .todo)
    }
}
