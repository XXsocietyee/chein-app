import Foundation

/// Adapter copy for the native player UI (`CheinData*Live`). CheinUI takes these as plain `String`, so the
/// catalog key (Localizable.xcstrings, `chein.live.*`) is resolved here in the language the UI shows now:
/// the Settings choice, else the bundle's preferred language (`AppLanguage.interfaceIsChinese`).
func cheinLiveText(_ key: String.LocalizationValue) -> String {
    appLocalized(key, locale: cheinLiveLocale)
}

/// True when the native UI shows Simplified Chinese.
var cheinLiveIsChinese: Bool { AppLanguage.interfaceIsChinese(.autoupdatingCurrent) }

/// The locale the native UI shows now (zh-Hans or en_US), for `.formatted()` dates and numbers in adapter copy.
var cheinLiveLocale: Locale { cheinLiveIsChinese ? Locale(identifier: "zh-Hans") : Locale(identifier: "en_US") }
