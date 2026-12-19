import Foundation
import Observation

enum StatisticsPeriodSegment: String, CaseIterable, Identifiable {
    case month
    case year
    case all

    var id: String { rawValue }
}

@Observable
@MainActor
final class StatisticsViewModel {
    private let repository: DailyRepositoryProtocol
    private let clock: ClockProviding
    private let localization: LocalizationService

    var selectedSegment: StatisticsPeriodSegment = .month {
        didSet { reload() }
    }
    private(set) var selectedYear: Int
    private(set) var selectedMonth: Int
    private(set) var todayKey: String
    private(set) var stats: StatisticsSnapshot = StatisticsSnapshot(
        requiredDays: 0,
        checkedInDays: 0,
        missedDays: 0,
        ratePercent: nil,
        currentStreak: 0,
        longestStreak: 0,
        daysWithNotes: 0
    )

    init(
        repository: DailyRepositoryProtocol,
        clock: ClockProviding,
        localization: LocalizationService
    ) {
        self.repository = repository
        self.clock = clock
        self.localization = localization

        let today = DateKeyService.todayKey(clock: clock)
        self.todayKey = today
        let comps = DateKeyService.components(from: today)
        self.selectedYear = comps?.year ?? 2026
        self.selectedMonth = comps?.month ?? 12
        reload()
    }

    var activePeriod: StatisticsPeriod {
        switch selectedSegment {
        case .month:
            return .month(year: selectedYear, month: selectedMonth)
        case .year:
            return .year(year: selectedYear)
        case .all:
            return .all
        }
    }

    var periodTitle: String {
        switch selectedSegment {
        case .month:
            return DailyDateFormatter.formattedMonthYear(
                year: selectedYear,
                month: selectedMonth,
                language: localization.language
            )
        case .year:
            return "\(selectedYear)"
        case .all:
            return localization.string("stats.all_time_label")
        }
    }

    var canNavigateForward: Bool {
        guard let comps = DateKeyService.components(from: todayKey),
              let todayYear = comps.year,
              let todayMonth = comps.month
        else { return false }

        switch selectedSegment {
        case .month:
            return selectedYear < todayYear || (selectedYear == todayYear && selectedMonth < todayMonth)
        case .year:
            return selectedYear < todayYear
        case .all:
            return false
        }
    }

    func navigatePeriod(delta: Int) {
        switch selectedSegment {
        case .month:
            var m = selectedMonth + delta
            var y = selectedYear
            while m > 12 { m -= 12; y += 1 }
            while m < 1 { m += 12; y -= 1 }
            selectedYear = y
            selectedMonth = m
            reload()
        case .year:
            selectedYear += delta
            reload()
        case .all:
            break
        }
    }

    func reload() {
        todayKey = DateKeyService.todayKey(clock: clock)
        do {
            let settings = try repository.loadOrInitializeSettings(clock: clock)
            let snapshots = try repository.allSnapshots()
            stats = StatisticsService.compute(
                snapshots: snapshots,
                trackingStartDate: settings.trackingStartDate,
                period: activePeriod,
                clock: clock
            )
        } catch {
            // Keep prior committed snapshot on transient read failure
        }
    }
}
