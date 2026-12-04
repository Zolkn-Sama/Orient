import XCTest

final class MaxLinesTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_796_000_000)

    func testReplyIsStableForTheDay() {
        let first = MaxLines.moodReply(rating: 2, day: day, custom: nil)
        XCTAssertEqual(first, MaxLines.moodReply(rating: 2, day: day, custom: nil))
        XCTAssertTrue(MaxLines.moodPools[1].contains(first))
    }

    func testCustomReplyIsPartOfThePool() {
        let days = (0..<40).map { day.addingTimeInterval(Double($0) * 86_400) }
        let replies = Set(days.map { MaxLines.moodReply(rating: 5, day: $0, custom: "Réplique perso") })
        XCTAssertTrue(replies.contains("Réplique perso"))
        XCTAssertGreaterThan(replies.count, 2, "Max doit varier ses répliques d'un jour à l'autre")
    }

    func testReminderMentionsHabitTimeAndStreak() {
        let text = MaxLines.reminder(habit: "Lire", time: "21:00", streak: 6, mood: 3, day: day)
        XCTAssertEqual(text.title, "Max · Lire")
        XCTAssertTrue(text.body.contains("Lire"))
        XCTAssertTrue(text.body.contains("6 jours"))
    }

    func testReminderToneFollowsMood() {
        let gentle = (0..<10).map { MaxLines.reminder(habit: "Courir", time: "08:00", streak: 0, mood: 1, day: day.addingTimeInterval(Double($0) * 86_400)).body }
        XCTAssertFalse(gentle.contains { $0.contains("on fonce") || $0.contains("💪") })
    }

    func testNextReminderWording() {
        XCTAssertTrue(MaxLines.nextReminder(habit: "Eau", time: "12:00", minutes: 25, streak: 0, mood: nil).hasPrefix("Dans 25 min"))
        XCTAssertTrue(MaxLines.nextReminder(habit: "Eau", time: "18:00", minutes: 200, streak: 4, mood: nil).contains("4 jours"))
    }

    func testWeekCommentMentionsTrend() {
        let text = MaxLines.weekComment(rate: 0.8, delta: 0.1, perfectDays: 2, elapsedDays: 5, isCurrentWeek: true, mood: 4)
        XCTAssertTrue(text.contains("80 %"))
        XCTAssertTrue(text.contains("+10 pts"))
        XCTAssertTrue(text.contains("2 jours parfaits"))
    }

    func testPoseForRate() {
        XCTAssertEqual(MaxLines.pose(forRate: nil), Mood.defaultPose)
        XCTAssertEqual(MaxLines.pose(forRate: 0.1), "max-sad")
        XCTAssertEqual(MaxLines.pose(forRate: 1), "max-relax")
    }
}
