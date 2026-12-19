import Foundation
import SwiftData

/// Persists incomplete or invalid note drafts without polluting official note state.
/// Satisfies PRD §12.2, BR-08, AC15, AC16.
@Model
final class NoteDraft {
    @Attribute(.unique) var dateKey: String
    var title: String
    var content: String
    var updatedAt: Date

    init(
        dateKey: String,
        title: String,
        content: String,
        updatedAt: Date = Date()
    ) {
        self.dateKey = dateKey
        self.title = title
        self.content = content
        self.updatedAt = updatedAt
    }

    var hasAnyInput: Bool {
        !title.isEmpty || !content.isEmpty
    }
}
