import Foundation
import Observation

/// ViewModel for S01 Today screen enforcing midnight refresh (AC08), stale-date guard (AC10),
/// single-tap check-in (AC02, AC03), confirmed cancellation (AC04, AC05), and independent note preview.
@Observable
@MainActor
final class TodayViewModel {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    private(set) var todayKey: String
    private(set) var trackingStartDate: String
    private(set) var snapshot: DailySnapshot
    private(set) var currentStreak: Int = 0
    private(set) var isSavingCheckIn: Bool = false
    private(set) var checkInSuccessCount: Int = 0
    private(set) var streakPulseTrigger: Int = 0
    private(set) var milestoneCelebrationTrigger: Int = 0
    private(set) var celebratedMilestone: Int?
    var showCancelConfirmation: Bool = false
    var toast: ToastMessage?

    private var toastDismissTask: Task<Void, Never>?
    private var milestoneDismissTask: Task<Void, Never>?

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization

        let currentKey = DateKeyService.todayKey(clock: clock)
        self.todayKey = currentKey
        self.trackingStartDate = currentKey
        self.snapshot = .empty(dateKey: currentKey)
        refreshForCurrentDate()
    }

    var checkInState: DayCheckInState {
        DateKeyService.resolveCheckInState(
            for: todayKey,
            snapshot: snapshot,
            todayKey: todayKey,
            trackingStartDate: trackingStartDate
        )
    }

    var greetingText: String {
        let key = DailyDateFormatter.greetingKey(for: clock.now, timeZone: clock.timeZone)
        return localization.string(key)
    }

    var formattedDateHeader: String {
        DailyDateFormatter.formattedHeaderDate(dateKey: todayKey, language: localization.language)
    }

    /// Reloads today's dateKey and snapshot on appearance, foreground resume, midnight rollover, or timezone change (AC08, AC22).
    func refreshForCurrentDate() {
        let latestKey = DateKeyService.todayKey(clock: clock)
        todayKey = latestKey
        do {
            let settings = try repository.loadOrInitializeSettings(clock: clock)
            trackingStartDate = settings.trackingStartDate
            snapshot = try repository.snapshot(for: latestKey)
            let allSnapshots = try repository.allSnapshots()
            currentStreak = StatisticsService.compute(
                snapshots: allSnapshots,
                trackingStartDate: settings.trackingStartDate,
                period: .all,
                clock: clock
            ).currentStreak
        } catch {
            showToast(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry")
            ) { [weak self] in
                self?.refreshForCurrentDate()
            }
        }
    }

    func performCheckIn() {
        guard !isSavingCheckIn else { return }
        isSavingCheckIn = true
        defer { isSavingCheckIn = false }

        let wasCheckedIn = snapshot.isCheckedIn
        let previousStreak = currentStreak
        do {
            let updated = try repository.checkIn(expectedTodayKey: todayKey, clock: clock)
            snapshot = updated
            let allSnapshots = try repository.allSnapshots()
            let updatedStreak = StatisticsService.compute(
                snapshots: allSnapshots,
                trackingStartDate: trackingStartDate,
                period: .all,
                clock: clock
            ).currentStreak
            currentStreak = updatedStreak

            if !wasCheckedIn && updated.isCheckedIn {
                if let milestoneEvent = StreakMilestoneService.detectMilestone(
                    previousStreak: previousStreak,
                    newStreak: updatedStreak,
                    didJustCheckIn: true
                ) {
                    triggerMilestoneCelebration(milestoneEvent.milestone)
                    showToast(
                        text: localization.string("today.milestone_celebration", milestoneEvent.milestone),
                        tone: .success
                    )
                } else {
                    checkInSuccessCount += 1
                    if updatedStreak > previousStreak {
                        streakPulseTrigger += 1
                    }
                    showToast(text: localization.string("msg.checkin_success"), tone: .success)
                }
            } else {
                showToast(text: localization.string("msg.checkin_success"), tone: .success)
            }
        } catch let error as DailyError {
            handleDomainError(error) { [weak self] in
                self?.performCheckIn()
            }
        } catch {
            HapticFeedback.error()
            showToast(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry")
            ) { [weak self] in
                self?.performCheckIn()
            }
        }
    }

    func requestCancelCheckIn() {
        showCancelConfirmation = true
    }

    func confirmCancelCheckIn() {
        guard !isSavingCheckIn else { return }
        isSavingCheckIn = true
        defer { isSavingCheckIn = false }

        do {
            let updated = try repository.cancelCheckIn(expectedTodayKey: todayKey, clock: clock)
            snapshot = updated
            let allSnapshots = try repository.allSnapshots()
            currentStreak = StatisticsService.compute(
                snapshots: allSnapshots,
                trackingStartDate: trackingStartDate,
                period: .all,
                clock: clock
            ).currentStreak
            milestoneDismissTask?.cancel()
            celebratedMilestone = nil
            HapticFeedback.warning()
            showToast(text: localization.string("msg.cancel_success"), tone: .success)
        } catch let error as DailyError {
            handleDomainError(error) { [weak self] in
                self?.confirmCancelCheckIn()
            }
        } catch {
            HapticFeedback.error()
            showToast(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry")
            ) { [weak self] in
                self?.confirmCancelCheckIn()
            }
        }
    }

    func dismissToast() {
        toastDismissTask?.cancel()
        toast = nil
    }

    private func handleDomainError(_ error: DailyError, retryAction: @escaping () -> Void) {
        HapticFeedback.error()
        switch error {
        case .dateChanged:
            // AC10: Do not write to stale date; notify user and refresh Today to the new dateKey
            refreshForCurrentDate()
            showToast(text: localization.string("msg.date_changed"), tone: .warning)
        case .persistenceFailed:
            showToast(
                text: localization.string("msg.save_error"),
                tone: .error,
                retryTitle: localization.string("note.retry"),
                onRetry: retryAction
            )
        default:
            showToast(text: localization.string(error.messageKey), tone: .warning)
        }
    }

    private func triggerMilestoneCelebration(_ milestone: Int) {
        milestoneDismissTask?.cancel()
        celebratedMilestone = milestone
        milestoneCelebrationTrigger += 1
        milestoneDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self?.celebratedMilestone = nil
        }
    }

    private func showToast(
        text: String,
        tone: ToastMessage.Tone,
        retryTitle: String? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        toastDismissTask?.cancel()
        toast = ToastMessage(text: text, tone: tone, retryTitle: retryTitle, onRetry: onRetry)
        if onRetry == nil {
            toastDismissTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 2_800_000_000)
                guard !Task.isCancelled else { return }
                self?.toast = nil
            }
        }
    }
}
