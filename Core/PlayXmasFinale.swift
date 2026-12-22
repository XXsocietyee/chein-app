import Foundation

/// 圣诞寻树 / 圣诞颂歌 finale (mini-program `xmas-play.js finaleModel` + `components/xmas-finale`): the look
/// 星尘 · 圣诞 (`palette = XMAS`) replaces the medal screen once every stop is done. Local only: no server
/// write, no prize (the mini-program keeps `PRIZE = null` until the owner names one), no score.
public struct PlayXmasFinale: Equatable, Sendable {
    public struct Tile: Equatable, Sendable, Identifiable {
        public let id: Int
        public let name: String
        /// The player's own photo first, then the stop image; nil = story plate.
        public let imageURL: String?
        public let own: Bool
        /// 「得徽章「…」」 on the stop's hook text; `earned` once the stop is done.
        public let badge: String?
        public let earned: Bool
    }
    public let tiles: [Tile]
    /// 圣诞颂歌 (carol topic ids): no serial number or claim code.
    public let carol: Bool
    public let serial: String?
    public let code: String?
    public let date: String
    public let city: String?
    public let route: String
    public let stops: Int
    public let shot: Int
    public let badges: [String]

    /// `isCarol`: 9920001…9921601 in steps of 100 (`utils/xmas-gate.js`).
    public static func isCarol(_ topicID: Int?) -> Bool {
        guard let id = topicID else { return false }
        return id >= 9_920_001 && id <= 9_921_601 && (id - 9_920_001) % 100 == 0
    }

    /// `fromNodes`: badge per stop from `得徽章「…」`, the choice stop from 「跟哪个幽灵走」.
    public static func badgeStops(_ nodes: [PlayNode]) -> (badges: [Int: String], choice: Int?) {
        var out: [Int: String] = [:]
        var choice: Int?
        for node in nodes {
            let hook = node.hookText ?? ""
            if let range = hook.range(of: #"得徽章「(.+?)」"#, options: .regularExpression) {
                out[node.id] = String(hook[range]).replacingOccurrences(of: "得徽章「", with: "").replacingOccurrences(of: "」", with: "")
            } else if hook.contains("跟哪个幽灵走") {
                choice = node.id
            }
        }
        return (out, choice)
    }

    /// `shortName`: 终点站「终点 · X · …」→ X.
    public static func shortName(_ name: String?) -> String {
        let trimmed = (name ?? "").replacingOccurrences(of: #"^终点 · "#, with: "", options: .regularExpression)
        return trimmed.components(separatedBy: " · ").first ?? trimmed
    }

    /// `serial`: No.10000–99999 and XXXX-XXXX from an alphabet without 0/O/1/I. `random` is injectable for tests.
    public static func serial(random: () -> Double = { Double.random(in: 0..<1) }) -> (no: String, code: String) {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let code = (0..<8).map { _ in String(alphabet[Int(random() * Double(alphabet.count)) % alphabet.count]) }.joined()
        let number = 10_000 + Int(random() * 90_000) % 90_000
        return ("No.\(number)", String(code.prefix(4)) + "-" + String(code.suffix(4)))
    }

    /// `dateLabel`: yyyy.MM.dd in the device calendar.
    public static func dateLabel(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d.%02d.%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// `finaleModel` for one run. `stored` is the card this run already got (same number on reopen).
    public static func make(topicID: Int?, topicName: String?, nodes: [PlayNode], stored: (no: String, code: String, date: String)?,
                            now: Date = Date(), random: () -> Double = { Double.random(in: 0..<1) }) -> PlayXmasFinale {
        let info = badgeStops(nodes)
        let tiles: [Tile] = nodes.filter { $0.id != info.choice }.map { node in
            let own = !(node.photoURL ?? "").isEmpty
            let stopImage = (node.imageURL ?? "").components(separatedBy: ",").first.flatMap { $0.isEmpty ? nil : $0 }
            let badge = info.badges[node.id]
            return Tile(id: node.id, name: shortName(node.name), imageURL: own ? node.photoURL : stopImage, own: own,
                        badge: badge, earned: badge != nil && node.done == true)
        }
        // 「城瘾 · 城市 · 路线」: parts ≥ 3 give the city and the route.
        let parts = (topicName ?? "").components(separatedBy: " · ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let city = parts.count >= 3 ? parts[1] : nil
        let route = parts.count >= 3 ? parts.dropFirst(2).joined(separator: " · ") : (topicName ?? "")
        let carol = isCarol(topicID)
        let fresh: (no: String, code: String)? = carol || stored != nil ? nil : serial(random: random)
        let card: (no: String, code: String)? = carol ? nil : (stored.map { (no: $0.no, code: $0.code) } ?? fresh)
        return PlayXmasFinale(
            tiles: tiles, carol: carol, serial: card?.no, code: card?.code,
            date: stored?.date ?? dateLabel(now), city: city, route: route,
            stops: nodes.filter { $0.done == true }.count, shot: tiles.filter(\.own).count,
            badges: tiles.filter(\.earned).compactMap(\.badge))
    }
}
