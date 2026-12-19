import Foundation

/// Pure V1.1 Note Search engine implementing PRD §13.2:
/// trim, case-insensitive, Vietnamese diacritic-insensitive (including đ/Đ), inclusive date range filter,
/// newest-first sorting, and strict exclusion of incomplete drafts or check-in-only records.
struct NoteSearchService: Sendable {
    static func normalize(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let foldedD = trimmed
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "d")
        return foldedD.folding(
            options: [.diacriticInsensitive, .caseInsensitive],
            locale: Locale(identifier: "vi_VN")
        )
    }

    static func search(
        snapshots: [DailySnapshot],
        query: String,
        fromDateKey: String? = nil,
        toDateKey: String? = nil
    ) throws -> [DailySnapshot] {
        let from = fromDateKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        let to = toDateKey?.trimmingCharacters(in: .whitespacesAndNewlines)

        if let from, !from.isEmpty,
           let to, !to.isEmpty,
           DateKeyService.compare(from, to) == .orderedDescending {
            throw DailyError.invalidDateRange
        }

        let normalizedQuery = normalize(query)

        return snapshots
            .filter { snap in
                // Exclude incomplete NoteDrafts and check-in-only days (PRD §8 & §13.2)
                guard snap.hasCommittedNote else { return false }

                if let from, !from.isEmpty,
                   DateKeyService.compare(snap.dateKey, from) == .orderedAscending {
                    return false
                }
                if let to, !to.isEmpty,
                   DateKeyService.compare(snap.dateKey, to) == .orderedDescending {
                    return false
                }

                if normalizedQuery.isEmpty {
                    return true
                }

                let titleNorm = normalize(snap.noteTitle ?? "")
                let contentNorm = normalize(snap.noteContent ?? "")
                return titleNorm.contains(normalizedQuery) || contentNorm.contains(normalizedQuery)
            }
            .sorted { $0.dateKey > $1.dateKey }
    }
}
