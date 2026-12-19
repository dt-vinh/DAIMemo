import SwiftUI
import WidgetKit

/// Localized copy helper inside DailyWidgets matching Daily's VI/EN language preference.
private struct WidgetStrings {
    let isEnglish: Bool

    init(languageCode: String) {
        self.isEnglish = languageCode.lowercased().hasPrefix("en")
    }

    var checkedIn: String { isEnglish ? "Checked in" : "Đã điểm danh" }
    var notCheckedIn: String { isEnglish ? "Not checked in" : "Chưa điểm danh" }
    var currentStreakLabel: String { isEnglish ? "Current streak" : "Chuỗi hiện tại" }
    var bestLabel: String { isEnglish ? "Best" : "Kỷ lục" }
    var lastSevenDays: String { isEnglish ? "Last 7 days" : "7 ngày gần nhất" }
    var tapToCheckIn: String { isEnglish ? "Tap to check in" : "Chạm để điểm danh" }

    func daysUnit(for count: Int) -> String {
        if isEnglish {
            return count == 1 ? "day" : "days"
        }
        return "ngày"
    }

    func formattedTodayDate(from dateKey: String) -> String {
        guard let date = DailyWidgetSnapshot.utcDate(from: dateKey) else { return dateKey }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.locale = Locale(identifier: isEnglish ? "en_US" : "vi_VN")
        formatter.dateFormat = isEnglish ? "EEE, MMM d" : "EEE, dd/MM"
        return formatter.string(from: date)
    }

    func weekdayInitial(from dateKey: String) -> String {
        guard let date = DailyWidgetSnapshot.utcDate(from: dateKey) else { return "" }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let weekday = calendar.component(.weekday, from: date) // 1=Sun .. 7=Sat
        if isEnglish {
            return ["", "S", "M", "T", "W", "T", "F", "S"][weekday]
        }
        return ["", "CN", "T2", "T3", "T4", "T5", "T6", "T7"][weekday]
    }
}

/// Emerald & warm neutral palette synchronized with DailyColors.swift.
private enum WidgetPalette {
    static let primary = Color(red: 0.086, green: 0.471, blue: 0.329)        // #167854
    static let primaryDark = Color(red: 0.133, green: 0.627, blue: 0.420)    // #22A06B
    static let primarySoftLight = Color(red: 0.906, green: 0.953, blue: 0.933)
    static let primarySoftDark = Color(red: 0.086, green: 0.220, blue: 0.169)
    static let surfaceLight = Color(red: 0.988, green: 0.992, blue: 0.990)
    static let surfaceDark = Color(red: 0.110, green: 0.118, blue: 0.114)
    static let streakFlame = Color(red: 0.651, green: 0.357, blue: 0.086)    // #A65B16
    static let streakFlameDark = Color(red: 0.878, green: 0.573, blue: 0.263)

    static func accent(for scheme: ColorScheme) -> Color {
        scheme == .dark ? primaryDark : primary
    }

    static func accentSoft(for scheme: ColorScheme) -> Color {
        scheme == .dark ? primarySoftDark : primarySoftLight
    }

    static func flame(for scheme: ColorScheme) -> Color {
        scheme == .dark ? streakFlameDark : streakFlame
    }

    static func background(for scheme: ColorScheme) -> Color {
        scheme == .dark ? surfaceDark : surfaceLight
    }
}

struct DailyCheckInWidgetView: View {
    let entry: DailyCheckInEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    private var snapshot: DailyWidgetSnapshot { entry.snapshot }
    private var strings: WidgetStrings { WidgetStrings(languageCode: snapshot.languageCode) }

    var body: some View {
        Group {
            switch family {
            case .systemMedium:
                mediumView
            case .accessoryRectangular:
                accessoryRectangularView
            default:
                smallView
            }
        }
        .widgetURL(DailyWidgetConstants.deepLinkURL)
        .containerBackground(for: .widget) {
            WidgetPalette.background(for: colorScheme)
        }
    }

    // MARK: - Small Home Screen Widget (2x2)

