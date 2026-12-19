import Foundation

/// Abstraction over system clock and timezone for deterministic midnight & timezone unit testing (AC08, AC10, AC22, AC26).
protocol ClockProviding: Sendable {
    var now: Date { get }
    var timeZone: TimeZone { get }
}

struct SystemClock: ClockProviding {
    var now: Date { Date() }
    var timeZone: TimeZone { TimeZone.autoupdatingCurrent }
}
