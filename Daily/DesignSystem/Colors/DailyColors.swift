import SwiftUI
import UIKit

/// Design tokens anchored to PRD §4.1 (Primary #167854, Background #F6F7F6, Text #202927,
/// Note #A65B16, Destructive #A63636) with accessible Dark Mode semantic counterparts (#121212 canvas).
enum DailyColors {
    static let primary = Color(
        light: UIColor(hex: 0x167854),
        dark: UIColor(hex: 0x22A06B)
    )

    static let primarySoft = Color(
        light: UIColor(hex: 0xE7F3EE),
        dark: UIColor(hex: 0x16382B)
    )

    static let background = Color(
        light: UIColor(hex: 0xF6F7F6),
        dark: UIColor(hex: 0x121212)
    )

    static let surface = Color(
        light: UIColor(hex: 0xFFFFFF),
        dark: UIColor(hex: 0x1C1E1D)
    )

    static let surfaceElevated = Color(
        light: UIColor(hex: 0xF1F4F2),
        dark: UIColor(hex: 0x252827)
    )

    static let textPrimary = Color(
        light: UIColor(hex: 0x202927),
        dark: UIColor(hex: 0xF2F5F4)
    )

    static let textSecondary = Color(
        light: UIColor(hex: 0x5C6B67),
        dark: UIColor(hex: 0x9EABA7)
    )

    static let noteAccent = Color(
        light: UIColor(hex: 0xA65B16),
        dark: UIColor(hex: 0xE09243)
    )

    static let noteSoft = Color(
        light: UIColor(hex: 0xFDF3E7),
        dark: UIColor(hex: 0x352516)
    )

    static let destructive = Color(
        light: UIColor(hex: 0xA63636),
        dark: UIColor(hex: 0xE56B6B)
    )

    static let destructiveSoft = Color(
        light: UIColor(hex: 0xFDECEC),
        dark: UIColor(hex: 0x3A1D1D)
    )

    static let border = Color(
        light: UIColor(hex: 0xE3E7E5),
        dark: UIColor(hex: 0x2E3331)
    )
}

extension Color {
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((hex & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(hex & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}
