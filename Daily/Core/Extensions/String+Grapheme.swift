import Foundation

/// Unicode extended grapheme cluster helpers and note validation (BR-07, BR-08).
enum NoteConstraints {
    static let maxTitleLength = 120
    static let maxContentLength = 10_000
    static let maxPhotosPerDay = 4
}

extension String {
    /// Swift `String.count` counts Unicode extended grapheme clusters (matching PRD BR-07).
    var graphemeCount: Int {
        self.count
    }

    var trimmedWhitespaceAndNewlines: String {
        self.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isBlank: Bool {
        trimmedWhitespaceAndNewlines.isEmpty
    }
}

enum NoteValidator {
    static func validate(
        title: String,
        content: String,
        hasExistingCommittedNote: Bool
    ) -> NoteValidationResult {
        let titleCount = title.graphemeCount
        if titleCount > NoteConstraints.maxTitleLength {
            return .titleTooLong(count: titleCount, max: NoteConstraints.maxTitleLength)
        }

        let contentCount = content.graphemeCount
        if contentCount > NoteConstraints.maxContentLength {
            return .contentTooLong(count: contentCount, max: NoteConstraints.maxContentLength)
        }

        if content.isBlank {
            if !hasExistingCommittedNote && title.isEmpty && content.isEmpty {
                return .emptyNew
            }
            return .incompleteDraft(title: title, content: content)
        }

        let optionalTitle = title.isBlank ? nil : title
        return .valid(title: optionalTitle, content: content)
    }
}
