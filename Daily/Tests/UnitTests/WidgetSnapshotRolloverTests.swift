import XCTest
@testable import Daily

@MainActor
final class WidgetSnapshotRolloverTests: XCTestCase {
    func testBuildSnapshotReflectsTodayStatusAndSevenDayStreak() throws {
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let clock = MockClock(iso8601: "2026-12-19T01:15:00Z", timeZone: tz)
        let settings = UserSettingsSnapshot(
            trackingStartDate: "2026-12-13",
            theme: .system,
            language: .vi,
            schemaVersion: 2,
            checkInReminderEnabled: false,
            checkInReminderHour: 8,
            checkInReminderMinute: 0,
            noteReminderEnabled: false,
            noteReminderHour: 21,
            noteReminderMinute: 0,
            biometricLockEnabled: false
        )

        let records: [DailySnapshot] = (13...19).map { day in
            DailySnapshot(
                dateKey: String(format: "2026-12-%02d", day),
                isCheckedIn: true,
                checkInAt: clock.now,
                checkInTimeZone: tz.identifier,
                noteTitle: "Private title \(day)",
                noteContent: "Confidential journal body \(day)",
                noteCreatedAt: clock.now,
                noteUpdatedAt: clock.now,
                draft: nil
            )
        }

        let snapshot = WidgetSyncService.buildSnapshot(
            snapshots: records,
            settings: settings,
            clock: clock
        )

        XCTAssertEqual(snapshot.todayDateKey, "2026-12-19")
        XCTAssertTrue(snapshot.isCheckedInToday)
        XCTAssertEqual(snapshot.todayCheckInTimeText, "08:15")
        XCTAssertEqual(snapshot.currentStreak, 7)
        XCTAssertEqual(snapshot.longestStreak, 7)
        XCTAssertEqual(snapshot.recentSevenDays.count, 7)
        XCTAssertTrue(snapshot.recentSevenDays.allSatisfy(\.isCheckedIn))

        // Verify encoded JSON never contains private note contents (NFR-02)
        let encoded = try JSONEncoder().encode(snapshot)
        let payloadString = String(decoding: encoded, as: UTF8.self)
        XCTAssertFalse(payloadString.contains("Confidential journal body"))
        XCTAssertFalse(payloadString.contains("Private title"))
    }

    func testMidnightRolloverPreservesStreakOnNextDayAndResetsAfterMissedDay() {
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let formatter = ISO8601DateFormatter()
        let dec19Morning = formatter.date(from: "2026-12-19T01:15:00Z")!
        let dec20Midnight = formatter.date(from: "2026-12-19T17:01:00Z")! // 2026-12-20 00:01 ICT
        let dec21Midnight = formatter.date(from: "2026-12-20T17:01:00Z")! // 2026-12-21 00:01 ICT

        let dots: [WidgetDayDot] = (13...19).map { day in
            WidgetDayDot(
                dateKey: String(format: "2026-12-%02d", day),
                isCheckedIn: true,
                isToday: day == 19
            )
        }

        let base = DailyWidgetSnapshot(
            todayDateKey: "2026-12-19",
            isCheckedInToday: true,
            todayCheckInTimeText: "08:15",
            currentStreak: 7,
            longestStreak: 7,
            recentSevenDays: dots,
            languageCode: "vi",
            updatedAt: dec19Morning
        )

        // Next day (2026-12-20): today becomes pending, streak stays 7 because yesterday (12-19) was checked in
        let nextDay = base.resolved(for: dec20Midnight, timeZone: tz)
        XCTAssertEqual(nextDay.todayDateKey, "2026-12-20")
        XCTAssertFalse(nextDay.isCheckedInToday)
        XCTAssertNil(nextDay.todayCheckInTimeText)
        XCTAssertEqual(nextDay.currentStreak, 7)
        XCTAssertEqual(nextDay.recentSevenDays.last?.dateKey, "2026-12-20")
        XCTAssertEqual(nextDay.recentSevenDays.last?.isCheckedIn, false)
        XCTAssertEqual(nextDay.recentSevenDays.dropLast().last?.isCheckedIn, true)

        // Two days later (2026-12-21) without checking in on Dec 20: streak resets to 0
        let twoDaysLater = base.resolved(for: dec21Midnight, timeZone: tz)
        XCTAssertEqual(twoDaysLater.todayDateKey, "2026-12-21")
        XCTAssertFalse(twoDaysLater.isCheckedInToday)
        XCTAssertEqual(twoDaysLater.currentStreak, 0)
        XCTAssertEqual(twoDaysLater.longestStreak, 7)
    }

    func testMidnightRolloverResetsStreakIfPreviousDayWasNotCheckedIn() {
        let tz = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let formatter = ISO8601DateFormatter()
        let dec19 = formatter.date(from: "2026-12-19T01:15:00Z")!
        let dec20 = formatter.date(from: "2026-12-19T17:01:00Z")!

        let pendingTodayWithYesterdayStreak = DailyWidgetSnapshot(
            todayDateKey: "2026-12-19",
            isCheckedInToday: false,
            todayCheckInTimeText: nil,
            currentStreak: 6,
            longestStreak: 6,
            recentSevenDays: [],
            languageCode: "en",
            updatedAt: dec19
        )

        let nextDay = pendingTodayWithYesterdayStreak.resolved(for: dec20, timeZone: tz)
        XCTAssertEqual(nextDay.todayDateKey, "2026-12-20")
        XCTAssertFalse(nextDay.isCheckedInToday)
        XCTAssertEqual(nextDay.currentStreak, 0)
    }
}