    private var smallView: some View {
        let accent = WidgetPalette.accent(for: colorScheme)
        let flame = WidgetPalette.flame(for: colorScheme)

        return VStack(alignment: .leading, spacing: 0) {
            // Top bar: App mark + today's check-in glyph
            HStack(alignment: .center) {
                Text("Daily")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 4)

                Image(systemName: snapshot.isCheckedInToday ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(snapshot.isCheckedInToday ? accent : .secondary)
            }

            Spacer(minLength: 6)

            // Center hero: Current streak count
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if snapshot.currentStreak > 0 {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(flame)
                }

                Text("\(snapshot.currentStreak)")
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .minimumScaleFactor(0.75)

                Text(strings.daysUnit(for: snapshot.currentStreak))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Text(strings.currentStreakLabel)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.top, 1)

            Spacer(minLength: 8)

            // Bottom status line
            HStack(spacing: 5) {
                Circle()
                    .fill(snapshot.isCheckedInToday ? accent : Color.secondary.opacity(0.45))
                    .frame(width: 6, height: 6)

                Text(statusSummaryText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(snapshot.isCheckedInToday ? accent : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(snapshot.isCheckedInToday ? WidgetPalette.accentSoft(for: colorScheme) : Color.primary.opacity(0.06))
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    // MARK: - Medium Home Screen Widget (4x2)

    private var mediumView: some View {
        let accent = WidgetPalette.accent(for: colorScheme)
        let flame = WidgetPalette.flame(for: colorScheme)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(strings.formattedTodayDate(from: snapshot.todayDateKey))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 6) {
                        Image(systemName: snapshot.isCheckedInToday ? "checkmark.circle.fill" : "circle.dashed")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(snapshot.isCheckedInToday ? accent : .secondary)

                        Text(statusSummaryText)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(snapshot.isCheckedInToday ? accent : .primary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                // Current streak badge
                VStack(alignment: .trailing, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        if snapshot.currentStreak > 0 {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(flame)
                        }
                        Text("\(snapshot.currentStreak)")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                        Text(strings.daysUnit(for: snapshot.currentStreak))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Text("\(strings.bestLabel): \(snapshot.longestStreak)")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            Divider()
                .opacity(0.45)

            // 7-day rolling check-in strip
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(strings.lastSevenDays)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !snapshot.isCheckedInToday {
                        Text(strings.tapToCheckIn)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(accent)
                    }
                }

                HStack(spacing: 6) {
                    ForEach(snapshot.recentSevenDays, id: \.dateKey) { day in
                        VStack(spacing: 4) {
                            ZStack {
                                if day.isCheckedIn {
                                    Circle()
                                        .fill(accent)
                                        .frame(width: 24, height: 24)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white)
                                } else if day.isToday {
                                    Circle()
                                        .strokeBorder(accent, style: StrokeStyle(lineWidth: 1.75, dash: [3, 2]))
                                        .frame(width: 24, height: 24)
                                } else {
                                    Circle()
                                        .fill(Color.primary.opacity(0.08))
                                        .frame(width: 24, height: 24)
                                }
                            }

                            Text(strings.weekdayInitial(from: day.dateKey))
                                .font(.system(size: 10, weight: day.isToday ? .bold : .medium))
                                .foregroundStyle(day.isToday ? accent : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    // MARK: - Lock Screen Accessory Rectangular Widget

    private var accessoryRectangularView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: snapshot.isCheckedInToday ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.system(size: 12, weight: .semibold))
                Text("Daily")
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(snapshot.currentStreak) \(strings.daysUnit(for: snapshot.currentStreak))")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }

            Text(statusSummaryText)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    // MARK: - Derived Labels

    private var statusSummaryText: String {
        if snapshot.isCheckedInToday {
            if let time = snapshot.todayCheckInTimeText, !time.isEmpty {
                return "\(strings.checkedIn) · \(time)"
            }
            return strings.checkedIn
        }
        return strings.notCheckedIn
    }

    private var accessibilitySummary: String {
        "\(strings.currentStreakLabel): \(snapshot.currentStreak) \(strings.daysUnit(for: snapshot.currentStreak)). \(statusSummaryText)."
    }
}
