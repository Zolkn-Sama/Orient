import XCTest

final class MaxMoodReplyTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_796_000_000)
    private var days: [Date] { (0..<60).map { day.addingTimeInterval(Double($0) * 86_400) } }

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

    /// Toutes les répliques possibles pour une humeur et un contexte.
    private func replies(_ rating: Int, _ c: MoodContext) -> Set<String> {
        Set(days.map { MaxMoodReply.compose(rating: rating, context: c, day: $0) })
    }

    func testRepliesAreShortSingleSentences() {
        for rating in Mood.range {
            for line in replies(rating, context()) {
                XCTAssertLessThanOrEqual(line.count, 70, "Trop long : \(line)")
                XCTAssertFalse(line.contains("Hier : 2/3"), line)
            }
        }
    }

    func testLowMoodLinksToYesterdayOrTheEasiestHabit() {
        let all = replies(1, context())
        XCTAssertTrue(all.contains("Bravo pour « Lire » hier ! Aujourd'hui, on y va tout doux."), "\(all)")
        XCTAssertTrue(all.contains("Et si on faisait juste « Yoga » ensemble ?"), "\(all)")
    }

    func testNeutralMoodProposesNextHabitOrCatchUp() {
        let all = replies(3, context())
        XCTAssertTrue(all.contains("Prochaine étape : « Boire de l'eau » à 12:00, on y va ?"), "\(all)")
        XCTAssertTrue(all.contains("On rattrape « Méditer » aujourd'hui ?"), "\(all)")
    }

    func testHighMoodCelebratesStreak() {
        XCTAssertTrue(replies(5, context()).contains("« Boire de l'eau » en est à 9 jours 🔥 On l'allonge ?"))
    }

    func testAllDoneToday() {
        let line = MaxMoodReply.compose(rating: 4, context: context(pending: [], todayPlanned: 2), day: day)
        XCTAssertTrue(line.hasPrefix("Tout est coché") || line.hasPrefix("Journée bouclée"), line)
    }

    func testFreezeMentionedWhenMoodIsLow() {
        let c = context(yesterdayDone: [], yesterdayMissed: ["Courir"], frozen: ["Courir"])
        XCTAssertTrue(replies(2, c).contains("Ta série « Courir » est bien au chaud grâce à un gel ❄️"))
    }

    func testNothingPlannedToday() {
        let c = context(yesterdayDone: [], yesterdayMissed: [], pending: [], todayPlanned: 0, easiest: nil, topStreak: nil)
        XCTAssertEqual(replies(5, c), ["Rien de prévu ? Et si on faisait un peu de sport ?"])
    }

    func testCustomLineIsOneOfTheChoices() {
        let all = Set(days.map { MaxMoodReply.compose(rating: 5, context: context(), day: $0, custom: "Et si on faisait du sport ?") })
        XCTAssertTrue(all.contains("Et si on faisait du sport ?"))
    }

    func testStableWithinTheDay() {
        XCTAssertEqual(MaxMoodReply.compose(rating: 4, context: context(), day: day),
                       MaxMoodReply.compose(rating: 4, context: context(), day: day))
    }
}
