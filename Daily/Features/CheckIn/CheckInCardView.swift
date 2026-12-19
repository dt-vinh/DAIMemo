import SwiftUI

/// Modular Check-in card matching PRD S01 wireframes (A: Unchecked, B: Checked) and reusable on Daily Detail for today.
struct CheckInCardView: View {
    let checkInState: DayCheckInState
    let isSaving: Bool
    let localization: LocalizationService
    let onCheckIn: () -> Void
    let onRequestCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: DailySpacing.md) {
            statusHeader
                .frame(maxWidth: .infinity)
                .padding(.top, DailySpacing.xs)

            actionArea
        }
        .dailyCard(padding: 20)
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.8), value: checkInState)
    }

    @ViewBuilder
    private var statusHeader: some View {
        switch checkInState {
        case .pendingToday:
            VStack(spacing: 8) {
                Image(systemName: "minus.circle")
                    .font(.system(size: 40, weight: .regular))
                    .foregroundStyle(DailyColors.primary)
                    .accessibilityHidden(true)

                Text(localization.string("today.not_checked_in"))
                    .font(DailyTypography.title)
                    .foregroundStyle(DailyColors.textPrimary)

                Text(localization.string("today.not_checked_in_subtitle"))
                    .font(DailyTypography.subheadline)
                    .foregroundStyle(DailyColors.textSecondary)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96)))

        case let .checkedIn(at, tzId):
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 42, weight: .medium))
                    .foregroundStyle(DailyColors.primary)
                    .symbolEffect(.bounce, value: at)
                    .accessibilityHidden(true)

                Text(localization.string("today.checked_in"))
                    .font(DailyTypography.title)
                    .foregroundStyle(DailyColors.primary)

                let formattedTime = DailyDateFormatter.formattedTime(
                    at,
                    timeZoneIdentifier: tzId,
                    language: localization.language
                )
                Text(localization.string("today.checked_in_at", formattedTime))
                    .font(DailyTypography.subheadline.monospacedDigit())
                    .foregroundStyle(DailyColors.textSecondary)
                    .contentTransition(.numericText())
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96)))

        case .clockBeforeTrackingStart:
            VStack(spacing: 8) {
                Image(systemName: "clock.badge.exclamationmark")
                    .font(.system(size: 38, weight: .regular))
                    .foregroundStyle(DailyColors.noteAccent)
                    .accessibilityHidden(true)

                Text(localization.string("today.clock_locked_title"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(localization.string("today.clock_locked_subtitle"))
                    .font(DailyTypography.footnote)
                    .foregroundStyle(DailyColors.textSecondary)
                    .multilineTextAlignment(.center)
            }

        case .missed:
            VStack(spacing: 6) {
                Image(systemName: "xmark.circle")
                    .font(.system(size: 36))
                    .foregroundStyle(DailyColors.textSecondary)
                Text(localization.string("detail.status_missed"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)
            }

        case .beforeTracking:
            VStack(spacing: 6) {
                Image(systemName: "circle.dashed")
                    .font(.system(size: 36))
                    .foregroundStyle(DailyColors.textSecondary)
                Text(localization.string("detail.status_before_tracking"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)
            }

        case .future:
            VStack(spacing: 6) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 36))
                    .foregroundStyle(DailyColors.textSecondary)
                Text(localization.string("detail.status_future"))
                    .font(DailyTypography.headline)
                    .foregroundStyle(DailyColors.textPrimary)
            }
        }
    }

    @ViewBuilder
    private var actionArea: some View {
        switch checkInState {
        case .pendingToday:
            PrimaryActionButton(
                title: isSaving
                    ? localization.string("today.checking_in")
                    : localization.string("today.checkin_cta"),
                systemImage: "checkmark.circle.fill",
                role: .primary,
                isLoading: isSaving,
                action: onCheckIn
            )
            .accessibilityIdentifier("today_checkin_button")

        case .checkedIn:
            PrimaryActionButton(
                title: localization.string("today.cancel_checkin"),
                role: .secondary,
                isLoading: isSaving,
                action: onRequestCancel
            )
            .accessibilityIdentifier("today_cancel_checkin_button")

        case .clockBeforeTrackingStart:
            PrimaryActionButton(
                title: localization.string("today.checkin_cta"),
                role: .primary,
                isDisabled: true,
                action: {}
            )

        case .missed, .beforeTracking, .future:
            EmptyView()
        }
    }
}

#Preview("Unchecked & Checked") {
    VStack(spacing: 20) {
        CheckInCardView(
            checkInState: .pendingToday,
            isSaving: false,
            localization: LocalizationService(language: .vi),
            onCheckIn: {},
            onRequestCancel: {}
        )
        CheckInCardView(
            checkInState: .checkedIn(at: Date(), timeZoneIdentifier: TimeZone.current.identifier),
            isSaving: false,
            localization: LocalizationService(language: .vi),
            onCheckIn: {},
            onRequestCancel: {}
        )
    }
    .padding()
    .background(DailyColors.background)
}
