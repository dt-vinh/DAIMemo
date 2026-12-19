import Foundation

/// Shared constants for the Daily main app and DailyWidgets extension App Group bridge.
enum DailyWidgetConstants {
    static let appGroupIdentifier = "group.com.dailyapp.Daily"
    static let snapshotStorageKey = "daily.widget.snapshot.v1"
    static let widgetKind = "DailyCheckInWidget"
    static let deepLinkURL = URL(string: "daily://today")!
}

/// Compact day marker rendered inside the Medium Home Screen widget (zero private note data).
struct WidgetDayDot: Codable, Equatable, Hashable, Sendable {
    let dateKey: String
    let isCheckedIn: Bool
    let isToday: Bool
}

/// Privacy-safe check-in summary shared between the main Daily app and DailyWidgets.
/// Intentionally excludes all note titles, note bodies, and drafts (PRD NFR-02).
struct DailyWidgetSnapshot: Codable, Equatable, Sendable {
    let todayDateKey: String
    let isCheckedInToday: Bool
    let todayCheckInTimeText: String?
    let currentStreak: Int
    let longestStreak: Int
    let recentSevenDays: [WidgetDayDot]
    let languageCode: String
    let updatedAt: Date

    /// Placeholder snapshot used in the iOS Widget Gallery and initial skeleton renders.
    static var placeholder: DailyWidgetSnapshot {
        let baseDate = Date()
        let todayKey = Self.gregorianDateKey(for: baseDate, timeZone: .current)
        let dots: [WidgetDayDot] = (-6...0).map { offset in
            let key = Self.addingDays(offset, to: todayKey) ?? todayKey
            return WidgetDayDot(
                dateKey: key,
                isCheckedIn: true,
                isToday: offset == 0
            )
        }
        return DailyWidgetSnapshot(
            todayDateKey: todayKey,
            isCheckedInToday: true,
            todayCheckInTimeText: "08:15",
            currentStreak: 7,
            longestStreak: 7,
            recentSevenDays: dots,
            languageCode: "vi",
            updatedAt: baseDate
        )
    }

    /// Empty default snapshot when the user has not yet checked in or launched the main app.
    static func empty(for date: Date = Date(), timeZone: TimeZone = .current) -> DailyWidgetSnapshot {
        let todayKey = Self.gregorianDateKey(for: date, timeZone: timeZone)
        let dots: [WidgetDayDot] = (-6...0).map { offset in
            let key = Self.addingDays(offset, to: todayKey) ?? todayKey
            return WidgetDayDot(
                dateKey: key,
                isCheckedIn: false,
                isToday: offset == 0
            )
        }
        return DailyWidgetSnapshot(
            todayDateKey: todayKey,
            isCheckedInToday: false,
            todayCheckInTimeText: nil,
            currentStreak: 0,
            longestStreak: 0,
            recentSevenDays: dots,
            languageCode: "vi",
            updatedAt: date
        )
    }

    /// Projects a previously written snapshot forward across midnight boundaries (PRD §13.1).
    /// - Same day (gap == 0): returns snapshot as written.
    /// - Next day (gap == 1): today becomes pending; yesterday's streak stays alive only if yesterday was checked in.
    /// - 2+ days later (gap >= 2): today is pending and current streak resets to 0.
    func resolved(for currentDate: Date, timeZone: TimeZone = .current) -> DailyWidgetSnapshot {
        let activeTodayKey = Self.gregorianDateKey(for: currentDate, timeZone: timeZone)
        let dayGap = Self.calendarDayDistance(from: todayDateKey, to: activeTodayKey)

        guard dayGap > 0 else {
            return self
        }

        let projectedStreak: Int
        if dayGap == 1 {
            projectedStreak = isCheckedInToday ? currentStreak : 0
        } else {
            projectedStreak = 0
        }

        let checkedLookup = Dictionary(
            uniqueKeysWithValues: recentSevenDays.map { ($0.dateKey, $0.isCheckedIn) }
        )

        let rolledDots: [WidgetDayDot] = (-6...0).map { offset in
            let key = Self.addingDays(offset, to: activeTodayKey) ?? activeTodayKey
            let checked = (offset < 0) ? (checkedLookup[key] ?? false) : false
            return WidgetDayDot(
                dateKey: key,
                isCheckedIn: checked,
                isToday: offset == 0
            )
        }

        return DailyWidgetSnapshot(
            todayDateKey: activeTodayKey,
            isCheckedInToday: false,
            todayCheckInTimeText: nil,
            currentStreak: projectedStreak,
            longestStreak: longestStreak,
            recentSevenDays: rolledDots,
            languageCode: languageCode,
            updatedAt: updatedAt
        )
    }

    /// Computes the next local midnight Date so WidgetKit refreshes right at 00:00.
    static func nextMidnight(after date: Date, timeZone: TimeZone = .current) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfToday = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: 1, to: startOfToday)
            ?? date.addingTimeInterval(3600)
    }

    // MARK: - Self-contained DST-safe Gregorian Helpers (No Main-App Dependencies)

    static func gregorianDateKey(for date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func addingDays(_ delta: Int, to dateKey: String) -> String? {
        guard let base = utcDate(from: dateKey) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        guard let shifted = calendar.date(byAdding: .day, value: delta, to: base) else {
            return nil
        }
        return gregorianDateKey(for: shifted, timeZone: calendar.timeZone)
    }

    static func calendarDayDistance(from startKey: String, to endKey: String) -> Int {
        guard let start = utcDate(from: startKey),
              let end = utcDate(from: endKey) else {
            return 0
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }

    static func utcDate(from dateKey: String) -> Date? {
        let parts = dateKey.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }
}

/// Persists and reads `DailyWidgetSnapshot` through the shared App Group container.
struct WidgetSnapshotStore: Sendable {
    private let suiteName: String
    private let storageKey: String

    init(
        suiteName: String = DailyWidgetConstants.appGroupIdentifier,
        storageKey: String = DailyWidgetConstants.snapshotStorageKey
    ) {
        self.suiteName = suiteName
        self.storageKey = storageKey
    }

    func save(_ snapshot: DailyWidgetSnapshot) {
        guard let defaults = UserDefaults(suiteName: suiteName) else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(snapshot) {
            defaults.set(data, forKey: storageKey)
        }
    }

    func load() -> DailyWidgetSnapshot? {
        guard let defaults = UserDefaults(suiteName: suiteName),
              let data = defaults.data(forKey: storageKey) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(DailyWidgetSnapshot.self, from: data)
    }

    func clear() {
        UserDefaults(suiteName: suiteName)?.removeObject(forKey: storageKey)
    }
}
