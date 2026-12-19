import Foundation
import Observation

/// ViewModel for S04 Daily Detail enforcing BR-02 (no past/future check-in), BR-04 (beforeTracking vs missed),
/// and BR-06 (notes allowed for today and past dates, blocked for future dates).
@Observable
@MainActor
final class DailyDetailViewModel {
    let dateKey: String
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    private(set) var todayKey: String
    private(set) var trackingStartDate: String
    private(set) var snapshot: DailySnapshot
    private(set) var isSavingCheckIn: Bool = false
    private(set) var checkInSuccessCount: Int = 0
    var showCancelConfirmation: Bool = false
    var toast: ToastMessage?

    init(
        dateKey: String,
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.dateKey = dateKey
        self.repository = repository
        self.clock = clock
        self.localization = localization

        let today = DateKeyService.todayKey(clock: clock)
        self.todayKey = today
        self.trackingStartDate = today
        self.snapshot = .empty(dateKey: dateKey)
        reload()
    }

    var isToday: Bool { DateKeyService.isToday(dateKey, relativeTo: todayKey) }
    var isPast: Bool { DateKeyService.isPast(dateKey, relativeTo: todayKey) }
    var isFuture: Bool { DateKeyService.isFuture(dateKey, relativeTo: todayKey) }
    var canEditNote: Bool { !isFuture }

    var checkInState: DayCheckInState {
        DateKeyService.resolveCheckInState(
            for: dateKey,
            snapshot: snapshot,
            todayKey: todayKey,
            trackingStartDate: trackingStartDate
        )
    }

    func reload() {
        todayKey = DateKeyService.todayKey(clock: clock)
        do {
            let settings = try repository.loadOrInitializeSettings(clock: clock)
            trackingStartDate = settings.trackingStartDate
            snapshot = try repository.snapshot(for: dateKey)
        } catch {
            toast = ToastMessage(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry")
            ) { [weak self] in
                self?.reload()
            }
        }
    }

    func performTodayCheckIn() {
        guard isToday, !isSavingCheckIn else { return }
        isSavingCheckIn = true
        defer { isSavingCheckIn = false }

        let wasCheckedIn = snapshot.isCheckedIn
        do {
            let updated = try repository.checkIn(expectedTodayKey: dateKey, clock: clock)
            snapshot = updated
            if !wasCheckedIn && updated.isCheckedIn {
                checkInSuccessCount += 1
            }
            toast = ToastMessage(
                text: localization.string("msg.checkin_success"),
                tone: .success,
                retryTitle: nil,
                onRetry: nil
            )
        } catch let error as DailyError {
            HapticFeedback.error()
            reload()
            toast = ToastMessage(
                text: localization.string(error.messageKey),
                tone: .warning,
                retryTitle: nil,
                onRetry: nil
            )
        } catch {
            HapticFeedback.error()
            toast = ToastMessage(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry")
            ) { [weak self] in
                self?.performTodayCheckIn()
            }
        }
    }

    func confirmCancelTodayCheckIn() {
        guard isToday, !isSavingCheckIn else { return }
        isSavingCheckIn = true
        defer { isSavingCheckIn = false }

        do {
            snapshot = try repository.cancelCheckIn(expectedTodayKey: dateKey, clock: clock)
            HapticFeedback.warning()
            toast = ToastMessage(
                text: localization.string("msg.cancel_success"),
                tone: .success,
                retryTitle: nil,
                onRetry: nil
            )
        } catch let error as DailyError {
            HapticFeedback.error()
            reload()
            toast = ToastMessage(
                text: localization.string(error.messageKey),
                tone: .warning,
                retryTitle: nil,
                onRetry: nil
            )
        } catch {
            HapticFeedback.error()
            toast = ToastMessage(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry")
            ) { [weak self] in
                self?.confirmCancelTodayCheckIn()
            }
        }
    }
}
