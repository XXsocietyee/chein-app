import CheinDesign
import Foundation

/// The order of a week strip. Chinese weeks start on Monday; English ones on the day the phone's region (or its own
/// setting) starts with, such as Sunday in the US. The marks and the index of a day use the same first day.
/// Weekdays count as in `Calendar`: 1 is Sunday, 7 is Saturday.
enum L01Week {
    static func firstWeekday(_ lang: CheinLang, region: Int = Calendar.current.firstWeekday) -> Int {
        lang == .en ? region : 2
    }

    static func marks(_ lang: CheinLang, region: Int = Calendar.current.firstWeekday) -> [String] {
        let names = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
        let first = firstWeekday(lang, region: region)
        return (0..<7).map { names[(first - 1 + $0) % 7] }
    }

    /// Where a weekday stands in the strip, 0 to 6.
    static func index(ofWeekday weekday: Int, _ lang: CheinLang, region: Int = Calendar.current.firstWeekday) -> Int {
        (weekday - firstWeekday(lang, region: region) + 7) % 7
    }
}
