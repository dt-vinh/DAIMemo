import SwiftUI

/// Full-screen biometric authentication gate and multitasking privacy shield.
/// Covers all tabs, notes, and deep-link destinations until Face ID / Touch ID / device passcode succeeds.
struct BiometricLockView: View {
    let authService: BiometricAuthService
    let localization: LocalizationService
    let isPrivacyShieldOnly: Bool
    let onRequestUnlock: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var biometricLabel: String {
        localization.string(authService.biometricKind.localizationKey)
    }

    var body: some View {
        ZStack {
            DailyColors.background
                .ignoresSafeArea()

            VStack(spacing: DailySpacing.lg) {
                Spacer()

                VStack(spacing: DailySpacing.md) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(DailyColors.primarySoft)
                            .frame(width: 84, height: 84)

                        Image(systemName: authService.biometricKind.systemImageName)
                            .font(.system(size: 36, weight: .medium))
                            .foregroundStyle(DailyColors.primary)
                            .accessibilityHidden(true)
                    }

                    Text(localization.string("security.locked_title"))
                        .font(DailyTypography.title)
                        .foregroundStyle(DailyColors.textPrimary)
                        .multilineTextAlignment(.center)

                    Text(localization.string("security.locked_subtitle", biometricLabel))
                        .font(DailyTypography.subheadline)
                        .foregroundStyle(DailyColors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, DailySpacing.md)
                }

                if !isPrivacyShieldOnly {
                    if let errorKey = authService.lastErrorKey {
                        Text(localization.string(errorKey))
                            .font(DailyTypography.footnote.weight(.medium))
                            .foregroundStyle(DailyColors.destructive)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, DailySpacing.md)
                            .accessibilityIdentifier("biometric_lock_error")
                    }

                    PrimaryActionButton(
                        title: authService.isAuthenticating
                            ? localization.string("security.unlocking")
                            : localization.string("security.unlock_cta", biometricLabel),
                        systemImage: authService.biometricKind.systemImageName,
                        role: .primary,
                        isLoading: authService.isAuthenticating,
                        action: onRequestUnlock
                    )
                    .padding(.horizontal, DailySpacing.screenHorizontal)
                    .padding(.top, DailySpacing.xs)
                    .accessibilityIdentifier("biometric_unlock_button")
                }

                Spacer()
            }
            .padding(.horizontal, DailySpacing.screenHorizontal)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: authService.lastErrorKey)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("biometric_lock_screen")
    }
}

#Preview("Biometric Lock Screen") {
    let container = AppContainer.preview
    BiometricLockView(
        authService: container.biometricAuth,
        localization: container.localization,
        isPrivacyShieldOnly: false,
        onRequestUnlock: {}
    )
}
