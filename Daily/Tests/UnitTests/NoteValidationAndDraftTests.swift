import SwiftData
import XCTest
@testable import Daily

@MainActor
final class NoteValidationAndDraftTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: SwiftDataDailyRepository!
    private var clock: MockClock!

    override func setUpWithError() throws {
        let schema = Schema([DailyRecord.self, NoteDraft.self, NotePhotoAttachment.self, UserSettings.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: schema, configurations: [config])
        repository = SwiftDataDailyRepository(modelContext: ModelContext(container))
        clock = MockClock(year: 2026, month: 12, day: 19, hour: 9, minute: 0)
        _ = try repository.loadOrInitializeSettings(clock: clock)
    }

    /// AC11, AC12, AC14: Independent note creation with Vietnamese/emoji/newlines preserves noteCreatedAt on edits.
    func testAC11_AC12_AC14_IndependentNoteCreateAndEditTimestamps() throws {
        let outcome1 = try repository.saveNote(
            dateKey: "2026-12-19",
            title: "Nhật ký",
            content: "Học tiếng Đức 🇩🇪\nDòng thứ hai",
            clock: clock
        )
        guard case let .committed(snap1) = outcome1 else {
            return XCTFail("Expected committed note")
        }
        XCTAssertFalse(snap1.isCheckedIn)
        XCTAssertEqual(snap1.noteContent, "Học tiếng Đức 🇩🇪\nDòng thứ hai")
        let createdAt = try XCTUnwrap(snap1.noteCreatedAt)
        XCTAssertEqual(snap1.noteUpdatedAt, createdAt)

        clock.advance(minutes: 30)
        let outcome2 = try repository.saveNote(
            dateKey: "2026-12-19",
            title: "Nhật ký",
            content: "Học tiếng Đức 🇩🇪\nĐã ôn Unit 9",
            clock: clock
        )
        guard case let .committed(snap2) = outcome2 else {
            return XCTFail("Expected committed note update")
        }
        XCTAssertEqual(snap2.noteCreatedAt, createdAt, "AC14: noteCreatedAt must never change on edit")
        XCTAssertNotEqual(snap2.noteUpdatedAt, createdAt, "AC14: noteUpdatedAt must update when content changes")
    }

    /// AC13: Creating a note for a past date (even before trackingStartDate) does not alter trackingStartDate or check-in.
    func testAC13_PastNoteBeforeTrackingStartDoesNotAlterTrackingStart() throws {
        let outcome = try repository.saveNote(
            dateKey: "2026-12-01",
            title: "Ghi chú cũ",
            content: "Nội dung ngày trước khi bắt đầu theo dõi",
            clock: clock
        )
        guard case let .committed(snap) = outcome else {
            return XCTFail("Expected committed past note")
        }
        XCTAssertEqual(snap.dateKey, "2026-12-01")
        XCTAssertFalse(snap.isCheckedIn)

        let settings = try repository.loadOrInitializeSettings(clock: clock)
        XCTAssertEqual(settings.trackingStartDate, "2026-12-19")
    }

    /// AC15 & AC16: Title-only or whitespace-only content saves a NoteDraft without deleting committed note.
    func testAC15_AC16_DraftPreservationAndNeverAutoDeletingCommittedNote() throws {
        // AC15: Title only -> draft, not official note
        let draftOnly = try repository.saveNote(
            dateKey: "2026-12-18",
            title: "Chỉ có tiêu đề",
            content: "   \n  ",
            clock: clock
        )
        guard case let .savedDraft(snapDraft) = draftOnly else {
            return XCTFail("Expected savedDraft")
        }
        XCTAssertFalse(snapDraft.hasCommittedNote)
        XCTAssertTrue(snapDraft.hasDraft)

        // AC16: Commit a valid note, then empty the editor -> committed note stays intact + draft saved
        _ = try repository.saveNote(
            dateKey: "2026-12-19",
            title: "Bản gốc",
            content: "Nội dung đã lưu",
            clock: clock
        )
        let emptied = try repository.saveNote(
            dateKey: "2026-12-19",
            title: "Bản gốc",
            content: "",
            clock: clock
        )
        guard case let .savedDraft(snapAfterEmpty) = emptied else {
            return XCTFail("Expected savedDraft preserving committed note")
        }
        XCTAssertTrue(snapAfterEmpty.hasCommittedNote)
        XCTAssertEqual(snapAfterEmpty.noteContent, "Nội dung đã lưu")
        XCTAssertTrue(snapAfterEmpty.hasDraft)
    }

    /// AC17: Deleting note removes official note AND draft while keeping check-in intact.
    func testAC17_DeleteNotePreservesCheckIn() throws {
        let checked = try repository.checkIn(expectedTodayKey: "2026-12-19", clock: clock)
        _ = try repository.saveNote(dateKey: "2026-12-19", title: "T", content: "Body", clock: clock)

        let afterDelete = try repository.deleteNoteAndDraft(for: "2026-12-19")
        XCTAssertFalse(afterDelete.hasCommittedNote)
        XCTAssertFalse(afterDelete.hasDraft)
        XCTAssertTrue(afterDelete.isCheckedIn)
        XCTAssertEqual(afterDelete.checkInAt, checked.checkInAt)
    }

    /// AC24 & BR-07: Title > 120 or Content > 10,000 grapheme clusters throws limit error without truncating.
    func testAC24_GraphemeClusterLimitsEnforcedWithoutTruncation() throws {
        let overTitle = String(repeating: "ế", count: 121)
        XCTAssertThrowsError(
            try repository.saveNote(dateKey: "2026-12-19", title: overTitle, content: "OK", clock: clock)
        ) { error in
            XCTAssertEqual(error as? DailyError, .titleExceedsLimit(count: 121, max: 120))
        }

        let overContent = String(repeating: "👨‍👩‍👧‍👦", count: 10_001)
        XCTAssertThrowsError(
            try repository.saveNote(dateKey: "2026-12-19", title: nil, content: overContent, clock: clock)
        ) { error in
            XCTAssertEqual(error as? DailyError, .contentExceedsLimit(count: 10_001, max: 10_000))
        }
    }

    /// CoreHaptics / UIImpactFeedbackGenerator trigger increments strictly on valid committed note saves, never on drafts or errors.
    func testNoteSaveHapticTriggerIncrementsOnlyOnCommittedNote() throws {
        let vm = NoteEditorViewModel(
            dateKey: "2026-12-19",
            repository: repository,
            clock: clock,
            localization: LocalizationService(language: .vi)
        )
        XCTAssertEqual(vm.noteSaveSuccessCount, 0)

        // Title-only draft must NOT fire note-saved haptic
        vm.title = "Nháp"
        vm.content = "   "
        vm.handleTextChange()
        XCTAssertTrue(vm.flushAndCheckCanExit())
        XCTAssertEqual(vm.noteSaveSuccessCount, 0)

        // Failed persistence must NOT fire note-saved haptic
        repository.shouldSimulateCommitFailure = true
        vm.content = "Nội dung hợp lệ"
        vm.handleTextChange()
        XCTAssertFalse(vm.flushAndCheckCanExit())
        XCTAssertEqual(vm.noteSaveSuccessCount, 0)

        // Successful retry commits and increments haptic trigger once
        repository.shouldSimulateCommitFailure = false
        XCTAssertTrue(vm.retrySave())
        XCTAssertEqual(vm.noteSaveSuccessCount, 1)
    }
}
