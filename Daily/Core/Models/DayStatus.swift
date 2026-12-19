import Foundation

/// Explicit semantic state of a calendar day's check-in status (PRD §6, BR-04, BR-05, AC20).
enum DayCheckInState: Equatable, Sendable {
    case checkedIn(at: Date, timeZoneIdentifier: String?)
    case pendingToday
    case missed
    case beforeTracking
    case future
    case clockBeforeTrackingStart
}

/// Snapshot DTO passed from repositories to view models so UI never mutates SwiftData models directly.
struct DailySnapshot: Equatable, Sendable {
    let dateKey: String
    let isCheckedIn: Bool
    let checkInAt: Date?
    let checkInTimeZone: String?
    let noteTitle: String?
    let noteContent: String?
    let noteCreatedAt: Date?
    let noteUpdatedAt: Date?
    let draftTitle: String?
    let draftContent: String?
    let draftUpdatedAt: Date?

    var hasCommittedNote: Bool {
        guard let content = noteContent else { return false }
        return !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasDraft: Bool {
        draftUpdatedAt != nil && (!(draftTitle ?? "").isEmpty || !(draftContent ?? "").isEmpty)
    }

    static func empty(dateKey: String) -> DailySnapshot {
        DailySnapshot(
            dateKey: dateKey,
            isCheckedIn: false,
            checkInAt: nil,
            checkInTimeZone: nil,
            noteTitle: nil,
            noteContent: nil,
            noteCreatedAt: nil,
            noteUpdatedAt: nil,
            draftTitle: nil,
            draftContent: nil,
            draftUpdatedAt: nil
        )
    }
}

/// Validation result for note title and content constraints (BR-07, BR-08).
enum NoteValidationResult: Equatable, Sendable {
    case valid(title: String?, content: String)
    case incompleteDraft(title: String, content: String)
    case emptyNew
    case titleTooLong(count: Int, max: Int)
    case contentTooLong(count: Int, max: Int)
}
