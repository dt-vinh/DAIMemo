import Foundation
import Observation

/// Runtime in-app localization resolver supporting instant VI <-> EN switching without restarting the app (AC23).
@Observable
@MainActor
final class LocalizationService {
    var language: AppLanguage

    init(language: AppLanguage = .vi) {
        self.language = language
    }

    func string(_ key: String) -> String {
        L10n.string(key, language: language)
    }

    func string(_ key: String, _ args: CVarArg...) -> String {
        let format = L10n.string(key, language: language)
        return String(format: format, locale: language.locale, arguments: args)
    }
}
