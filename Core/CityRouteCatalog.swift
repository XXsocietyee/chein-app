import Foundation

/// c1-P1-2: the player's "all routes in this city" catalog — mini program `pages/topic/routes`
/// (`pages/topic/utils/city-routes.js`). Read-only over the public `api/topic/list` row with `city_keyword`.
/// Pure presentation: the card states the four pre-purchase facts (duration, walk, stops, price) plus
/// rating/difficulty only when the server sent them. No fact is invented.
public enum CityRouteCatalog {
    public static let pageSize = 50
    public static let fallbackCity = "上海"

    /// Same normalisation as MP `cityKey`: trim, drop a trailing 市, fall back to Shanghai.
    public static func cityKey(_ raw: String?) -> String {
        var city = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if city.hasSuffix("市") { city.removeLast() }
        return city.isEmpty ? fallbackCity : city
    }

    public static func query(city: String?) -> TopicQuery {
        TopicQuery(pageSize: pageSize, cityKeyword: cityKey(city))
    }

    public struct Card: Equatable, Identifiable {
        public let id: Int
        public let name: String
        public let imageURL: String?
        /// Whole minutes of the full route (`totalTime`), nil when absent or not a route.
        public let minutes: Int?
        /// Walking distance in km rounded to 0.1, nil when absent or not a route.
        public let kilometres: Double?
        public let stops: Int?
        /// easy / medium / hard.
        public let difficulty: String?
        /// Lowest of self-play price and ticket minimum; nil when free/unknown.
        public let price: Decimal?
        /// One decimal, only with at least one rating.
        public let rating: Double?
    }

    public static func card(_ row: TopicSummary) -> Card {
        let route = row.productType != 2
        let minutes = route ? row.totalTimeSeconds.map { Int((Double($0) / 60).rounded()) }.flatMap { $0 > 0 ? $0 : nil } : nil
        let km = route ? row.totalMileage.map { ($0 * 10).rounded() / 10 } : nil
        let stops = route ? row.locationCount.flatMap { $0 > 0 ? $0 : nil } : nil
        let level = row.difficulty?.lowercased()
        let prices = [row.selfPlayPrice, row.minimumAmount].compactMap { $0 }.filter { $0 > 0 }
        let rating: Double? = {
            guard let r = row.averageRating, r.isFinite, r > 0, (row.ratingTotal ?? 0) > 0 else { return nil }
            return (r * 10).rounded() / 10
        }()
        return Card(id: row.id, name: row.name, imageURL: row.imageURL, minutes: minutes, kilometres: km, stops: stops,
                    difficulty: ["easy", "medium", "hard"].contains(level ?? "") ? level : nil,
                    price: prices.min(), rating: rating)
    }

    /// Rated first (higher first), ties keep server order — the MP home editor-pick order, without the cut-off.
    public static func cards(_ rows: [TopicSummary]) -> [Card] {
        rows.enumerated()
            .map { (index: $0.offset, card: card($0.element)) }
            .sorted { ($0.card.rating ?? 0, -$0.index) > ($1.card.rating ?? 0, -$1.index) }
            .map(\.card)
    }
}
