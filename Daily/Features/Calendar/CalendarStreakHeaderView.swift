import SwiftUI

/// Prominent streak summary header displayed above the Calendar grid.
/// Inspired by Duolingo's streak banner and Apple Health's minimalist metric cards.
struct CalendarStreakHeaderView: View {
    let summary: CalendarStreakSummary
    let pulseToken: Int
    let localization: LocalizationService

    @State private var isPulsing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasActiveStreak: Bool {
        summary.currentStreak > 0
    }

    private var headlineText: String {
        let formatKey = summary.currentStreak == 1
            ? "calendar.streak_headline_singular"
            : "calendar.streak_headline"
        return String(format: localization.string(formatKey), summary.currentStreak)
    }

    private var subtitleText: String {
        if summary.isCheckedInToday {
            return localization.string("calendar.streak_done_today_hint")
        }
        if summary.currentStreak > 0 {
            return String(
                format: localization.string("calendar.streak_ongoing_hint"),
                summary.currentStreak + 1
            )
        }
        return localization.string("calendar.streak_start_hint")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Hero streak headline with flame icon
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            hasActiveStreak
                                ? LinearGradient(
                                    colors: [Color(red: 1.0, green: 0.62, blue: 0.14), Color(red: 0.94, green: 0.35, blue: 0.13)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                : LinearGradient(
                                    colors: [DailyColors.surfaceElevated, DailyColors.surfaceElevated],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                        )
                        .frame(width: 46, height: 46)
                        .shadow(
                            color: hasActiveStreak ? Color.orange.opacity(isPulsing ? 0.45 : 0.22) : .clear,
                            radius: isPulsing ? 12 : 6,
                            y: 2
                        )

                    Image(systemName: "flame.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(hasActiveStreak ? Color.white : DailyColors.textSecondary.opacity(0.65))
                        .scaleEffect(isPulsing ? 1.18 : 1.0)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(headlineText)
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(DailyColors.textPrimary)
                        .contentTransition(.numericText(countsDown: false))
                        .scaleEffect(isPulsing ? 1.03 : 1.0, anchor: .leading)
                        .accessibilityIdentifier("calendar_streak_headline")

                    Text(subtitleText)
                        .font(DailyTypography.footnote)
                        .foregroundStyle(
                            summary.isCheckedInToday
                                ? DailyColors.primary
                                : DailyColors.textSecondary
                        )
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                if summary.isCheckedInToday {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundStyle(DailyColors.primary)
                        .accessibilityHidden(true)
                }
            }

            Divider()
                .overlay(DailyColors.border)

            // 3-column summary metrics: Current Streak, Longest Streak, Total Check-ins
            HStack(spacing: 0) {
                metricColumn(
                    value: summary.currentStreak,
                    label: localization.string("stats.current_streak"),
                    accent: hasActiveStreak ? Color(red: 0.94, green: 0.42, blue: 0.12) : DailyColors.textPrimary,
                    identifier: "calendar_metric_current_streak"
                )

                Divider()
                    .frame(height: 30)
                    .overlay(DailyColors.border)

                metricColumn(
                    value: summary.longestStreak,
                    label: localization.string("stats.longest_streak"),
                    accent: DailyColors.primary,
                    identifier: "calendar_metric_longest_streak"
                )

                Divider()
                    .frame(height: 30)
                    .overlay(DailyColors.border)

                metricColumn(
                    value: summary.totalCheckedInDays,
                    label: localization.string("calendar.streak_total_checkins"),
                    accent: DailyColors.textPrimary,
                    identifier: "calendar_metric_total_checkins"
                )
            }
        }
        .dailyCard(padding: 16)
        .onChange(of: pulseToken) { _, newValue in
            guard newValue > 0, !reduceMotion else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.52)) {
                isPulsing = true
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 420_000_000)
                withAnimation(.easeOut(duration: 0.28)) {
                    isPulsing = false
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private func metricColumn(
        value: Int,
        label: String,
        accent: Color,
        identifier: String
    ) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundStyle(accent)
                .contentTransition(.numericText(countsDown: false))
                .accessibilityIdentifier(identifier)

            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(DailyColors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity)
    }

    private var accessibilitySummary: String {
        "\(headlineText). \(localization.string("stats.longest_streak")): \(summary.longestStreak). \(localization.string("calendar.streak_total_checkins")): \(summary.totalCheckedInDays)."
    }
}
