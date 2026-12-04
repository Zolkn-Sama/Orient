import XCTest

final class MaxLinesTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_796_000_000)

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
        XCTAssertTrue(MaxLines.nextReminder(habit: "Eau", time: "18:00", minutes: 200, streak: 4, mood: nil).contains("🔥 4"))
    }

    func testWeekCommentMentionsTrend() {
        XCTAssertTrue(MaxLines.weekComment(rate: 0.8, delta: 0.1, perfectDays: 2, elapsedDays: 5, isCurrentWeek: true, mood: 4)
            .hasPrefix("+10 pts"))
        XCTAssertEqual(MaxLines.weekComment(rate: 0.8, delta: 0, perfectDays: 0, elapsedDays: 5, isCurrentWeek: true, mood: nil),
                       "80 % cette semaine, quelle régularité !")
        XCTAssertTrue(MaxLines.weekComment(rate: 0.8, delta: 0.2, perfectDays: 0, elapsedDays: 5, isCurrentWeek: true, mood: 1.5)
            .contains("🤎"))
    }

    func testPoseForRate() {
        XCTAssertEqual(MaxLines.pose(forRate: nil), Mood.defaultPose)
        XCTAssertEqual(MaxLines.pose(forRate: 0.1), "max-sad")
        XCTAssertEqual(MaxLines.pose(forRate: 1), "max-relax")
    }
}
