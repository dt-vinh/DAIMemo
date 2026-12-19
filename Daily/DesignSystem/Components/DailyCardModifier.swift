import SwiftUI

struct DailyCardModifier: ViewModifier {
    var padding: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DailyColors.surface)
            .clipShape(RoundedRectangle(cornerRadius: DailySpacing.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DailySpacing.cardRadius, style: .continuous)
                    .strokeBorder(DailyColors.border, lineWidth: 1)
            )
    }
}

extension View {
    func dailyCard(padding: CGFloat = 20) -> some View {
        modifier(DailyCardModifier(padding: padding))
    }
}
