import SwiftUI

/// Shown when SwiftData fails to open on launch (PRD §3.2, MSG-09). Never wipes data or opens a fake empty store.
struct StoreErrorView: View {
    let localization: LocalizationService
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: DailySpacing.section) {
            Spacer()

            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 52, weight: .regular))
                .foregroundStyle(DailyColors.destructive)
                .accessibilityHidden(true)

            VStack(spacing: DailySpacing.sm) {
                Text(localization.string("msg.store_init_error"))
                    .font(DailyTypography.title)
                    .foregroundStyle(DailyColors.textPrimary)
                    .multilineTextAlignment(.center)

                Text(localization.string("msg.store_init_subtitle"))
                    .font(DailyTypography.body)
                    .foregroundStyle(DailyColors.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, DailySpacing.screenHorizontal)

            PrimaryActionButton(
                title: localization.string("note.retry"),
                systemImage: "arrow.clockwise",
                role: .primary,
                action: onRetry
            )
            .padding(.horizontal, DailySpacing.screenHorizontal)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DailyColors.background.ignoresSafeArea())
    }
}

#Preview {
    StoreErrorView(localization: LocalizationService(language: .vi), onRetry: {})
}
