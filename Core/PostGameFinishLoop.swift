import Foundation

// r17 L12 (roadmap #16), mirrored from the mini program's `pages/playkit/components/finish-loop`. Every value comes from
// the server's run report (`PlayerRunReportVO.rating / shareGrid / endingGallery`, sent for a completed run only). The app
// never scores a run, and sharing never grants a reward. The report's `nextRoute` is a paid route with a price, so v1,
// which sells nothing, does not read it.

public struct PostGameFinishLoop: Equatable, Sendable {
    /// S / A / B from the stored puzzle scores. Nil when the run is not scored.
    public struct Rating: Equatable, Sendable {
        public let grade: String
        public let percent: Int?
    }

    /// One cell per station: no station names, answers or endings.
    public struct ShareGrid: Equatable, Sendable {
        public enum Cell: String, Equatable, Sendable { case perfect = "PERFECT", hinted = "HINTED", revealed = "REVEALED", skipped = "SKIPPED", done = "DONE" }
        public let cells: [Cell]
        /// The only share text, written by the server.
        public let text: String
    }

    /// Reached endings are named; the others stay unknown, whatever the server sent.
    public struct Gallery: Equatable, Sendable {
        public struct Item: Equatable, Sendable, Identifiable {
            public let id: String
            public let achieved: Bool
            public let title: String?
            /// Share of all players, only when the server says the sample is large enough.
            public let sharePercent: Int?
        }
        public let items: [Item]
        public var achieved: Int { items.filter(\.achieved).count }
    }

    public let rating: Rating?
    public let grid: ShareGrid?
    public let gallery: Gallery?

    static func decode(_ object: [String: Any]) -> PostGameFinishLoop? {
        guard PostGameJSON.string(object["runState"]) == "COMPLETED" else { return nil }
        var rating: Rating?
        if let row = object["rating"] as? [String: Any], let grade = PostGameJSON.string(row["grade"]), ["S", "A", "B"].contains(grade) {
            rating = Rating(grade: grade, percent: PostGameJSON.int(row["percent"]).flatMap { (0...100).contains($0) ? $0 : nil })
        }
        var grid: ShareGrid?
        if let row = object["shareGrid"] as? [String: Any], let text = PostGameJSON.string(row["text"]) {
            let cells = (row["cells"] as? [Any] ?? []).compactMap { PostGameJSON.string($0).flatMap(ShareGrid.Cell.init(rawValue:)) }
            if !cells.isEmpty { grid = ShareGrid(cells: cells, text: text) }
        }
        var gallery: Gallery?
        if let row = object["endingGallery"] as? [String: Any] {
            let shown = (row["sampleShown"] as? Bool) == true
            let items = (row["items"] as? [Any] ?? []).compactMap { value -> Gallery.Item? in
                guard let ending = value as? [String: Any], let id = PostGameJSON.string(ending["id"]) else { return nil }
                let achieved = (ending["achieved"] as? Bool) == true
                return Gallery.Item(id: id, achieved: achieved, title: achieved ? PostGameJSON.string(ending["title"]) : nil,
                                    sharePercent: shown ? PostGameJSON.int(ending["sharePercent"]) : nil)
            }
            if items.count >= 2 { gallery = Gallery(items: items) }
        }
        guard rating != nil || grid != nil || gallery != nil else { return nil }
        return PostGameFinishLoop(rating: rating, grid: grid, gallery: gallery)
    }
}

extension PlayNodesResult {
    /// r17 D8: when this activity run stops being playable: the activity's end, or the end of the grace period of a run
    /// that began before it. Self-play and older servers have none.
    public var playUntilDate: Date? { selfPlay == true ? nil : PostGameJSON.date(playUntil) }
}
