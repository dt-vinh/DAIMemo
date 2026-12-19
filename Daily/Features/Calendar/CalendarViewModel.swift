import Foundation
import Observation

/// ViewModel for S02 Monthly Calendar supporting month navigation, Month/Year picker, Today jump,
/// selection retention on back navigation (AC19), and non-mutating reads (BR-10).
@Observable
@MainActor
final class CalendarViewModel {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    private(set) var todayKey: String
    private(set) var trackingStartDate: String
    private(set) var displayedYear: Int
    private(set) var displayedMonth: Int
    var selectedDateKey: String
    private(set) var monthSnapshots: [String: DailySnapshot] = [:]
    private(set) var checkedInDateKeys: Set<String> = []
    private(set) var streakSummary: CalendarStreakSummary = .empty
    private(set) var monthStreakLayouts: [String: CalendarDayStreakLayout] = [:]
    private(set) var streakPulseToken: Int = 0
    private var lastObservedStreak: Int?

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization

        let today = DateKeyService.todayKey(clock: clock)
        let comps = DateKeyService.components(from: today)
        self.todayKey = today
        self.trackingStartDate = today
        self.displayedYear = comps?.year ?? 2026
        self.displayedMonth = comps?.month ?? 1
        self.selectedDateKey = today
        reload()
    }

    var monthTitle: String {
        DailyDateFormatter.formattedMonthYear(
            year: displayedYear,
            month: displayedMonth,
            language: localization.language
        )
    }

    var gridCells: [String?] {
        DateKeyService.monthGridKeys(
            year: displayedYear,
            month: displayedMonth,
            timeZone: clock.timeZone
        )
    }

    var selectedSnapshot: DailySnapshot {
        monthSnapshots[selectedDateKey] ?? .empty(dateKey: selectedDateKey)
    }

    var selectedCheckInState: DayCheckInState {
        checkInState(for: selectedDateKey)
    }

    func checkInState(for dateKey: String) -> DayCheckInState {
        DateKeyService.resolveCheckInState(
            for: dateKey,
            snapshot: monthSnapshots[dateKey],
            todayKey: todayKey,
            trackingStartDate: trackingStartDate
        )
    }

    func streakLayout(for dateKey: String) -> CalendarDayStreakLayout {
        monthStreakLayouts[dateKey] ?? .empty
    }

    func reload() {
        todayKey = DateKeyService.todayKey(clock: clock)
        do {
            let settings = try repository.loadOrInitializeSettings(clock: clock)
            trackingStartDate = settings.trackingStartDate
            monthSnapshots = try repository.snapshots(forYear: displayedYear, month: displayedMonth)

            // Read all persisted snapshots so streaks continue seamlessly across months & years
            let allSnapshots = try repository.allSnapshots()
            let nextSummary = CalendarStreakService.computeSummary(snapshots: allSnapshots, clock: clock)

            if let previous = lastObservedStreak, nextSummary.currentStreak > previous {
                streakPulseToken += 1
            }
            lastObservedStreak = nextSummary.currentStreak
            streakSummary = nextSummary

            checkedInDateKeys = Set(
                allSnapshots
                    .filter { $0.isCheckedIn && DateKeyService.compare($0.dateKey, todayKey) != .orderedDescending }
                    .map(\.dateKey)
            )

            monthStreakLayouts = CalendarStreakService.computeMonthLayouts(
                gridKeys: gridCells,
                checkedInKeys: checkedInDateKeys,
                timeZone: clock.timeZone
            )
        } catch {
            monthSnapshots = [:]
            checkedInDateKeys = []
            streakSummary = .empty
            monthStreakLayouts = [:]
        }
    }

    func navigateMonth(delta: Int) {
        var nextMonth = displayedMonth + delta
        var nextYear = displayedYear
        while nextMonth > 12 {
            nextMonth -= 12
            nextYear += 1
        }
        while nextMonth < 1 {
            nextMonth += 12
            nextYear -= 1
        }
        setDisplayedMonth(year: nextYear, month: nextMonth)
    }

    func setDisplayedMonth(year: Int, month: Int) {
        displayedYear = year
        displayedMonth = month
        // PRD §6: Keep selected day if still in month, else pick day 1
        selectedDateKey = DateKeyService.resolveSelectedDateAfterMonthChange(
            currentSelectedKey: selectedDateKey,
            targetYear: year,
            targetMonth: month
        )
        reload()
    }

    /// Jumps to current month and selects today without auto-checking in (PRD §6).
    func jumpToToday() {
        todayKey = DateKeyService.todayKey(clock: clock)
        if let comps = DateKeyService.components(from: todayKey),
           let y = comps.year,
           let m = comps.month {
            displayedYear = y
            displayedMonth = m
            selectedDateKey = todayKey
            reload()
        }
    }

    func selectDate(_ dateKey: String) {
        selectedDateKey = dateKey
        HapticFeedback.selection()
    }
}
