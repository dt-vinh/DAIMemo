import Foundation

/// Period selector for Screen S05 Statistics (PRD §8 & §13.1).
enum StatisticsPeriod: Equatable, Hashable, Sendable {
    case month(year: Int, month: Int)
    case year(year: Int)
    case all
}

/// Computed V1.1 statistics snapshot strictly honoring PRD §13.1 formulas.
struct StatisticsSnapshot: Equatable, Sendable {
    let requiredDays: Int
    let checkedInDays: Int
    let missedDays: Int
    /// Percentage rounded to 1 decimal place, or nil when denominator is 0 ("—").
    let ratePercent: Double?
    /// All-time current streak (independent of selected period filter).
    let currentStreak: Int
    /// All-time longest streak from trackingStartDate through todayKey.
    let longestStreak: Int
    /// Days with valid committed notes in selected period up to todayKey (includes pre-tracking notes; excludes drafts).
    let daysWithNotes: Int

    var formattedRate: String {
        guard let ratePercent else { return "—" }
        if ratePercent.rounded() == ratePercent {
            return "\(Int(ratePercent))%"
        }
        return String(format: "%.1f%%", ratePercent)
    }
}

/// Pure, deterministic V1.1 Statistics engine using DST-safe Gregorian calendar days (PRD §13.1).
struct StatisticsService: Sendable {
    static func compute(
        snapshots: [DailySnapshot],
        trackingStartDate: String,
        period: StatisticsPeriod,
        clock: ClockProviding
    ) -> StatisticsSnapshot {
        let timeZone = clock.timeZone
        let todayKey = DateKeyService.todayKey(clock: clock)

        var snapshotByKey: [String: DailySnapshot] = [:]
        for item in snapshots {
            snapshotByKey[item.dateKey] = item
        }

        // 1. Resolve period start & end dateKeys
        let periodStart: String?
        let periodEnd: String
        switch period {
        case let .month(year, month):
            periodStart = String(format: "%04d-%02d-01", year, month)
            let lastDay = daysInMonth(year: year, month: month)
            periodEnd = String(format: "%04d-%02d-%02d", year, month, lastDay)
        case let .year(year):
            periodStart = String(format: "%04d-01-01", year)
            periodEnd = String(format: "%04d-12-31", year)
        case .all:
            periodStart = nil
            periodEnd = todayKey
        }

        // 2. Intersection of period and [trackingStartDate, todayKey]
        let effectiveStart: String
        if let periodStart {
            effectiveStart = DateKeyService.compare(periodStart, trackingStartDate) == .orderedDescending
                ? periodStart
                : trackingStartDate
        } else {
            effectiveStart = trackingStartDate
        }
        let effectiveEnd = DateKeyService.compare(periodEnd, todayKey) == .orderedAscending
            ? periodEnd
            : todayKey

        var requiredDays = 0
        var checkedInDays = 0
        var missedDays = 0

        if DateKeyService.compare(effectiveStart, effectiveEnd) != .orderedDescending {
            requiredDays = calendarDayDistance(from: effectiveStart, to: effectiveEnd) + 1

            let checkedKeysInRange = Set(
                snapshots
                    .filter {
                        $0.isCheckedIn
                            && DateKeyService.compare($0.dateKey, effectiveStart) != .orderedAscending
                            && DateKeyService.compare($0.dateKey, effectiveEnd) != .orderedDescending
                    }
                    .map(\.dateKey)
            )
            checkedInDays = checkedKeysInRange.count

            // Missed = ended required days (dateKey < todayKey) without check-in.
            // Today unchecked is never counted as missed (PRD §13.1).
            if let yesterdayKey = DateKeyService.addingDays(-1, to: todayKey, timeZone: timeZone) {
                let endedEnd = DateKeyService.compare(effectiveEnd, yesterdayKey) == .orderedAscending
                    ? effectiveEnd
                    : yesterdayKey
                if DateKeyService.compare(effectiveStart, endedEnd) != .orderedDescending {
                    let endedTotal = calendarDayDistance(from: effectiveStart, to: endedEnd) + 1
                    let checkedEnded = checkedKeysInRange.filter {
                        DateKeyService.compare($0, endedEnd) != .orderedDescending
                    }.count
                    missedDays = max(0, endedTotal - checkedEnded)
                }
            }
        }

        let ratePercent: Double?
        if requiredDays > 0 {
            let raw = (Double(checkedInDays) / Double(requiredDays)) * 100.0
            ratePercent = (raw * 10.0).rounded() / 10.0
        } else {
            ratePercent = nil
        }

        // 3. All-time Current Streak (independent of period filter per PRD §8 & §13.1)
        var currentStreak = 0
        if DateKeyService.compare(todayKey, trackingStartDate) != .orderedAscending {
            var cursor: String? = (snapshotByKey[todayKey]?.isCheckedIn == true)
                ? todayKey
                : DateKeyService.addingDays(-1, to: todayKey, timeZone: timeZone)

            while let key = cursor,
                  DateKeyService.compare(key, trackingStartDate) != .orderedAscending,
                  snapshotByKey[key]?.isCheckedIn == true {
                currentStreak += 1
                cursor = DateKeyService.addingDays(-1, to: key, timeZone: timeZone)
            }
        }

        // 4. All-time Longest Streak from trackingStartDate through todayKey
        var longestStreak = 0
        if DateKeyService.compare(todayKey, trackingStartDate) != .orderedAscending {
            let validCheckedKeys = snapshots
                .filter {
                    $0.isCheckedIn
                        && DateKeyService.compare($0.dateKey, trackingStartDate) != .orderedAscending
                        && DateKeyService.compare($0.dateKey, todayKey) != .orderedDescending
                }
                .map(\.dateKey)
                .sorted()

            var run = 0
            var previous: String?
            for key in validCheckedKeys {
                if let prev = previous,
                   DateKeyService.addingDays(1, to: prev, timeZone: timeZone) == key {
                    run += 1
                } else {
                    run = 1
                }
                if run > longestStreak {
                    longestStreak = run
                }
                previous = key
            }
        }

        // 5. Days with valid committed notes in selected period up to todayKey
        // Includes notes before trackingStartDate; strictly excludes incomplete NoteDrafts (PRD §13.1).
        let noteCapEnd = DateKeyService.compare(periodEnd, todayKey) == .orderedAscending
            ? periodEnd
            : todayKey
        let daysWithNotes = snapshots.filter { snap in
            guard snap.hasCommittedNote else { return false }
            if DateKeyService.compare(snap.dateKey, noteCapEnd) == .orderedDescending {
                return false
            }
            if let periodStart, DateKeyService.compare(snap.dateKey, periodStart) == .orderedAscending {
                return false
            }
            return true
        }.count

        return StatisticsSnapshot(
            requiredDays: requiredDays,
            checkedInDays: checkedInDays,
            missedDays: missedDays,
            ratePercent: ratePercent,
            currentStreak: currentStreak,
            longestStreak: longestStreak,
            daysWithNotes: daysWithNotes
        )
    }

    private static func daysInMonth(year: Int, month: Int) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: date)
        else {
            return 30
        }
        return range.count
    }

    private static func calendarDayDistance(from startKey: String, to endKey: String) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let start = DateKeyService.date(from: startKey, timeZone: calendar.timeZone),
              let end = DateKeyService.date(from: endKey, timeZone: calendar.timeZone)
        else {
            return 0
        }
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }
}
