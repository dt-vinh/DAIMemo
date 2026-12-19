import Foundation

/// Pure Gregorian calendar-day business key service (PRD §12.3, BR-01, BR-09).
/// Never computes date offsets via 86,400-second division (DST-safe).
struct DateKeyService: Sendable {
    static func gregorianCalendar(timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = 2 // Monday (PRD §4.2)
        return calendar
    }

    static func dateKey(for date: Date, timeZone: TimeZone) -> String {
        let calendar = gregorianCalendar(timeZone: timeZone)
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let year = components.year ?? 1970
        let month = components.month ?? 1
        let day = components.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func todayKey(clock: ClockProviding) -> String {
        dateKey(for: clock.now, timeZone: clock.timeZone)
    }

    static func components(from dateKey: String) -> DateComponents? {
        let parts = dateKey.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]),
              month >= 1, month <= 12,
              day >= 1, day <= 31
        else {
            return nil
        }
        return DateComponents(year: year, month: month, day: day)
    }

    static func date(from dateKey: String, timeZone: TimeZone) -> Date? {
        guard let comps = components(from: dateKey) else { return nil }
        let calendar = gregorianCalendar(timeZone: timeZone)
        return calendar.date(from: comps)
    }

    /// Compares two YYYY-MM-DD keys lexicographically (valid for 4-digit Gregorian years).
    static func compare(_ lhs: String, _ rhs: String) -> ComparisonResult {
        if lhs < rhs { return .orderedAscending }
        if lhs > rhs { return .orderedDescending }
        return .orderedSame
    }

    static func isFuture(_ dateKey: String, relativeTo todayKey: String) -> Bool {
        compare(dateKey, todayKey) == .orderedDescending
    }

    static func isPast(_ dateKey: String, relativeTo todayKey: String) -> Bool {
        compare(dateKey, todayKey) == .orderedAscending
    }

    static func isToday(_ dateKey: String, relativeTo todayKey: String) -> Bool {
        compare(dateKey, todayKey) == .orderedSame
    }

    static func addingDays(_ days: Int, to dateKey: String, timeZone: TimeZone) -> String? {
        guard let base = date(from: dateKey, timeZone: timeZone) else { return nil }
        let calendar = gregorianCalendar(timeZone: timeZone)
        guard let next = calendar.date(byAdding: .day, value: days, to: base) else { return nil }
        return self.dateKey(for: next, timeZone: timeZone)
    }

    /// Evaluates the semantic check-in status of any dateKey per BR-04 & BR-05.
    static func resolveCheckInState(
        for dateKey: String,
        snapshot: DailySnapshot?,
        todayKey: String,
        trackingStartDate: String
    ) -> DayCheckInState {
        if let snapshot, snapshot.isCheckedIn, let checkInAt = snapshot.checkInAt {
            return .checkedIn(at: checkInAt, timeZoneIdentifier: snapshot.checkInTimeZone)
        }

        if isFuture(dateKey, relativeTo: todayKey) {
            return .future
        }

        if isToday(dateKey, relativeTo: todayKey) {
            // BR-05: If device clock moved before trackingStartDate, lock check-in until date is valid
            if compare(todayKey, trackingStartDate) == .orderedAscending {
                return .clockBeforeTrackingStart
            }
            return .pendingToday
        }

        // Past date without check-in
        if compare(dateKey, trackingStartDate) == .orderedAscending {
            return .beforeTracking
        }
        return .missed
    }

    /// Computes all calendar grid cells (Monday-first) for a given month & year.
    static func monthGridKeys(year: Int, month: Int, timeZone: TimeZone) -> [String?] {
        let calendar = gregorianCalendar(timeZone: timeZone)
        guard let firstOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: firstOfMonth)
        else {
            return []
        }

        // Weekday in Gregorian: 1 = Sunday, 2 = Monday ... 7 = Saturday
        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingBlanks = (firstWeekday + 5) % 7 // Monday = 0, Tuesday = 1 ... Sunday = 6

        var cells: [String?] = Array(repeating: nil, count: leadingBlanks)
        for day in range {
            cells.append(String(format: "%04d-%02d-%02d", year, month, day))
        }
        let trailing = (7 - (cells.count % 7)) % 7
        if trailing > 0 {
            cells.append(contentsOf: Array(repeating: nil, count: trailing))
        }
        return cells
    }

    /// Month navigation rule (PRD §6): keep selected day if it belongs to target month, otherwise pick day 1.
    static func resolveSelectedDateAfterMonthChange(
        currentSelectedKey: String,
        targetYear: Int,
        targetMonth: Int
    ) -> String {
        if let comps = components(from: currentSelectedKey),
           comps.year == targetYear,
           comps.month == targetMonth {
            return currentSelectedKey
        }
        return String(format: "%04d-%02d-01", targetYear, targetMonth)
    }
}
