import Foundation

/// Locale-aware formatting honoring PRD §4.2 (VI default: dd/MM/yyyy, 24h) and BR-09 / AC22 (original timezone display).
enum DailyDateFormatter {
    static func formattedShortDate(dateKey: String, language: AppLanguage) -> String {
        guard let comps = DateKeyService.components(from: dateKey),
              let year = comps.year,
              let month = comps.month,
              let day = comps.day
        else {
            return dateKey
        }
        switch language {
        case .vi:
            return String(format: "%02d/%02d/%04d", day, month, year)
        case .en:
            guard let date = DateKeyService.date(from: dateKey, timeZone: TimeZone(secondsFromGMT: 0)!) else {
                return dateKey
            }
            let formatter = DateFormatter()
            formatter.calendar = DateKeyService.gregorianCalendar(timeZone: TimeZone(secondsFromGMT: 0)!)
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.locale = language.locale
            formatter.dateFormat = "MMM d, yyyy"
            return formatter.string(from: date)
        }
    }

    static func formattedWeekday(dateKey: String, language: AppLanguage) -> String {
        let utc = TimeZone(secondsFromGMT: 0)!
        guard let date = DateKeyService.date(from: dateKey, timeZone: utc) else {
            return ""
        }
        let formatter = DateFormatter()
        formatter.calendar = DateKeyService.gregorianCalendar(timeZone: utc)
        formatter.timeZone = utc
        formatter.locale = language.locale
        formatter.dateFormat = "EEEE"
        return formatter.string(from: date).capitalized(with: language.locale)
    }

    static func formattedHeaderDate(dateKey: String, language: AppLanguage) -> String {
        let weekday = formattedWeekday(dateKey: dateKey, language: language)
        let shortDate = formattedShortDate(dateKey: dateKey, language: language)
        return "\(weekday), \(shortDate)"
    }

    static func formattedMonthYear(year: Int, month: Int, language: AppLanguage) -> String {
        switch language {
        case .vi:
            return "Tháng \(month), \(year)"
        case .en:
            let utc = TimeZone(secondsFromGMT: 0)!
            let calendar = DateKeyService.gregorianCalendar(timeZone: utc)
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else {
                return "\(month)/\(year)"
            }
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = utc
            formatter.locale = language.locale
            formatter.dateFormat = "MMMM yyyy"
            return formatter.string(from: date)
        }
    }

    /// Formats check-in timestamp using the ORIGINAL checkInTimeZone (PRD §12.3, AC22).
    static func formattedTime(
        _ date: Date,
        timeZoneIdentifier: String? = nil,
        fallbackTimeZone: TimeZone = .autoupdatingCurrent,
        language: AppLanguage
    ) -> String {
        let tz = timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? fallbackTimeZone
        let formatter = DateFormatter()
        formatter.calendar = DateKeyService.gregorianCalendar(timeZone: tz)
        formatter.timeZone = tz
        formatter.locale = language.locale
        formatter.dateFormat = language == .vi ? "HH:mm" : "HH:mm"
        return formatter.string(from: date)
    }

    static func weekdaySymbolsMondayFirst(language: AppLanguage) -> [String] {
        switch language {
        case .vi:
            return ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
        case .en:
            return ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        }
    }

    static func greetingKey(for date: Date, timeZone: TimeZone) -> String {
        let calendar = DateKeyService.gregorianCalendar(timeZone: timeZone)
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 5..<12: return "greeting.morning"
        case 12..<18: return "greeting.afternoon"
        default: return "greeting.evening"
        }
    }
}
