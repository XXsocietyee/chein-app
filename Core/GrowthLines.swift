import Foundation

/// r17-L24 (c8 growth P1/P2): the same player-facing growth lines as the mini program
/// (`chengyinhub-xcx/pages/topic/utils/growth-lines.js`, `pages/index/index.js`). Every number comes from the server;
/// nothing is priced on device, and no line ever ties a reward to sharing (WeChat 诱导分享 rules).
public enum GrowthLines {
    /// Ratings need at least this many reviews before stars are shown.
    public static let minReviews = 3
    /// "N 人玩过" needs at least this many players.
    public static let minPlayers = 10

    /// Topic detail line under the price: 含在「X」中 · 单买 N 条 ¥A，通票 ¥B（省 ¥C）.
    /// Picks the covering single-person multi-topic pass with the largest server `savingAmount`; nil when none.
    public static func passAnchor(products: [PlatformPassProduct], topicID: String) -> (productID: String, text: String)? {
        guard !topicID.isEmpty else { return nil }
        let best = products
            .filter { $0.topicIDs.count >= 2 && $0.topicIDs.contains(topicID) }
            .compactMap { p -> (PlatformPassProduct, Double, Double, Double)? in
                guard let save = p.savingAmount, let total = p.standaloneTotal, let cash = p.cashPrice,
                      save > 0, total > 0 else { return nil }
                return (p, save, total, cash)
            }
            .max { $0.1 < $1.1 }
        guard let best else { return nil }
        let (p, save, total, cash) = best
        let name = p.name.isEmpty ? "城市通票" : p.name
        let text = "含在「\(name)」中 · 单买 \(p.topicIDs.count) 条 ¥\(PlatformPassNumber.plain(total))，通票 ¥\(PlatformPassNumber.plain(cash))（省 ¥\(PlatformPassNumber.plain(save))）"
        return (p.id, text)
    }

    /// Topic detail social proof: ★4.8 · 23 条评价 · 312 人玩过. Empty when the server facts are too thin.
    public static func proofLine(averageRating: Double?, commentCount: Int?, signupCount: Int?) -> String {
        var parts: [String] = []
        if let reviews = commentCount, reviews >= minReviews, let rating = averageRating, rating > 0 {
            parts.append("★" + String(format: "%.1f", (rating * 10).rounded() / 10))
            parts.append("\(reviews) 条评价")
        }
        if let played = signupCount, played >= minPlayers { parts.append("\(played) 人玩过") }
        return parts.joined(separator: " · ")
    }

    /// Home first-screen value line with the lowest real price among recommended routes (positive ticket or
    /// self-play price only; unknown or free prices never read as "¥0 起").
    public static func homeValueLine(prices: [Double?]) -> String {
        let from = prices.compactMap { $0 }.filter { $0 > 0 && $0.isFinite }.min()
        guard let from else { return "城市剧情定向 · 边走边解谜" }
        return "城市剧情定向 · 边走边解谜 · ¥" + PlatformPassNumber.plain(from) + " 起"
    }

    /// Share title for the home page (no reward wording).
    public static let homeShareTitle = "城瘾 · 城市剧情定向，边走边解谜"

    /// A claim deadline in the past closes the resend window. Unparseable or missing deadline = still open
    /// (the server re-checks and refuses with GIFT_CLAIM_EXPIRED).
    public static func claimWindowClosed(_ raw: String?, now: Date) -> Bool {
        guard let raw, !raw.isEmpty else { return false }
        let formats = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX", "yyyy-MM-dd'T'HH:mm:ssXXXXX", "yyyy-MM-dd'T'HH:mm:ss"]
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) { return date <= now }
        }
        return false
    }
}
