import Foundation

/// Presentation only. This never advances a clock or judges a challenge result.
enum PlayTimedDisplayLocalization {
    /// `thousandths`: MP playkit-stopwatch writes target / tolerance / deviation with `toFixed(3)`.
    enum Precision { case tenths, hundredths, thousandths }

    static func number(_ value: Double, precision: Precision = .hundredths, locale: Locale) -> String {
        guard value.isFinite else { return "—" }
        let format: String
        switch precision {
        case .tenths: format = "%.1f"
        case .hundredths: format = "%.2f"
        case .thousandths: format = "%.3f"
        }
        return String(format: format, locale: locale, value)
    }

    static func seconds(_ value: Double, precision: Precision = .hundredths, locale: Locale) -> String {
        guard value.isFinite else { return "—" }
        return number(value, precision: precision, locale: locale) + " " + unit("seconds", locale: locale)
    }

    /// MP `seconds + ' 秒'`: the configured number as written (10 → "10", 7.5 → "7.5"), no padded decimals.
    static func plainSeconds(_ value: Double, locale: Locale) -> String {
        guard value.isFinite else { return "—" }
        return value.formatted(.number.grouping(.never).precision(.fractionLength(0...3)).locale(locale)) + " " + unit("seconds", locale: locale)
    }

    static func milliseconds(_ value: Int, locale: Locale) -> String {
        count(value, locale: locale) + " " + unit("milliseconds", locale: locale)
    }

    static func tolerance(_ value: Int, locale: Locale) -> String {
        "±" + milliseconds(value, locale: locale)
    }

    static func count(_ value: Int, locale: Locale) -> String {
        value.formatted(.number.locale(locale))
    }

    static func round(current: Int, total: Int, locale: Locale) -> String {
        count(current, locale: locale) + " / " + count(total, locale: locale)
    }

    private static func unit(_ key: String.LocalizationValue, locale: Locale) -> String {
        String(localized: LocalizedStringResource(key, table: "PlayTimedDisplayLocalization", locale: locale))
    }
}
