import Foundation
@testable import Daily

final class MockClock: ClockProviding, @unchecked Sendable {
    var now: Date
    var timeZone: TimeZone

    init(
        year: Int = 2026,
        month: Int = 12,
        day: Int = 19,
        hour: Int = 8,
        minute: Int = 15,
        timeZoneIdentifier: String = "Asia/Ho_Chi_Minh"
    ) {
        let tz = TimeZone(identifier: timeZoneIdentifier) ?? TimeZone(secondsFromGMT: 7 * 3600)!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz
        self.timeZone = tz
        self.now = calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            second: 0
        )) ?? Date()
    }

    func advance(days: Int = 0, hours: Int = 0, minutes: Int = 0) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var comps = DateComponents()
        comps.day = days
        comps.hour = hours
        comps.minute = minutes
        if let updated = calendar.date(byAdding: comps, to: now) {
            now = updated
        }
    }

    func switchTimeZone(_ identifier: String) {
        if let tz = TimeZone(identifier: identifier) {
            timeZone = tz
        }
    }
}
