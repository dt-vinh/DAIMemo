import Foundation
import Observation

@Observable
@MainActor
final class NoteSearchViewModel {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    var query: String = "" {
        didSet { runSearch() }
    }
    var useDateFilter: Bool = false {
        didSet { runSearch() }
    }
    var fromDate: Date
    var toDate: Date

    private(set) var results: [DailySnapshot] = []
    private(set) var validationErrorMessage: String?

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization

        let today = clock.now
        let calendar = DateKeyService.gregorianCalendar(timeZone: clock.timeZone)
        self.toDate = today
        self.fromDate = calendar.date(byAdding: .day, value: -30, to: today) ?? today
        runSearch()
    }

    func updateDateRange(from: Date, to: Date) {
        self.fromDate = from
        self.toDate = to
        runSearch()
    }

    func clearDateFilter() {
        useDateFilter = false
        validationErrorMessage = nil
        runSearch()
    }

    func runSearch() {
        let fromKey: String? = useDateFilter
            ? DateKeyService.dateKey(for: fromDate, timeZone: clock.timeZone)
            : nil
        let toKey: String? = useDateFilter
            ? DateKeyService.dateKey(for: toDate, timeZone: clock.timeZone)
            : nil

        do {
            let all = try repository.allSnapshots()
            results = try NoteSearchService.search(
                snapshots: all,
                query: query,
                fromDateKey: fromKey,
                toDateKey: toKey
            )
            validationErrorMessage = nil
        } catch let error as DailyError {
            results = []
            validationErrorMessage = localization.string(error.messageKey)
        } catch {
            results = []
            validationErrorMessage = localization.string("msg.save_error")
        }
    }
}
