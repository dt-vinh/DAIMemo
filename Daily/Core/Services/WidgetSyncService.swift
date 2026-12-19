import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Computes a privacy-safe `DailyWidgetSnapshot` from SwiftData snapshots and pushes it to the
/// shared App Group container so `DailyWidgets` updates immediately after check-in or cancellation.
@MainActor
final class WidgetSyncService {
    private let store: WidgetSnapshotStore

    init(store: WidgetSnapshotStore = WidgetSnapshotStore()) {
        self.store = store
    }

    func sync(
        repository: DailyRepositoryProtocol,
        settings: UserSettingsSnapshot,
        clock: ClockProviding
    ) {
        let snapshots = (try? repository.allSnapshots()) ?? []
        let widgetSnapshot = Self.buildSnapshot(
            snapshots: snapshots,
            settings: settings,
            clock: clock
        )
        store.save(widgetSnapshot)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: DailyWidgetConstants.widgetKind)
        #endif
    }

    /// Pure snapshot builder exposed for deterministic unit testing.
    static func buildSnapshot(
        snapshots: [DailySnapshot],
        settings: UserSettingsSnapshot,
        clock: ClockProviding
    ) -> DailyWidgetSnapshot {
        let todayKey = DateKeyService.todayKey(clock: clock)
        let stats = StatisticsService.compute(
            snapshots: snapshots,
            trackingStartDate: settings.trackingStartDate,
            period: .all,
            clock: clock
        )

        var byKey: [String: DailySnapshot] = [:]
        for item in snapshots {
            byKey[item.dateKey] = item
        }

        let todaySnapshot = byKey[todayKey]
        let isCheckedInToday = todaySnapshot?.isCheckedIn == true
        let todayTimeText: String?
        if isCheckedInToday, let checkInAt = todaySnapshot?.checkInAt {
            todayTimeText = DailyDateFormatter.formattedTime(
                checkInAt,
                timeZoneIdentifier: todaySnapshot?.checkInTimeZone,
                fallbackTimeZone: clock.timeZone,
                language: settings.language
            )
        } else {
            todayTimeText = nil
        }

        let dots: [WidgetDayDot] = (-6...0).map { offset in
            let key = DateKeyService.addingDays(offset, to: todayKey, timeZone: clock.timeZone) ?? todayKey
            return WidgetDayDot(
                dateKey: key,
                isCheckedIn: byKey[key]?.isCheckedIn == true,
                isToday: offset == 0
            )
        }

        return DailyWidgetSnapshot(
            todayDateKey: todayKey,
            isCheckedInToday: isCheckedInToday,
            todayCheckInTimeText: todayTimeText,
            currentStreak: stats.currentStreak,
            longestStreak: stats.longestStreak,
            recentSevenDays: dots,
            languageCode: settings.language.rawValue,
            updatedAt: clock.now
        )
    }
}
