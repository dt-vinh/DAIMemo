import SwiftUI

/// Accessible monthly calendar day cell rendering connected rounded green streak bands
/// for consecutive check-ins, clear visual distinction for missed/today/before-tracking/future days,
/// and an independent amber note dot underneath (PRD §4.1, §6, AC15, AC27).
struct CalendarDayCell: View {
    let dateKey: String
    let isToday: Bool
    let isSelected: Bool
    let checkInState: DayCheckInState
    let streakLayout: CalendarDayStreakLayout
    let hasCommittedNote: Bool
    let localization: LocalizationService
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isCheckedIn: Bool {
        streakLayout.isCheckedIn
    }

    private var isFuture: Bool {
        if case .future = checkInState { return true }
        return false
    }

    private var isMissed: Bool {
        if case .missed = checkInState { return true }
        return false
    }

    private var dayNumberText: String {
        guard let day = DateKeyService.components(from: dateKey)?.day else { return "" }
        return "\(day)"
    }

    private var leadingCornerRadius: CGFloat {
        if streakLayout.connectLeft { return 0 }
        if streakLayout.continuesFromPrevious { return 9 }
        return 18
    }

    private var trailingCornerRadius: CGFloat {
        if streakLayout.connectRight { return 0 }
        if streakLayout.continuesToNext { return 9 }
        return 18
    }

    private var leadingInset: CGFloat {
        if streakLayout.connectLeft { return 0 }
        if streakLayout.continuesFromPrevious { return 1 }
        return 4
    }

    private var trailingInset: CGFloat {
        if streakLayout.connectRight { return 0 }
        if streakLayout.continuesToNext { return 1 }
        return 4
    }

    private var streakBandShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            cornerRadii: .init(
                topLeading: leadingCornerRadius,
                bottomLeading: leadingCornerRadius,
                bottomTrailing: trailingCornerRadius,
                topTrailing: trailingCornerRadius
            ),
            style: .continuous
        )
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    // 1. Continuous green streak band (zero horizontal gap across consecutive days)
                    if isCheckedIn {
                        streakBandShape
                            .fill(DailyColors.primary)
                            .frame(height: 36)
                            .padding(.leading, leadingInset)
                            .padding(.trailing, trailingInset)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
                    } else if isToday {
                        Circle()
                            .fill(DailyColors.primarySoft)
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .strokeBorder(DailyColors.primary, lineWidth: 2)
                            )
                    } else if isSelected {
                        Circle()
                            .fill(DailyColors.surfaceElevated)
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .strokeBorder(DailyColors.primary, lineWidth: 1.75)
                            )
                    } else if isMissed {
                        Circle()
                            .strokeBorder(
                                DailyColors.noteAccent.opacity(0.45),
                                style: StrokeStyle(lineWidth: 1.25, dash: [3, 2.5])
                            )
                            .frame(width: 32, height: 32)
                    }

                    // 2. Today & selection rings layered cleanly on top of a checked-in streak band
                    if isCheckedIn && isSelected {
                        Circle()
                            .fill(Color.black.opacity(0.16))
                            .frame(width: 30, height: 30)
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.white, lineWidth: 2)
                            )
                    } else if isCheckedIn && isToday {
                        Circle()
                            .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5)
                            .frame(width: 30, height: 30)
                    } else if !isCheckedIn && isToday && isSelected {
                        Circle()
                            .strokeBorder(DailyColors.primary, lineWidth: 2.5)
                            .frame(width: 34, height: 34)
                    }

                    // 3. Day numeral
                    Text(dayNumberText)
                        .font(.callout.weight(dayFontWeight).monospacedDigit())
                        .foregroundStyle(dayForegroundColor)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 36)

                // 4. Independent note indicator (only official committed notes per AC15)
                Circle()
                    .fill(hasCommittedNote ? DailyColors.noteAccent : Color.clear)
                    .frame(width: 5, height: 5)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: DailySpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(
            reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.78),
            value: streakLayout
        )
        .accessibilityLabel(accessibilityDescription)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("calendar_day_\(dateKey)")
    }

    private var dayFontWeight: Font.Weight {
        if isCheckedIn || isToday || isSelected {
            return .bold
        }
        return .regular
    }

    private var dayForegroundColor: Color {
        if isCheckedIn {
            return .white
        }
        if isFuture {
            return DailyColors.textSecondary.opacity(0.4)
        }
        if isToday {
            return DailyColors.primary
        }
        if isSelected {
            return DailyColors.textPrimary
        }
        if isMissed {
            return DailyColors.textSecondary
        }
        return DailyColors.textPrimary.opacity(0.82)
    }

    private var accessibilityDescription: String {
        let formattedDate = DailyDateFormatter.formattedHeaderDate(
            dateKey: dateKey,
            language: localization.language
        )
        let checkInLabel: String
        if isCheckedIn {
            if streakLayout.isPartOfMultiDayStreak {
                let streakNote = String(
                    format: localization.string("a11y.day_streak_length"),
                    streakLayout.streakLength
                )
                checkInLabel = "\(localization.string("a11y.day_checked_in")), \(streakNote)"
            } else {
                checkInLabel = localization.string("a11y.day_checked_in")
            }
        } else if isMissed {
            checkInLabel = localization.string("detail.status_missed")
        } else if isFuture {
            checkInLabel = localization.string("detail.status_future")
        } else {
            checkInLabel = localization.string("a11y.day_not_checked_in")
        }
        let noteLabel = hasCommittedNote
            ? localization.string("a11y.day_has_note")
            : localization.string("a11y.day_no_note")
        return "\(formattedDate), \(checkInLabel), \(noteLabel)"
    }
}
