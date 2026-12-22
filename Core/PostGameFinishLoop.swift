import Foundation
import CoreFoundation

// r17 L12 (roadmap #16) finish loop, mirrored from the mini program (`pages/play/finish-route-recommendation.js`
// `fromServer`, `pages/playkit/components/finish-loop`, `pages/play/utils/end-countdown.js`).
// Every value comes from the server run report (`PlayerRunReportVO.rating / shareGrid / endingGallery / nextRoute`,
// only sent for a completed run) or `/api/play/nodes` `playUntil`. The app never scores, picks a route,
// prices a discount or extends an activity on its own. Sharing never grants a reward.

public struct PostGameFinishLoop: Equatable, Sendable {
    /// S / A / B from persisted puzzle scores. Nil when the run is not scored.
    public struct Rating: Equatable, Sendable {
        public let grade: String
        public let percent: Int?
    }

    /// Spoiler-free result grid: one cell per station, no station names, answers or endings.
    public struct ShareGrid: Equatable, Sendable {
        public enum Cell: String, Equatable, Sendable { case perfect = "PERFECT", hinted = "HINTED", revealed = "REVEALED", skipped = "SKIPPED", done = "DONE" }
        public let cells: [Cell]
        /// The only share text, written by the server.
        public let text: String
    }

    /// Ending gallery: achieved endings are lit; the rest are silhouettes with no title.
    public struct Gallery: Equatable, Sendable {
        public struct Item: Equatable, Sendable, Identifiable {
            public let id: String
            public let achieved: Bool
            /// Only for an achieved ending.
            public let title: String?
            /// City-wide share; only when the server says the sample is large enough (≥ 30).
            public let sharePercent: Int?
        }
        public let items: [Item]
        public let achieved: Int
        public let total: Int
        public let sampleShown: Bool
    }

    /// Same-city route the player neither owns nor has finished, picked by the server.
    public struct NextRoute: Equatable, Sendable {
        public let topicID: Int
        public let title: String?
        public let cover: String?
        public let meta: String?
        public let price: Decimal
        /// Second route within the window: the server's discounted price.
        public let offerPercentOff: Int?
        public let offerPrice: Decimal?
        public let offerExpiresAt: Date?

        /// Same rule as the mini program: an offer shows only while it is still valid.
        public func offerActive(now: Date) -> Bool {
            guard let offerPercentOff, offerPercentOff > 0, let offerPrice, offerPrice > 0, let offerExpiresAt else { return false }
            return offerExpiresAt > now
        }
        public func shownPrice(now: Date) -> Decimal { offerActive(now: now) ? (offerPrice ?? price) : price }
        /// "8" for 20 % off. Nil without an active offer.
        public func discountTenths(now: Date) -> String? {
            guard offerActive(now: now), let offerPercentOff else { return nil }
            let tenths = Double(100 - offerPercentOff) / 10
            return tenths.rounded() == tenths ? String(Int(tenths)) : String(tenths)
        }
        public func hoursLeft(now: Date) -> Int? {
            guard offerActive(now: now), let offerExpiresAt else { return nil }
            return Int((offerExpiresAt.timeIntervalSince(now) / 3600).rounded(.up))
        }
    }

    public let rating: Rating?
    public let grid: ShareGrid?
    public let gallery: Gallery?
    public let nextRoute: NextRoute?

    public var isEmpty: Bool { rating == nil && grid == nil && gallery == nil && nextRoute == nil }

    static func decode(_ object: [String: Any]) -> PostGameFinishLoop? {
        var rating: Rating?
        if let r = object["rating"] as? [String: Any], let grade = PostGameJSON.string(r["grade"]), ["S", "A", "B"].contains(grade) {
            rating = Rating(grade: grade, percent: PostGameJSON.int(r["percent"]))
        }
        var grid: ShareGrid?
        if let g = object["shareGrid"] as? [String: Any], let text = PostGameJSON.string(g["text"]) {
            let cells = (g["cells"] as? [Any] ?? []).compactMap { PostGameJSON.string($0).flatMap(ShareGrid.Cell.init(rawValue:)) }
            if !cells.isEmpty { grid = ShareGrid(cells: cells, text: text) }
        }
        var gallery: Gallery?
        if let g = object["endingGallery"] as? [String: Any] {
            let shown = (g["sampleShown"] as? Bool) == true
            let items = (g["items"] as? [Any] ?? []).compactMap { value -> Gallery.Item? in
                guard let row = value as? [String: Any], let id = PostGameJSON.string(row["id"]) else { return nil }
                let achieved = (row["achieved"] as? Bool) == true
                return Gallery.Item(id: id, achieved: achieved, title: achieved ? PostGameJSON.string(row["title"]) : nil,
                                    sharePercent: shown ? PostGameJSON.int(row["sharePercent"]) : nil)
            }
            if items.count >= 2 {
                gallery = Gallery(items: items, achieved: items.filter(\.achieved).count, total: items.count, sampleShown: shown)
            }
        }
        var next: NextRoute?
        if let n = object["nextRoute"] as? [String: Any], let id = PostGameJSON.int(n["topicId"]), id > 0,
           let price = Self.money(n["price"]), price > 0 {
            let offer = n["offer"] as? [String: Any]
            next = NextRoute(topicID: id, title: PostGameJSON.string(n["title"]), cover: PostGameJSON.string(n["cover"]),
                             meta: PostGameJSON.string(n["meta"]), price: price,
                             offerPercentOff: offer.flatMap { PostGameJSON.int($0["percentOff"]) },
                             offerPrice: offer.flatMap { Self.money($0["price"]) },
                             offerExpiresAt: offer.flatMap { PostGameJSON.date($0["expiresAt"]) })
        }
        let loop = PostGameFinishLoop(rating: rating, grid: grid, gallery: gallery, nextRoute: next)
        return loop.isEmpty ? nil : loop
    }

    static func money(_ value: Any?) -> Decimal? {
        if let number = value as? NSNumber, CFGetTypeID(number as CFTypeRef) != CFBooleanGetTypeID() {
            let d = number.doubleValue
            return d.isFinite ? Decimal(string: String(format: "%.2f", d)) : nil
        }
        if let text = PostGameJSON.string(value) { return Decimal(string: text) }
        return nil
    }
}

/// r17 D8: play header countdown. Reads the server's `playUntil` (activity end, or end + grace for a run started
/// before the end) and `playUntilInGrace`. Shown only within the last two hours; past the time the server decides.
public enum PlayEndCountdown {
    public static let showWithin: TimeInterval = 2 * 3600

    public enum Phase: Equatable, Sendable {
        case endsIn(minutes: Int)
        case graceLeft(minutes: Int)
    }

    public static func phase(until: Date?, inGrace: Bool, now: Date) -> Phase? {
        guard let until else { return nil }
        let left = until.timeIntervalSince(now)
        guard left > 0, left <= showWithin else { return nil }
        let minutes = max(1, Int((left / 60).rounded(.up)))
        return inGrace ? .graceLeft(minutes: minutes) : .endsIn(minutes: minutes)
    }

    /// `yyyy-MM-dd HH:mm[:ss]` as Beijing time, epoch millis or ISO 8601 — the report's date reader.
    public static func date(_ raw: String?) -> Date? { PostGameJSON.date(raw) }
}
