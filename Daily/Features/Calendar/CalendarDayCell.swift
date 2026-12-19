import SwiftUI

/// Accessible monthly calendar day cell conveying check-in (checkmark + green tint) and note (amber dot)
/// without relying solely on color (PRD §4.1, §6, AC27).
struct CalendarDayCell: View {
    let dateKey: String
    let isToday: Bool
    let isSelected: Bool
    let isFuture: Bool
    let isCheckedIn: Bool
    let hasCommittedNote: Bool
    let localization: LocalizationService
    let action: () -> Void

    private var dayNumberText: String {
        guard let day = DateKeyService.components(from: dateKey)?.day else { return "" }
        return "\(day)"
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack(alignment: .topTrailing) {
                    Text(dayNumberText)
                        .font(.callout.weight(isToday || isSelected ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(dayForegroundColor)
                        .frame(width: 34, height: 34)
                        .background(dayBackground)
                        .overlay(dayBorder)
                        .clipShape(Circle())

                    if isCheckedIn {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(isSelected ? DailyColors.primary : .white)
                            .frame(width: 14, height: 14)
                            .background(isSelected ? Color.white : DailyColors.primary)
                            .clipShape(Circle())
                            .offset(x: 3, y: -2)
                            .accessibilityHidden(true)
                    }
                }

                // Independent note indicator (never shown for drafts — only official committed notes per AC15)
                Circle()
                    .fill(hasCommittedNote ? DailyColors.noteAccent : Color.clear)
                    .frame(width: 5, height: 5)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: DailySpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("calendar_day_\(dateKey)")
    }

    private var dayForegroundColor: Color {
        if isSelected {
            return .white
        }
        if isFuture {
            return DailyColors.textSecondary.opacity(0.55)
        }
        if isCheckedIn || isToday {
            return DailyColors.primary
        }
        return DailyColors.textPrimary
    }

    @ViewBuilder
    private var dayBackground: some View {
        if isSelected {
            DailyColors.primary
        } else if isCheckedIn {
            DailyColors.primarySoft
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var dayBorder: some View {
        if isToday && !isSelected {
            Circle()
                .strokeBorder(DailyColors.primary, lineWidth: 1.5)
        }
    }

    private var accessibilityDescription: String {
        let formattedDate = DailyDateFormatter.formattedHeaderDate(
            dateKey: dateKey,
            language: localization.language
        )
        let checkInLabel = isCheckedIn
            ? localization.string("a11y.day_checked_in")
            : localization.string("a11y.day_not_checked_in")
        let noteLabel = hasCommittedNote
            ? localization.string("a11y.day_has_note")
            : localization.string("a11y.day_no_note")
        return "\(formattedDate), \(checkInLabel), \(noteLabel)"
    }
}
