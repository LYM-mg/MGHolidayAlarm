import Foundation

nonisolated enum L10n {
    static let supportedLanguages = ["zh-Hans", "zh-Hant", "en"]
    static let languageKey = "appLanguage"
    static let preferences = UserDefaults(suiteName: "group.com.chiefsecurities.mgholidayalarm") ?? .standard

    static func resolvedLanguage(_ value: String?) -> String {
        supportedLanguages.contains(value ?? "") ? value! : "zh-Hans"
    }

    static var language: String { resolvedLanguage(preferences.string(forKey: languageKey)) }
    static var locale: Locale { Locale(identifier: language) }
    static var displayCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar
    }

    static func resource(_ key: String) -> LocalizedStringResource {
        LocalizedStringResource(String.LocalizationValue(key), locale: locale)
    }

    static func tr(_ key: String, language: String? = nil) -> String {
        let bundle: Bundle
        if let path = Bundle.main.path(forResource: language ?? self.language, ofType: "lproj"), let localized = Bundle(path: path) {
            bundle = localized
        } else { bundle = .main }
        let lookupKey = key == "Lunar New Year's Day" ? "Lunar New Year’s Day" : key
        return bundle.localizedString(forKey: lookupKey, value: key, table: "Localizable")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: tr(key), locale: locale, arguments: arguments)
    }

    static func weekday(_ number: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.weekdaySymbols[max(0, min(6, number - 1))]
    }

    static func regionName(code: String?, fallback: String, language: String? = nil) -> String {
        let keys = ["CN": "中国大陆 · 含调休", "HK": "香港 · 公众假期", "US": "美国 · 联邦假日",
                    "DE": "德国 · 全国假日", "DE-BY": "德国 · 巴伐利亚州"]
        return tr(code.flatMap { keys[$0] } ?? fallback, language: language)
    }
}
