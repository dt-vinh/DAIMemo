import Foundation
import WidgetKit

struct DailyCheckInEntry: TimelineEntry {
    let date: Date
    let snapshot: DailyWidgetSnapshot
}

/// Provides current check-in status & streak entries and schedules an automatic refresh right at local midnight.
struct DailyCheckInTimelineProvider: TimelineProvider {
    private let store: WidgetSnapshotStore

    init(store: WidgetSnapshotStore = WidgetSnapshotStore()) {
        self.store = store
    }

    func placeholder(in context: Context) -> DailyCheckInEntry {
        DailyCheckInEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyCheckInEntry) -> Void) {
        let now = Date()
        if context.isPreview {
            completion(DailyCheckInEntry(date: now, snapshot: .placeholder))
            return
        }
        let resolved = loadResolvedSnapshot(for: now)
        completion(DailyCheckInEntry(date: now, snapshot: resolved))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyCheckInEntry>) -> Void) {
        let now = Date()
        let timeZone = TimeZone.current
        let base = store.load() ?? .empty(for: now, timeZone: timeZone)

        let currentEntry = DailyCheckInEntry(
            date: now,
            snapshot: base.resolved(for: now, timeZone: timeZone)
        )

        // Schedule a rollover entry right at the next local midnight (00:00) so the widget
        // immediately reflects the new day's pending status without requiring an app launch.
        let nextMidnight = DailyWidgetSnapshot.nextMidnight(after: now, timeZone: timeZone)
        let midnightEntry = DailyCheckInEntry(
            date: nextMidnight,
            snapshot: base.resolved(for: nextMidnight, timeZone: timeZone)
        )

        let timeline = Timeline(
            entries: [currentEntry, midnightEntry],
            policy: .after(nextMidnight)
        )
        completion(timeline)
    }

    private func loadResolvedSnapshot(for date: Date) -> DailyWidgetSnapshot {
        let timeZone = TimeZone.current
        guard let stored = store.load() else {
            return .empty(for: date, timeZone: timeZone)
        }
        return stored.resolved(for: date, timeZone: timeZone)
    }
}
