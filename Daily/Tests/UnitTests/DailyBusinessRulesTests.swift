import SwiftData
import XCTest
@testable import Daily

@MainActor
final class DailyBusinessRulesTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: SwiftDataDailyRepository!
    private var clock: MockClock!

    override func setUpWithError() throws {
        let schema = Schema([DailyRecord.self, NoteDraft.self, NotePhotoAttachment.self, UserSettings.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: schema, configurations: [config])
        repository = SwiftDataDailyRepository(modelContext: ModelContext(container))
        clock = MockClock(year: 2026, month: 12, day: 19, hour: 8, minute: 15)
    }

    override func tearDownWithError() throws {
        repository = nil
        container = nil
        clock = nil
    }

    /// AC01: Fresh launch offline creates trackingStartDate = today and zero empty DailyRecords (BR-10).
    func testAC01_FirstLaunchInitializesTrackingStartDateWithoutEmptyRecord() throws {
        let settings = try repository.loadOrInitializeSettings(clock: clock)
        XCTAssertEqual(settings.trackingStartDate, "2026-12-19")
        XCTAssertEqual(settings.language, .vi)
        XCTAssertEqual(settings.theme, .system)

        let today = try repository.snapshot(for: "2026-12-19")
        XCTAssertFalse(today.isCheckedIn)
        XCTAssertFalse(today.hasCommittedNote)
    }

    /// AC02 & AC03: Check-in saves 1 unique record; repeated check-in is idempotent and preserves checkInAt.
    func testAC02_AC03_CheckInAndIdempotentDuplicateGuard() throws {
        let first = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        XCTAssertTrue(first.isCheckedIn)
        XCTAssertNotNil(first.checkInAt)
        XCTAssertEqual(first.checkInTimeZone, "Asia/Ho_Chi_Minh")

        clock.advance(minutes: 10)
        let duplicate = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        XCTAssertEqual(duplicate.checkInAt, first.checkInAt, "BR-01/AC03: Original checkInAt must not change")
    }

    /// AC05 & AC06: Cancelling check-in preserves note; re-checking in same day records a new timestamp.
    func testAC05_AC06_CancelPreservesNoteAndReCheckInUpdatesTimestamp() throws {
        let initial = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        _ = try repository.saveNote(
            dateKey: "2026-12-19",
            title: "Kế hoạch",
            content: "Học tiếng Đức",
            clock: clock
        )

        let cancelled = try repository.cancelCheckIn(expectedTodayKey: "2026-12-19", clock: clock)
        XCTAssertFalse(cancelled.isCheckedIn)
        XCTAssertNil(cancelled.checkInAt)
        XCTAssertNil(cancelled.checkInTimeZone)
        XCTAssertEqual(cancelled.noteTitle, "Kế hoạch")
        XCTAssertEqual(cancelled.noteContent, "Học tiếng Đức")

        clock.advance(hours: 2)
        let reChecked = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        XCTAssertTrue(reChecked.isCheckedIn)
        XCTAssertNotEqual(reChecked.checkInAt, initial.checkInAt)
        XCTAssertEqual(reChecked.noteContent, "Học tiếng Đức")
    }

    /// AC09: Commit failure rolls back without fake success.
    func testAC09_SimulatedCommitFailurePreservesPriorState() throws {
        _ = try repository.loadOrInitializeSettings(clock: clock)
        repository.shouldSimulateCommitFailure = true

        XCTAssertThrowsError(try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)) { error in
            XCTAssertEqual(error as? DailyError, .persistenceFailed)
        }

        repository.shouldSimulateCommitFailure = false
        let afterFailure = try repository.snapshot(for: "2026-12-19")
        XCTAssertFalse(afterFailure.isCheckedIn)
    }

    /// AC10: Date rolled past midnight before tap -> rejects stale check-in with DailyError.dateChanged.
    func testAC10_StaleDateCheckInThrowsDateChanged() throws {
        _ = try repository.loadOrInitializeSettings(clock: clock)
        clock.advance(days: 1) // Now 2026-12-20

        XCTAssertThrowsError(try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)) { error in
            XCTAssertEqual(error as? DailyError, .dateChanged(expected: "2026-12-19", current: "2026-12-20"))
        }

        let oldDay = try repository.snapshot(for: "2026-12-19")
        XCTAssertFalse(oldDay.isCheckedIn)
    }

    /// BR-05: Device clock moved earlier than trackingStartDate locks check-in.
    func testBR05_ClockBeforeTrackingStartLocksCheckIn() throws {
        _ = try repository.loadOrInitializeSettings(clock: clock) // trackingStartDate = 2026-12-19
        clock.advance(days: -2) // 2026-12-17

        XCTAssertThrowsError(try repository.checkIn(expectedTodayKey: "2026-12-17", clock: clock)) { error in
            XCTAssertEqual(error as? DailyError, .clockBeforeTrackingStart)
        }
    }

    /// AC23: Theme and language updates persist independently without altering notes or dateKeys.
    func testAC23_ThemeAndLanguagePersistence() throws {
        _ = try repository.loadOrInitializeSettings(clock: clock)
        _ = try repository.saveNote(dateKey: "2026-12-19", title: nil, content: "Xin chào 🌿", clock: clock)

        let updatedTheme = try repository.updateAppearance(.dark)
        XCTAssertEqual(updatedTheme.theme, .dark)

        let updatedLang = try repository.updateLanguage(.en)
        XCTAssertEqual(updatedLang.language, .en)

        let snap = try repository.snapshot(for: "2026-12-19")
        XCTAssertEqual(snap.dateKey, "2026-12-19")
        XCTAssertEqual(snap.noteContent, "Xin chào 🌿")
    }

    /// CoreHaptics / UIImpactFeedbackGenerator trigger increments strictly on fresh check-in commit, never on error or duplicate.
    func testCheckInHapticTriggerIncrementsOnlyOnFreshCommit() throws {
        let vm = TodayViewModel(
            repository: repository,
            clock: clock,
            localization: LocalizationService(language: .vi)
        )
        XCTAssertEqual(vm.checkInSuccessCount, 0)

        repository.shouldSimulateCommitFailure = true
        vm.performCheckIn()
        XCTAssertEqual(vm.checkInSuccessCount, 0, "Failed commit must not fire success haptic")

        repository.shouldSimulateCommitFailure = false
        vm.performCheckIn()
        XCTAssertEqual(vm.checkInSuccessCount, 1)

        vm.performCheckIn()
        XCTAssertEqual(vm.checkInSuccessCount, 1, "Duplicate check-in must not re-fire haptic")
    }
}
