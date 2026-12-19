import SwiftUI

enum DailyButtonRole {
    case primary
    case secondary
    case destructiveOutline
}

/// Full-width accessible button honoring PRD §4.1 (>=48pt height, >=44pt touch target, loading lock).
struct PrimaryActionButton: View {
    let title: String
    let systemImage: String?
    let role: DailyButtonRole
    let isLoading: Bool
    let isDisabled: Bool
    let action: () -> Void

    init(
        title: String,
        systemImage: String? = nil,
        role: DailyButtonRole = .primary,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: DailySpacing.sm) {
                if isLoading {
                    ProgressView()
                        .tint(foregroundColor)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.body.weight(.semibold))
                }
                Text(title)
                    .font(DailyTypography.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: DailySpacing.primaryButtonHeight)
            .padding(.horizontal, DailySpacing.md)
            .foregroundStyle(foregroundColor)
            .background(backgroundColor)
            .overlay {
                if role == .destructiveOutline {
                    RoundedRectangle(cornerRadius: DailySpacing.buttonRadius, style: .continuous)
                        .strokeBorder(DailyColors.destructive.opacity(0.35), lineWidth: 1)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DailySpacing.buttonRadius, style: .continuous))
            .opacity(isDisabled ? 0.5 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isLoading)
    }

    private var foregroundColor: Color {
        switch role {
        case .primary: return .white
        case .secondary: return DailyColors.primary
        case .destructiveOutline: return DailyColors.destructive
        }
    }

    private var backgroundColor: Color {
        switch role {
        case .primary: return DailyColors.primary
        case .secondary: return DailyColors.primarySoft
        case .destructiveOutline: return DailyColors.destructiveSoft.opacity(0.6)
        }
    }
}

#Preview("Buttons") {
    VStack(spacing: 12) {
        PrimaryActionButton(title: "Điểm danh", systemImage: "checkmark.circle.fill") {}
        PrimaryActionButton(title: "Đang lưu...", isLoading: true) {}
        PrimaryActionButton(title: "Hủy điểm danh", role: .secondary) {}
        PrimaryActionButton(title: "Xóa ghi chú", role: .destructiveOutline) {}
    }
    .padding()
    .background(DailyColors.background)
}
