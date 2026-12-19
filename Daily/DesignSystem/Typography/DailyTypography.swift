import SwiftUI

/// SF Pro Dynamic Type hierarchy matching PRD §4.1 (Large Title 34pt, Title 22pt, Body 17pt, Caption 13pt).
enum DailyTypography {
    static let largeTitle = Font.largeTitle.weight(.bold)
    static let title = Font.title2.weight(.semibold)
    static let headline = Font.headline.weight(.semibold)
    static let body = Font.body
    static let callout = Font.callout
    static let subheadline = Font.subheadline
    static let caption = Font.caption
    static let footnote = Font.footnote
}

enum DailySpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 16
    static let screenHorizontal: CGFloat = 20
    static let section: CGFloat = 24
    static let cardRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 14
    static let minTouchTarget: CGFloat = 44
    static let primaryButtonHeight: CGFloat = 50
}
