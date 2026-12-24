import Foundation

/// The params a club page is opened with from outside the lane (a link, an invitation, a message, another lane).
/// `L08Screen` hands them to its root page only. A page pushed inside the lane reads its own route's params and the
/// lane's hand-over (`L08OpLaunch`, `L08AdminLaunch`), never the root's. Pure functions, tested in L08LaunchTests.swift.
enum L08Launch {
    /// The id params a page reads.
    static let idKeys: [String] = ["activityId", "topicId"]

    /// A positive whole number, as the server's ids are; anything else (empty, `0`, `-3`, `12a`, `1.5`) is no id.
    static func id(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= 18,
              text.allSatisfy({ (char: Character) -> Bool in char.isASCII && char.isNumber }),
              let value = Int(text), value > 0 else { return nil }
        return String(value)
    }

    /// A calendar month `yyyy-MM`; anything else is no month.
    static func month(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines) else { return nil }
        let parts: [Substring] = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0].count == 4, parts[1].count == 2,
              parts.allSatisfy({ (part: Substring) -> Bool in part.allSatisfy { $0.isASCII && $0.isNumber } }),
              let year = Int(parts[0]), let month = Int(parts[1]), year >= 2000, (1...12).contains(month) else { return nil }
        return text
    }

    /// The id one key gives a page. The route's own param wins (a broken one is no id, never the hand-over); without
    /// it a root page has nothing else, a pushed page takes the lane's hand-over.
    static func pick(_ key: String, params: [String: String], root: Bool, handOver: String?) -> String? {
        if let raw = params[key] { return id(raw) }
        return root ? nil : handOver
    }

    /// True when the route carries an id param that is not an id: the page shows its own missing state.
    static func broken(_ params: [String: String]) -> Bool {
        idKeys.contains { (key: String) -> Bool in params[key] != nil && id(params[key]) == nil }
    }
}
