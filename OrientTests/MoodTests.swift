import XCTest

final class MoodTests: XCTestCase {
    func testRepliesOneLinePerMoodAndQuestionStripped() {
        let text = """
        Comment vas-tu aujourd'hui ?   Réplique un !
        réplique deux

        Réplique trois
        Réplique quatre
        Réplique cinq
        """
        let replies = Mood.parseReplies(text)
        XCTAssertEqual(replies, ["Réplique un !", "Réplique deux", "Réplique trois", "Réplique quatre", "Réplique cinq"])
    }

    func testMissingRepliesFallBack() {
        XCTAssertEqual(Mood.parseReplies("Une seule ligne"), Mood.fallbackReplies)
    }

    func testClampAndPose() {
        XCTAssertEqual(Mood.clamp(0), 1)
        XCTAssertEqual(Mood.clamp(9), 5)
        XCTAssertEqual(Mood.emoji(1), "😢")
        XCTAssertEqual(Mood.pose(5), "max-relax")
        XCTAssertEqual(Mood.pose(nil), Mood.defaultPose)
    }
}
