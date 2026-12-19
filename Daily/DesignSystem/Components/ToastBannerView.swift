import SwiftUI

struct ToastMessage: Equatable, Identifiable {
    enum Tone {
        case success
        case warning
        case error
    }

    let id = UUID()
    let text: String
    let tone: Tone
    let retryTitle: String?
    let onRetry: (() -> Void)?

    static func == (lhs: ToastMessage, rhs: ToastMessage) -> Bool {
        lhs.id == rhs.id && lhs.text == rhs.text && lhs.tone == rhs.tone
    }
}

/// Non-blocking inline feedback banner matching PRD §4.1 (short toast for success, inline retry on failure).
struct ToastBannerView: View {
    let message: ToastMessage
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .foregroundStyle(accentColor)
                .accessibilityHidden(true)

            Text(message.text)
                .font(DailyTypography.subheadline.weight(.medium))
                .foregroundStyle(DailyColors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if let retryTitle = message.retryTitle, let onRetry = message.onRetry {
                Button(retryTitle) {
                    onRetry()
                }
                .font(DailyTypography.subheadline.weight(.semibold))
                .foregroundStyle(accentColor)
                .frame(minHeight: DailySpacing.minTouchTarget)
            } else {
                Button {
                    onDismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DailyColors.textSecondary)
                        .frame(width: 32, height: 32)
                }
                .accessibilityLabel("Dismiss")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(accentColor.opacity(0.25), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
    }

    private var iconName: String {
        switch message.tone {
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    private var accentColor: Color {
        switch message.tone {
        case .success: return DailyColors.primary
        case .warning: return DailyColors.noteAccent
        case .error: return DailyColors.destructive
        }
    }

    private var backgroundColor: Color {
        switch message.tone {
        case .success: return DailyColors.primarySoft
        case .warning: return DailyColors.noteSoft
        case .error: return DailyColors.destructiveSoft
        }
    }
}
