import SwiftUI

/// Compact animated streak counter pill for Screen S01 (Today) with a subtle radial pulse
/// on check-in increments and an elevated golden-emerald milestone pulse when reaching milestone days.
struct StreakCounterView: View {
    let streak: Int
    let isCheckedInToday: Bool
    let pulseTrigger: Int
    let milestoneTrigger: Int
    let celebratedMilestone: Int?
    let localization: LocalizationService

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false
    @State private var ringScale: CGFloat = 1.0
    @State private var ringOpacity: Double = 0.0
    @State private var isMilestonePulse = false

    private var unitLabel: String {
        if localization.language == .en && streak == 1 {
            return localization.string("today.streak_day_singular")
        }
        return localization.string("today.streak_days")
    }

    private var isActiveStreak: Bool {
        streak > 0
    }

    private var accentColor: Color {
        isMilestonePulse ? DailyColors.noteAccent : DailyColors.primary
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: isActiveStreak ? "flame.fill" : "flame")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(
                        isActiveStreak
                            ? (isCheckedInToday ? DailyColors.noteAccent : DailyColors.primary)
                            : DailyColors.textSecondary
                    )
                    .symbolEffect(.bounce, value: pulseTrigger)
                    .accessibilityHidden(true)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(streak)")
                        .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(
                            isCheckedInToday && isActiveStreak
                                ? DailyColors.primary
                                : DailyColors.textPrimary
                        )
                        .contentTransition(.numericText(value: Double(streak)))

                    Text(unitLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DailyColors.textSecondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                Capsule(style: .continuous)
                    .fill(
                        isCheckedInToday && isActiveStreak
                            ? DailyColors.primarySoft
                            : DailyColors.cardBackground
                    )
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                isMilestonePulse
                                    ? DailyColors.noteAccent.opacity(0.65)
                                    : (isCheckedInToday && isActiveStreak
                                        ? DailyColors.primary.opacity(0.28)
                                        : DailyColors.separator),
                                lineWidth: isMilestonePulse ? 1.5 : 1
                            )
                    }
            }
            .overlay {
                if !reduceMotion {
                    Capsule(style: .continuous)
                        .stroke(accentColor.opacity(ringOpacity), lineWidth: isMilestonePulse ? 2.5 : 1.75)
                        .scaleEffect(ringScale)
                        .allowsHitTesting(false)
                }
            }
            .scaleEffect(isPulsing && !reduceMotion ? (isMilestonePulse ? 1.09 : 1.05) : 1.0)
            .shadow(
                color: isMilestonePulse && !reduceMotion
                    ? DailyColors.primary.opacity(0.18)
                    : .clear,
                radius: 10,
                y: 2
            )

            if let milestone = celebratedMilestone {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .semibold))
                    Text(localization.string("today.milestone_badge", milestone))
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(DailyColors.noteAccent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(DailyColors.noteSoft, in: Capsule(style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
                .accessibilityIdentifier("today_milestone_badge")
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.72), value: streak)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.28), value: celebratedMilestone)
        .onChange(of: pulseTrigger) { _, newValue in
            guard newValue > 0 else { return }
            triggerPulse(milestone: false)
        }
        .onChange(of: milestoneTrigger) { _, newValue in
            guard newValue > 0 else { return }
            triggerPulse(milestone: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(localization.string("a11y.streak_counter", streak, unitLabel))
        .accessibilityIdentifier("today_streak_counter")
    }

    private func triggerPulse(milestone: Bool) {
        isMilestonePulse = milestone
        guard !reduceMotion else { return }

        ringScale = 1.0
        ringOpacity = milestone ? 0.65 : 0.45

        withAnimation(.spring(response: 0.26, dampingFraction: 0.52)) {
            isPulsing = true
        }
        withAnimation(.easeOut(duration: milestone ? 0.85 : 0.62)) {
            ringScale = milestone ? 1.38 : 1.24
            ringOpacity = 0.0
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 240_000_000)
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                isPulsing = false
            }
            if milestone {
                try? await Task.sleep(nanoseconds: 1_900_000_000)
                withAnimation(.easeOut(duration: 0.35)) {
                    isMilestonePulse = false
                }
            }
        }
    }
}

#Preview("Streak Counter") {
    VStack(spacing: 16) {
        StreakCounterView(
            streak: 0,
            isCheckedInToday: false,
            pulseTrigger: 0,
            milestoneTrigger: 0,
            celebratedMilestone: nil,
            localization: LocalizationService(language: .vi)
        )
        StreakCounterView(
            streak: 7,
            isCheckedInToday: true,
            pulseTrigger: 1,
            milestoneTrigger: 1,
            celebratedMilestone: 7,
            localization: LocalizationService(language: .vi)
        )
    }
    .padding()
    .background(DailyColors.background)
}
