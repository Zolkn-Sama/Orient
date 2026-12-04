import XCTest

final class MaxMoodReplyTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_796_000_000)

    private func context(
        yesterdayDone: [String] = ["Lire", "Courir"],
        yesterdayMissed: [String] = ["Méditer"],
        frozen: [String] = [],
        pending: [MoodContext.Planned] = [.init(name: "Boire de l'eau", time: "12:00"), .init(name: "Yoga", time: "18:00")],
        todayPlanned: Int = 3,
        easiest: String? = "Yoga",
        topStreak: (String, Int)? = ("Boire de l'eau", 9)
    ) -> MoodContext {
        var c = MoodContext()
        c.yesterdayDone = yesterdayDone
        c.yesterdayMissed = yesterdayMissed
        c.yesterdayPlanned = yesterdayDone.count + yesterdayMissed.count
        c.yesterdayFrozen = frozen
        c.todayPlanned = todayPlanned
        c.todayPending = pending
        c.easiest = easiest
        c.topStreak = topStreak.map { (name: $0.0, days: $0.1) }
        return c
    }

    func testLowMoodPraisesYesterdayAndSuggestsTheEasiestHabit() {
        let reply = MaxMoodReply.compose(rating: 1, context: context(), day: day)
        XCTAssertTrue(reply.contains("« Lire » et « Courir »"), reply)
        XCTAssertTrue(reply.contains("choisis « Yoga »"), reply)
    }

    func testNeutralMoodGivesYesterdayScoreAndNextHabit() {
        let reply = MaxMoodReply.compose(rating: 3, context: context(), day: day)
        XCTAssertTrue(reply.contains("Hier : 2/3"), reply)
        XCTAssertTrue(reply.contains("on commence par « Boire de l'eau » à 12:00"), reply)
    }

    func testHighMoodMentionsMissedHabitAndStreak() {
        let reply = MaxMoodReply.compose(rating: 5, context: context(), day: day)
        XCTAssertTrue(reply.contains("« Méditer » est passée à la trappe"), reply)
        XCTAssertTrue(reply.contains("9 jours 🔥"), reply)
    }

    func testPerfectYesterdayAndAllDoneToday() {
        let c = context(yesterdayMissed: [], pending: [], todayPlanned: 2)
        let reply = MaxMoodReply.compose(rating: 4, context: c, day: day)
        XCTAssertTrue(reply.contains("carton plein (2/2)"), reply)
        XCTAssertTrue(reply.contains("déjà tout coché"), reply)
    }

    func testFreezeUsedYesterdayIsMentioned() {
        let c = context(yesterdayDone: [], yesterdayMissed: ["Courir"], frozen: ["Courir"])
        let reply = MaxMoodReply.compose(rating: 2, context: c, day: day)
        XCTAssertTrue(reply.contains("Un gel ❄️ a sauvé ta série « Courir » hier"), reply)
    }

    func testNothingPlannedTodayAndNoHistory() {
        let reply = MaxMoodReply.compose(rating: 3, context: MoodContext(), day: day)
        XCTAssertTrue(reply.contains("journée libre"), reply)
        XCTAssertFalse(reply.contains("Hier"), reply)
    }

    func testCustomLineCanOpenTheReply() {
        let days = (0..<30).map { day.addingTimeInterval(Double($0) * 86_400) }
        let replies = days.map { MaxMoodReply.compose(rating: 5, context: MoodContext(), day: $0, custom: "Et si on faisait du sport ?") }
        XCTAssertTrue(replies.contains { $0.hasPrefix("Et si on faisait du sport ?") })
    }

    func testStableWithinTheDay() {
        XCTAssertEqual(MaxMoodReply.compose(rating: 4, context: context(), day: day),
                       MaxMoodReply.compose(rating: 4, context: context(), day: day))
    }

    func testListFormatting() {
        XCTAssertEqual(MaxMoodReply.list(["A"]), "« A »")
        XCTAssertEqual(MaxMoodReply.list(["A", "B", "C", "D"]), "« A », « B » et 2 autres")
    }
}
