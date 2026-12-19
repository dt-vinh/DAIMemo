import Foundation
import SwiftData

/// Persistent daily business entity keyed uniquely by Gregorian dateKey (YYYY-MM-DD).
/// Satisfies PRD §12.1 and BR-01, BR-06, BR-09, BR-10.
@Model
final class DailyRecord {
    @Attribute(.unique) var id: UUID
    @Attribute(.unique) var dateKey: String

    // Check-in domain (independent of notes)
    var isCheckedIn: Bool
    var checkInAt: Date?
    var checkInTimeZone: String?

    // Official note domain (independent of check-in)
    var noteTitle: String?
    var noteContent: String?
    var noteCreatedAt: Date?
    var noteUpdatedAt: Date?

    // Record lifecycle timestamps (UTC; never used as business date key)
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        dateKey: String,
        isCheckedIn: Bool = false,
        checkInAt: Date? = nil,
        checkInTimeZone: String? = nil,
        noteTitle: String? = nil,
        noteContent: String? = nil,
        noteCreatedAt: Date? = nil,
        noteUpdatedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.dateKey = dateKey
        self.isCheckedIn = isCheckedIn
        self.checkInAt = checkInAt
        self.checkInTimeZone = checkInTimeZone
        self.noteTitle = noteTitle
        self.noteContent = noteContent
        self.noteCreatedAt = noteCreatedAt
        self.noteUpdatedAt = noteUpdatedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// True if an official, non-empty committed note exists (BR-08).
    var hasCommittedNote: Bool {
        guard let content = noteContent else { return false }
        return !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// True when the record carries neither a check-in nor an official note (eligible for cleanup per BR-10).
    var isEmptyRecord: Bool {
        !isCheckedIn && !hasCommittedNote
    }
}
