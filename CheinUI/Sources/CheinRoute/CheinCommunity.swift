import Foundation
import CheinDesign

/// Community post writes for every lane, as the mini-program's 广场 sends them: like (`POST api/v1/community/posts/{id}/actions`
/// LIKE, `DELETE …/actions/LIKE`), comment (`POST api/v1/community/posts/{id}/comments`) and own-post delete
/// (`DELETE api/v1/community/posts/{id}`). The app registers it with `CheinData.register((any CheinCommunityData).self, …)`.
/// Pages change their counts only after `.done`.
@MainActor
public protocol CheinCommunityData: AnyObject {
    var viewerID: Int? { get }
    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult
    func comment(postID: Int, text: String) async -> CheinSafetyResult
    func delete(postID: Int) async -> CheinSafetyResult
}

public enum CheinCommunity {
    @MainActor public static var data: (any CheinCommunityData)? { CheinData.resolve((any CheinCommunityData).self) }
}

/// Post and comment times as the system writes them: 刚刚, 3分钟前 / 3 minutes ago up to a week, then the date.
/// Server times without a zone are Beijing time.
public enum CheinPostTime {
    public static func date(_ raw: String) -> Date? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let seconds = Double(text), seconds > 0 {
            return Date(timeIntervalSince1970: seconds > 10_000_000_000 ? seconds / 1000 : seconds)
        }
        let iso = ISO8601DateFormatter()
        if let value = iso.date(from: text) { return value }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let value = iso.date(from: text) { return value }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm",
                       "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss"] {
            formatter.dateFormat = format
            if let value = formatter.date(from: text) { return value }
        }
        return nil
    }

    /// An unreadable time shows nothing rather than the raw server text.
    public static func label(_ raw: String, now: Date = Date(), timeZone: TimeZone = .current) -> CheinCopy {
        guard let date = date(raw) else { return CheinCopy(zh: "", en: "") }
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return CheinCopy(zh: "刚刚", en: "Just now") }
        if seconds < 7 * 24 * 60 * 60 {
            return CheinCopy(zh: relative(date, now: now, locale: "zh-Hans"), en: relative(date, now: now, locale: "en"))
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let template = calendar.component(.year, from: date) == calendar.component(.year, from: now) ? "MMMd" : "yMMMd"
        return CheinCopy(zh: day(date, template: template, locale: "zh-Hans", timeZone: timeZone),
                         en: day(date, template: template, locale: "en", timeZone: timeZone))
    }

    private static func relative(_ date: Date, now: Date, locale: String) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.unitsStyle = .full
        formatter.dateTimeStyle = .numeric
        return formatter.localizedString(for: date, relativeTo: now)
    }

    private static func day(_ date: Date, template: String, locale: String, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}
