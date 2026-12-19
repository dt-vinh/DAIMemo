import XCTest
@testable import Daily

@MainActor
final class CalendarStreakTests: XCTestCase {
    private func makeCheckedSnapshot(_ dateKey: String) -> DailySnapshot {
        DailySnapshot(
            dateKey: dateKey,
            isCheckedIn: true,
            checkInAt: Date(),
            checkInTimeZone: "Asia/Ho_Chi_Minh",
            noteTitle: nil,
            noteContent: nil,
            noteCreatedAt: nil,
            noteUpdatedAt: nil,
            draftTitle: nil,
            draftContent: nil,
            draftUpdatedAt: nil
        )
    }

    func testFourDayStreakConnectsAndExtendsToFiveDayStreak() {
        let clock = MockClock(year: 2026, month: 12, day: 18) // Fri Dec 18, 2026
        let fourDays = [
            makeCheckedSnapshot("2026-12-15"), // Tue
            makeCheckedSnapshot("2026-12-16"), // Wed
            makeCheckedSnapshot("2026-12-17"), // Thu
            makeCheckedSnapshot("2026-12-18"), // Fri
        ]

        let summary4 = CalendarStreakService.computeSummary(snapshots: fourDays, clock: clock)
        XCTAssertEqual(summary4.currentStreak, 4)
        XCTAssertEqual(summary4.longestStreak, 4)
        XCTAssertEqual(summary4.totalCheckedInDays, 4)
        XCTAssertTrue(summary4.isCheckedInToday)

        let gridKeys = DateKeyService.monthGridKeys(year: 2026, month: 12, timeZone: clock.timeZone)
        let layouts4 = CalendarStreakService.computeMonthLayouts(
            gridKeys: gridKeys,
            checkedInKeys: Set(fourDays.map(\.dateKey)),
            timeZone: clock.timeZone
        )

        // Start (Tue 15): rounded leading, connected trailing
        XCTAssertEqual(layouts4["2026-12-15"]?.connectLeft, false)
        XCTAssertEqual(layouts4["2026-12-15"]?.connectRight, true)
        XCTAssertEqual(layouts4["2026-12-15"]?.streakLength, 4)

        // Middle (Wed 16, Thu 17): connected on both sides
        XCTAssertEqual(layouts4["2026-12-16"]?.connectLeft, true)
        XCTAssertEqual(layouts4["2026-12-16"]?.connectRight, true)
        XCTAssertEqual(layouts4["2026-12-17"]?.connectLeft, true)
        XCTAssertEqual(layouts4["2026-12-17"]?.connectRight, true)

        // End (Fri 18): connected leading, rounded trailing
        XCTAssertEqual(layouts4["2026-12-18"]?.connectLeft, true)
        XCTAssertEqual(layouts4["2026-12-18"]?.connectRight, false)

        // Advance to Saturday Dec 19 and check in (5th consecutive day)
        clock.advance(days: 1)
        let fiveDays = fourDays + [makeCheckedSnapshot("2026-12-19")]

        let summary5 = CalendarStreakService.computeSummary(snapshots: fiveDays, clock: clock)
        XCTAssertEqual(summary5.currentStreak, 5)
        XCTAssertEqual(summary5.longestStreak, 5)
        XCTAssertEqual(summary5.totalCheckedInDays, 5)
        XCTAssertTrue(summary5.isCheckedInToday)

        let layouts5 = CalendarStreakService.computeMonthLayouts(
            gridKeys: gridKeys,
            checkedInKeys: Set(fiveDays.map(\.dateKey)),
            timeZone: clock.timeZone
        )
        XCTAssertEqual(layouts5["2026-12-18"]?.connectRight, true)
        XCTAssertEqual(layouts5["2026-12-19"]?.connectLeft, true)
        XCTAssertEqual(layouts5["2026-12-19"]?.connectRight, false)
        XCTAssertEqual(layouts5["2026-12-19"]?.streakLength, 5)
    }

    func testOngoingUncheckedTodayDoesNotResetCurrentStreak() {
        // Today is Sat Dec 19, not checked in yet; Tue 15..Fri 18 are checked in
        let clock = MockClock(year: 2026, month: 12, day: 19)
        let fourDays = [
            makeCheckedSnapshot("2026-12-15"),
            makeCheckedSnapshot("2026-12-16"),
            makeCheckedSnapshot("2026-12-17"),
            makeCheckedSnapshot("2026-12-18"),
        ]

        let summary = CalendarStreakService.computeSummary(snapshots: fourDays, clock: clock)
        XCTAssertEqual(summary.currentStreak, 4)
        XCTAssertEqual(summary.longestStreak, 4)
        XCTAssertEqual(summary.totalCheckedInDays, 4)
        XCTAssertFalse(summary.isCheckedInToday)
    }

