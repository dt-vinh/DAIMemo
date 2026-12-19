import SwiftData
import XCTest
@testable import Daily

@MainActor
final class DateKeyAndTimezoneTests: XCTestCase {
    /// AC08 & AC22: Historical dateKey and original checkInTimeZone remain stable after timezone shift.
    func testAC22_TimezoneChangePreservesHistoricalDateKeyAndOriginalTime() throws {
        let schema = Schema([DailyRecord.self, NoteDraft.self, NotePhotoAttachment.self, UserSettings.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let repository = SwiftDataDailyRepository(modelContext: ModelContext(container))

        // Check in at 2026-12-19 08:15 in Asia/Ho_Chi_Minh (UTC+7)
        let clock = MockClock(year: 2026, month: 12, day: 19, hour: 8, minute: 15, timeZoneIdentifier: "Asia/Ho_Chi_Minh")
        let checked = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        XCTAssertEqual(checked.dateKey, "2026-12-19")
        XCTAssertEqual(checked.checkInTimeZone, "Asia/Ho_Chi_Minh")

        // Travel west to America/Los_Angeles (UTC-8): same instant is 2026-12-18 17:15 locally
        clock.switchTimeZone("America/Los_Angeles")
        XCTAssertEqual(DateKeyService.todayKey(clock: clock), "2026-12-18")

        // Historical record still belongs to 2026-12-19 and displays 08:15 in its original timezone
        let persisted = try repository.snapshot(for: "2026-12-19")
        XCTAssertTrue(persisted.isCheckedIn)
        let formattedOriginal = DailyDateFormatter.formattedTime(
            try XCTUnwrap(persisted.checkInAt),
            timeZoneIdentifier: persisted.checkInTimeZone,
            fallbackTimeZone: clock.timeZone,
            language: .vi
        )
        XCTAssertEqual(formattedOriginal, "08:15")
    }

    /// AC20 & BR-04: Distinguishes beforeTracking, missed, pendingToday, and future states.
    func testAC20_DayStatusClassification() {
        let today = "2026-12-19"
        let trackingStart = "2026-12-13"

        XCTAssertEqual(
            DateKeyService.resolveCheckInState(for: "2026-12-12", snapshot: nil, todayKey: today, trackingStartDate: trackingStart),
            .beforeTracking
        )
        XCTAssertEqual(
            DateKeyService.resolveCheckInState(for: "2026-12-15", snapshot: nil, todayKey: today, trackingStartDate: trackingStart),
            .missed
        )
        XCTAssertEqual(
            DateKeyService.resolveCheckInState(for: "2026-12-19", snapshot: nil, todayKey: today, trackingStartDate: trackingStart),
            .pendingToday
        )
        XCTAssertEqual(
            DateKeyService.resolveCheckInState(for: "2026-12-20", snapshot: nil, todayKey: today, trackingStartDate: trackingStart),
            .future
        )
    }

    /// AC26 & BR-09: If timezone shifts west so the editor's locked dateKey becomes a future date, commit is blocked.
    func testAC26_LockedDateKeyBecomingFutureBlocksCommit() throws {
        let schema = Schema([DailyRecord.self, NoteDraft.self, NotePhotoAttachment.self, UserSettings.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let repository = SwiftDataDailyRepository(modelContext: ModelContext(container))

        let clock = MockClock(year: 2026, month: 12, day: 19, hour: 2, minute: 0, timeZoneIdentifier: "Asia/Ho_Chi_Minh")
        clock.switchTimeZone("America/Los_Angeles") // Local date is now 2026-12-18, making 2026-12-19 a future date

        XCTAssertThrowsError(
            try repository.saveNote(dateKey: "2026-12-19", title: nil, content: "Test", clock: clock)
        ) { error in
            XCTAssertEqual(error as? DailyError, .futureDateNotAllowed)
        }
    }
}
