import CheinDesign
import Foundation

/// A day as the approved pages write it: 12月10日 / Dec 10, with the clock when there is one (12月12日 19:30). The app hands
/// the journey pages `yyyy.MM.dd` or `yyyy.MM.dd HH:mm` (Core `PostGameText`), already in the right zone; the parts are
/// only written another way here, never moved to another zone. Another year is named. Any other text stays as it is.
enum L05Day {
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    static func copy(_ raw: String?, thisYear: Int = currentYear) -> CheinCopy? {
        guard let text = JourneyReportLiveMapping.text(raw) else { return nil }
        guard let day = parts(text) else { return CheinCopy(zh: text, en: text) }
        let other = day.year != thisYear
        let zh = (other ? "\(day.year)年" : "") + "\(day.month)月\(day.day)日"
        let en = months[day.month - 1] + " \(day.day)" + (other ? ", \(day.year)" : "")
        let clock = day.clock.map { " " + $0 } ?? ""
        return CheinCopy(zh: zh + clock, en: en + clock)
    }

    /// `12.10` on the ticket.
    static func short(_ raw: String?) -> CheinCopy? {
        guard let text = JourneyReportLiveMapping.text(raw) else { return nil }
        guard let day = parts(text) else { return CheinCopy(zh: text, en: text) }
        let line = String(format: "%02d.%02d", day.month, day.day)
        return CheinCopy(zh: line, en: line)
    }

    static var currentYear: Int { Calendar(identifier: .gregorian).component(.year, from: Date()) }

    private static func parts(_ text: String) -> (year: Int, month: Int, day: Int, clock: String?)? {
        guard text.range(of: #"^\d{4}\.\d{2}\.\d{2}( \d{2}:\d{2})?$"#, options: .regularExpression) != nil else { return nil }
        let halves = text.split(separator: " ").map(String.init)
        let numbers = halves[0].split(separator: ".").compactMap { Int($0) }
        guard numbers.count == 3, (1...12).contains(numbers[1]), (1...31).contains(numbers[2]) else { return nil }
        return (numbers[0], numbers[1], numbers[2], halves.count > 1 ? halves[1] : nil)
    }
}
