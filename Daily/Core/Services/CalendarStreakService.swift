import Foundation

/// Visual layout geometry for a single day cell inside a connected multi-day check-in streak.
struct CalendarDayStreakLayout: Equatable, Sendable {
    let isCheckedIn: Bool
    /// Seamlessly connects to the adjacent cell on the left within the same calendar week row & month.
    let connectLeft: Bool
    /// Seamlessly connects to the adjacent cell on the right within the same calendar week row & month.
    let connectRight: Bool
    /// Streak continues logically from yesterday, which sits on the previous row or previous month/year.
    let continuesFromPrevious: Bool
    /// Streak continues logically into tomorrow, which sits on the next row or next month/year.
    let continuesToNext: Bool
    /// Total consecutive days in the streak run containing this date (0 when not checked in).
    let streakLength: Int

    static let empty = CalendarDayStreakLayout(
        isCheckedIn: false,
        connectLeft: false,
        connectRight: false,
        continuesFromPrevious: false,
        continuesToNext: false,
        streakLength: 0
    )

    var isPartOfMultiDayStreak: Bool {
        isCheckedIn && streakLength >= 2
    }
}

/// Persisted all-time streak metrics displayed prominently above the Calendar grid.
struct CalendarStreakSummary: Equatable, Sendable {
    let currentStreak: Int
    let longestStreak: Int
    let totalCheckedInDays: Int
    let isCheckedInToday: Bool

    static let empty = CalendarStreakSummary(
        currentStreak: 0,
        longestStreak: 0,
        totalCheckedInDays: 0,
        isCheckedInToday: false
    )
}

/// Pure, DST-safe streak calculation & connected calendar-segment geometry engine.
/// Computes directly from persisted check-in snapshots across weeks, months, and years.
enum CalendarStreakService {
    /// Computes current streak, longest streak, and total checked-in days from persisted snapshots.
    /// Does not reset current streak while today is still ongoing (unchecked today falls back to yesterday).
    static func computeSummary(
        snapshots: [DailySnapshot],
        clock: ClockProviding
    ) -> CalendarStreakSummary {
        let timeZone = clock.timeZone
        let todayKey = DateKeyService.todayKey(clock: clock)

        let checkedKeys = Set(
            snapshots
                .filter { $0.isCheckedIn && DateKeyService.compare($0.dateKey, todayKey) != .orderedDescending }
                .map(\.dateKey)
        )

        let isCheckedInToday = checkedKeys.contains(todayKey)

        // Current streak: count backwards from today if checked in; otherwise from yesterday
        // so today still being in progress never prematurely resets the active streak.
        var currentStreak = 0
        var cursor: String? = isCheckedInToday
            ? todayKey
            : DateKeyService.addingDays(-1, to: todayKey, timeZone: timeZone)

        while let key = cursor, checkedKeys.contains(key) {
            currentStreak += 1
            cursor = DateKeyService.addingDays(-1, to: key, timeZone: timeZone)
        }

        // Longest streak across all persisted check-ins (spans weeks, months, and years)
        let sortedKeys = checkedKeys.sorted()
        var longestStreak = 0
        var currentRun = 0
        var previousKey: String?

        for key in sortedKeys {
            if let prev = previousKey,
               DateKeyService.addingDays(1, to: prev, timeZone: timeZone) == key {
                currentRun += 1
            } else {
                currentRun = 1
            }
            if currentRun > longestStreak {
                longestStreak = currentRun
            }
            previousKey = key
        }

        return CalendarStreakSummary(
            currentStreak: currentStreak,
            longestStreak: longestStreak,
            totalCheckedInDays: checkedKeys.count,
            isCheckedInToday: isCheckedInToday
        )
    }

    /// Computes connected streak segment geometry for every visible day in a Monday-first month grid.
    /// Uses the full set of persisted `checkedInKeys` so streaks seamlessly handle week, month, and year crossings.
    static func computeMonthLayouts(
        gridKeys: [String?],
        checkedInKeys: Set<String>,
        timeZone: TimeZone
    ) -> [String: CalendarDayStreakLayout] {
        let streakLengths = computeStreakLengthLookup(
            checkedInKeys: checkedInKeys,
            timeZone: timeZone
        )

        var result: [String: CalendarDayStreakLayout] = [:]

        for (index, maybeKey) in gridKeys.enumerated() {
            guard let dateKey = maybeKey else { continue }
            guard checkedInKeys.contains(dateKey) else {
                result[dateKey] = .empty
                continue
            }

            let columnIndex = index % 7
            let prevDayKey = DateKeyService.addingDays(-1, to: dateKey, timeZone: timeZone)
            let nextDayKey = DateKeyService.addingDays(1, to: dateKey, timeZone: timeZone)

            let hasLogicalPrev = prevDayKey.map { checkedInKeys.contains($0) } ?? false
            let hasLogicalNext = nextDayKey.map { checkedInKeys.contains($0) } ?? false

            let leftNeighborKey = columnIndex > 0 ? gridKeys[index - 1] : nil
            let rightNeighborKey = columnIndex < 6 && (index + 1) < gridKeys.count ? gridKeys[index + 1] : nil

            let connectLeft = hasLogicalPrev && leftNeighborKey != nil && leftNeighborKey == prevDayKey
            let connectRight = hasLogicalNext && rightNeighborKey != nil && rightNeighborKey == nextDayKey

            result[dateKey] = CalendarDayStreakLayout(
                isCheckedIn: true,
                connectLeft: connectLeft,
                connectRight: connectRight,
                continuesFromPrevious: hasLogicalPrev && !connectLeft,
                continuesToNext: hasLogicalNext && !connectRight,
                streakLength: streakLengths[dateKey] ?? 1
            )
        }

        return result
    }

    private static func computeStreakLengthLookup(
        checkedInKeys: Set<String>,
        timeZone: TimeZone
    ) -> [String: Int] {
        let sortedKeys = checkedInKeys.sorted()
        guard !sortedKeys.isEmpty else { return [:] }

        var lookup: [String: Int] = [:]
        var currentRun: [String] = []

        for key in sortedKeys {
            if let last = currentRun.last,
               DateKeyService.addingDays(1, to: last, timeZone: timeZone) == key {
                currentRun.append(key)
            } else {
                for member in currentRun {
                    lookup[member] = currentRun.count
                }
                currentRun = [key]
            }
        }

        for member in currentRun {
            lookup[member] = currentRun.count
        }

        return lookup
    }
}
