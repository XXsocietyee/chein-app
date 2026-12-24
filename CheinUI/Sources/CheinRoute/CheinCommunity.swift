import Foundation
import CheinDesign

/// Community post writes for every lane, as the mini-program's 广场 sends them: like (`POST api/v1/community/posts/{id}/actions`
/// LIKE, `DELETE …/actions/LIKE`), comment (`POST api/v1/community/posts/{id}/comments`) and own-post delete
/// (`DELETE api/v1/community/posts/{id}`). The app registers it with `CheinData.register((any CheinCommunityData).self, …)`.
/// A comment's like (`POST api/v1/community/comments/{id}/actions` LIKE, `DELETE …/actions/LIKE`) and a reply to a comment
/// (`POST api/v1/community/posts/{id}/comments` with `parentId`) go the same way.
/// Pages change their counts only after `.done`.
@MainActor
public protocol CheinCommunityData: AnyObject {
    var viewerID: Int? { get }
    func setLike(postID: Int, liked: Bool) async -> CheinSafetyResult
    func comment(postID: Int, text: String) async -> CheinSafetyResult
    func delete(postID: Int) async -> CheinSafetyResult
    /// The community writer of this viewer is approved for a comment's like and a reply (the old screen's
    /// `availability(for:target:) == .approved`). False: the page draws neither.
    var sendsCommentActions: Bool { get }
    func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult
    func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult
    /// The reader's own comment or answer, through the old screen's writers: a community comment through the deletion
    /// coordinator (`DELETE api/v1/community/posts/{postId}/comments/{id}`), an old-square one with `POST api/comment/delete`.
    /// `deletesComments` false: the page offers no 删除.
    var deletesComments: Bool { get }
    func deleteComment(postID: Int, commentID: Int, legacy: Bool) async -> CheinSafetyResult
}

/// A lane that does not send comment likes or replies answers `.failed(message: nil)`; nothing is applied.
public extension CheinCommunityData {
    var sendsCommentActions: Bool { false }
    func setCommentLike(postID: Int, commentID: Int, liked: Bool) async -> CheinSafetyResult { .failed(message: nil) }
    func reply(postID: Int, commentID: Int, text: String) async -> CheinSafetyResult { .failed(message: nil) }
    var deletesComments: Bool { false }
    func deleteComment(postID: Int, commentID: Int, legacy: Bool) async -> CheinSafetyResult { .failed(message: nil) }
}

public enum CheinCommunity {
    @MainActor public static var data: (any CheinCommunityData)? { CheinData.resolve((any CheinCommunityData).self) }
}

/// Post and comment times as the system writes them: 刚刚, 3分钟前 / 3 minutes ago up to a week, then the date.
/// Server times without a zone are read as Beijing time; the date is shown in the phone's zone (`CheinZone` rule 1).
public enum CheinPostTime {
    public static func date(_ raw: String) -> Date? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if let seconds = Double(text), seconds > 0 {
            return Date(timeIntervalSince1970: seconds > 10_000_000_000 ? seconds / 1000 : seconds)
        }
        // O6: the feeds label every post on each body; the formatters are built once (same parsing, same output).
        if let value = Formatters.iso.date(from: text) { return value }
        if let value = Formatters.isoFractional.date(from: text) { return value }
        for formatter in Formatters.server {
            if let value = formatter.date(from: text) { return value }
        }
        return nil
    }

    /// An unreadable time shows nothing rather than the raw server text.
    public static func label(_ raw: String, now: Date = Date(), timeZone: TimeZone = CheinZone.player) -> CheinCopy {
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
        let formatter = Formatters.relative[locale] ?? Formatters.makeRelative(locale)
        return formatter.localizedString(for: date, relativeTo: now)
    }

    private static func day(_ date: Date, template: String, locale: String, timeZone: TimeZone) -> String {
        // Cached by zone id with a fixed copy of the zone, so a cached formatter never follows a later zone change.
        let zone = CheinZone.fixed(timeZone)
        let key = "\(locale)|\(template)|\(zone.identifier)" as NSString
        if let formatter = Formatters.days.object(forKey: key) { return formatter.string(from: date) }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: locale)
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate(template)
        Formatters.days.setObject(formatter, forKey: key)
        return formatter.string(from: date)
    }

    /// Configured once and only read afterwards (formatting and parsing are thread-safe on configured formatters).
    private enum Formatters {
        static let iso = ISO8601DateFormatter()
        static let isoFractional: ISO8601DateFormatter = {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return formatter
        }()
        static let server: [DateFormatter] = ["yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm",
                                              "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss"].map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
            formatter.dateFormat = format
            return formatter
        }
        static let relative: [String: RelativeDateTimeFormatter] = ["zh-Hans": makeRelative("zh-Hans"), "en": makeRelative("en")]
        static let days = NSCache<NSString, DateFormatter>()

        static func makeRelative(_ locale: String) -> RelativeDateTimeFormatter {
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = Locale(identifier: locale)
            formatter.unitsStyle = .full
            formatter.dateTimeStyle = .numeric
            return formatter
        }
    }
}
