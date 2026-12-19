import XCTest
@testable import Daily

@MainActor
final class StreakMilestoneTests: XCTestCase {
    func testMilestoneThresholdDetection() {
        for milestone in [3, 7, 14, 21, 30, 50, 100, 180, 200, 300, 365] {
            XCTAssertTrue(
                StreakMilestoneService.isMilestone(milestone),
                "Expected \(milestone) to qualify as a streak milestone"
            )
        }

        for nonMilestone in [-1, 0, 1, 2, 4, 5, 6, 8, 13, 15, 29, 99, 101, 150] {
            XCTAssertFalse(
                StreakMilestoneService.isMilestone(nonMilestone),
                "Expected \(nonMilestone) NOT to qualify as a streak milestone"
            )
        }

        XCTAssertEqual(StreakMilestoneService.nextMilestone(after: 0), 3)
        XCTAssertEqual(StreakMilestoneService.nextMilestone(after: 3), 7)
        XCTAssertEqual(StreakMilestoneService.nextMilestone(after: 7), 14)
        XCTAssertEqual(StreakMilestoneService.nextMilestone(after: 365), 400)
    }

    func testDetectMilestoneOnlyEmitsOnActiveCheckInAdvancingOntoMilestone() {
        let hit = StreakMilestoneService.detectMilestone(
            previousStreak: 6,
            newStreak: 7,
            didJustCheckIn: true
        )
        XCTAssertEqual(
            hit,
            StreakMilestoneEvent(milestone: 7, previousStreak: 6, newStreak: 7)
        )

        // Regular increment (0 -> 1 or 5 -> 6) does not trigger confetti milestone
        XCTAssertNil(StreakMilestoneService.detectMilestone(previousStreak: 0, newStreak: 1, didJustCheckIn: true))
        XCTAssertNil(StreakMilestoneService.detectMilestone(previousStreak: 5, newStreak: 6, didJustCheckIn: true))

        // Passive refresh, cancellation, or duplicate tap never triggers milestone
        XCTAssertNil(StreakMilestoneService.detectMilestone(previousStreak: 6, newStreak: 7, didJustCheckIn: false))
        XCTAssertNil(StreakMilestoneService.detectMilestone(previousStreak: 7, newStreak: 6, didJustCheckIn: true))
        XCTAssertNil(StreakMilestoneService.detectMilestone(previousStreak: 7, newStreak: 7, didJustCheckIn: true))
    }
}