    func testMissedDayBreaksVisualConnectionAndPreservesHistoricalStreak() {
        // Today is Mon Dec 21; missed Sun Dec 20; historical 4-day streak Dec 16..19
        let clock = MockClock(year: 2026, month: 12, day: 21)
        let snapshots = [
            makeCheckedSnapshot("2026-12-16"),
            makeCheckedSnapshot("2026-12-17"),
            makeCheckedSnapshot("2026-12-18"),
            makeCheckedSnapshot("2026-12-19"),
            // 2026-12-20 missed
            makeCheckedSnapshot("2026-12-21"),
        ]

        let summary = CalendarStreakService.computeSummary(snapshots: snapshots, clock: clock)
        XCTAssertEqual(summary.currentStreak, 1)
        XCTAssertEqual(summary.longestStreak, 4)
        XCTAssertEqual(summary.totalCheckedInDays, 5)

        let gridKeys = DateKeyService.monthGridKeys(year: 2026, month: 12, timeZone: clock.timeZone)
        let layouts = CalendarStreakService.computeMonthLayouts(
            gridKeys: gridKeys,
            checkedInKeys: Set(snapshots.map(\.dateKey)),
            timeZone: clock.timeZone
        )

        // Missed day breaks connection
        XCTAssertEqual(layouts["2026-12-20"], .empty)
        XCTAssertEqual(layouts["2026-12-19"]?.connectRight, false)
        XCTAssertEqual(layouts["2026-12-19"]?.continuesToNext, false)
        // New single-day streak on Dec 21 is isolated
        XCTAssertEqual(layouts["2026-12-21"]?.isCheckedIn, true)
        XCTAssertEqual(layouts["2026-12-21"]?.connectLeft, false)
        XCTAssertEqual(layouts["2026-12-21"]?.connectRight, false)
        XCTAssertEqual(layouts["2026-12-21"]?.streakLength, 1)
        // Historical 4-day streak remains connected
        XCTAssertEqual(layouts["2026-12-16"]?.streakLength, 4)
        XCTAssertEqual(layouts["2026-12-17"]?.connectLeft, true)
        XCTAssertEqual(layouts["2026-12-17"]?.connectRight, true)
    }

    func testCrossWeekRowWrapAndCrossYearContinuity() {
        // Dec 2026: Sun Dec 20 wraps to Mon Dec 21; Thu Dec 31 wraps into Fri Jan 1, 2027
        let clock = MockClock(year: 2027, month: 1, day: 2)
        let snapshots = [
            // Cross-week inside Dec 2026
            makeCheckedSnapshot("2026-12-19"), // Sat
            makeCheckedSnapshot("2026-12-20"), // Sun (row end)
            makeCheckedSnapshot("2026-12-21"), // Mon (next row start)
            // Cross-month & cross-year
            makeCheckedSnapshot("2026-12-30"),
            makeCheckedSnapshot("2026-12-31"),
            makeCheckedSnapshot("2027-01-01"),
            makeCheckedSnapshot("2027-01-02"),
        ]

        let summary = CalendarStreakService.computeSummary(snapshots: snapshots, clock: clock)
        XCTAssertEqual(summary.currentStreak, 4)
        XCTAssertEqual(summary.longestStreak, 4)
        XCTAssertEqual(summary.totalCheckedInDays, 7)

        let checkedKeys = Set(snapshots.map(\.dateKey))

        // December 2026 grid checks
        let decGrid = DateKeyService.monthGridKeys(year: 2026, month: 12, timeZone: clock.timeZone)
        let decLayouts = CalendarStreakService.computeMonthLayouts(
            gridKeys: decGrid,
            checkedInKeys: checkedKeys,
            timeZone: clock.timeZone
        )

        // Sun Dec 20 connects left to Sat 19, wraps right to Mon 21
        XCTAssertEqual(decLayouts["2026-12-20"]?.connectLeft, true)
        XCTAssertEqual(decLayouts["2026-12-20"]?.connectRight, false)
        XCTAssertEqual(decLayouts["2026-12-20"]?.continuesToNext, true)

        // Mon Dec 21 wraps from Sun 20
        XCTAssertEqual(decLayouts["2026-12-21"]?.connectLeft, false)
        XCTAssertEqual(decLayouts["2026-12-21"]?.continuesFromPrevious, true)
        XCTAssertEqual(decLayouts["2026-12-21"]?.streakLength, 3)

        // Dec 31 connects left to Dec 30 and continues into Jan 1, 2027
        XCTAssertEqual(decLayouts["2026-12-31"]?.connectLeft, true)
        XCTAssertEqual(decLayouts["2026-12-31"]?.connectRight, false)
        XCTAssertEqual(decLayouts["2026-12-31"]?.continuesToNext, true)
        XCTAssertEqual(decLayouts["2026-12-31"]?.streakLength, 4)

        // January 2027 grid checks
        let janGrid = DateKeyService.monthGridKeys(year: 2027, month: 1, timeZone: clock.timeZone)
        let janLayouts = CalendarStreakService.computeMonthLayouts(
            gridKeys: janGrid,
            checkedInKeys: checkedKeys,
            timeZone: clock.timeZone
        )

        // Jan 1 continues from Dec 31 and connects right to Jan 2
        XCTAssertEqual(janLayouts["2027-01-01"]?.connectLeft, false)
        XCTAssertEqual(janLayouts["2027-01-01"]?.continuesFromPrevious, true)
        XCTAssertEqual(janLayouts["2027-01-01"]?.connectRight, true)
        XCTAssertEqual(janLayouts["2027-01-01"]?.streakLength, 4)
    }

    func testCancellingTodayCheckInImmediatelyRecalculatesStreak() {
        let clock = MockClock(year: 2026, month: 12, day: 19)
        let fiveDays = [
            makeCheckedSnapshot("2026-12-15"),
            makeCheckedSnapshot("2026-12-16"),
            makeCheckedSnapshot("2026-12-17"),
            makeCheckedSnapshot("2026-12-18"),
            makeCheckedSnapshot("2026-12-19"),
        ]
        XCTAssertEqual(CalendarStreakService.computeSummary(snapshots: fiveDays, clock: clock).currentStreak, 5)

        // Simulate cancelling today's check-in (Dec 19 becomes unchecked)
        let afterCancel = Array(fiveDays.dropLast())
        let summaryAfterCancel = CalendarStreakService.computeSummary(snapshots: afterCancel, clock: clock)
        XCTAssertEqual(summaryAfterCancel.currentStreak, 4)
        XCTAssertEqual(summaryAfterCancel.longestStreak, 4)
        XCTAssertEqual(summaryAfterCancel.totalCheckedInDays, 4)
        XCTAssertFalse(summaryAfterCancel.isCheckedInToday)
    }
}
