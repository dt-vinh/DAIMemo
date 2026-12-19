import Foundation
import SwiftData
import SwiftUI

enum AppTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum AppLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case vi
    case en

    var id: String { rawValue }

    var locale: Locale {
        switch self {
        case .vi: return Locale(identifier: "vi_VN")
        case .en: return Locale(identifier: "en_US")
        }
    }
}

/// Singleton application settings entity stored in SwiftData.
/// Stores trackingStartDate independently of DailyRecord (BR-10) and preserves V1.1 reminder extension fields.
@Model
final class UserSettings {
    @Attribute(.unique) var singletonKey: String
    var trackingStartDate: String
    var themeRawValue: String
    var languageRawValue: String
    var schemaVersion: Int

    // Reserved V1.1 schema fields (inactive in V1.0 UI to prevent destructive migrations later)
    var checkInReminderEnabled: Bool
    var checkInReminderHour: Int
    var checkInReminderMinute: Int
    var noteReminderEnabled: Bool
    var noteReminderHour: Int
    var noteReminderMinute: Int
    var biometricLockEnabled: Bool = false

    static let defaultSingletonKey = "daily_user_settings_v1"
    static let currentSchemaVersion = 2

    init(
        singletonKey: String = UserSettings.defaultSingletonKey,
        trackingStartDate: String,
        theme: AppTheme = .system,
        language: AppLanguage = .vi,
        schemaVersion: Int = UserSettings.currentSchemaVersion
    ) {
        self.singletonKey = singletonKey
        self.trackingStartDate = trackingStartDate
        self.themeRawValue = theme.rawValue
        self.languageRawValue = language.rawValue
        self.schemaVersion = schemaVersion
        self.checkInReminderEnabled = false
        self.checkInReminderHour = 8
        self.checkInReminderMinute = 0
        self.noteReminderEnabled = false
        self.noteReminderHour = 21
        self.noteReminderMinute = 0
        self.biometricLockEnabled = false
    }

    var theme: AppTheme {
        get { AppTheme(rawValue: themeRawValue) ?? .system }
        set { themeRawValue = newValue.rawValue }
    }

    var language: AppLanguage {
        get { AppLanguage(rawValue: languageRawValue) ?? .vi }
        set { languageRawValue = newValue.rawValue }
    }
}
