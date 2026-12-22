import CheinDesign
import Foundation

#if DEBUG
/// QA-290 (R16): the gameplay fixture world's 票夹 (`data.tickets`, ids `k1`…`k3`) as wallet tickets, so a tester on
/// `--fixture-world` sees the fixture's tickets and can start a play from them. Debug only; the app wraps its live
/// provider with these rows while the fixture world is installed. Ticket ids stay the fixture's string ids.
public enum L13FixtureTickets {
    /// `records`: the fixture's raw ticket records (`id`, `title`, `when`, `status`). `orders`: its order records, matched
    /// to a ticket by title. `themes`: fixture theme ids; an open ticket opens theme `i % count` on 开始游戏.
    public static func tickets(records: [[String: String]], orders: [[String: String]] = [], themes: [String] = []) -> [L13Ticket] {
        records.enumerated().compactMap { index, record in
            guard let id = record["id"], !id.isEmpty else { return nil }
            let title = record["title"] ?? id
            let status = record["status"] ?? ""
            let used = status == "已使用" || status == "已完成"
            let order = orders.first { ($0["title"] ?? "").hasPrefix(title) }?["id"] ?? ""
            var play: [String: String] = [:]
            if !used, !themes.isEmpty { play["theme"] = themes[index % themes.count] }
            return L13Ticket(
                id: id,
                title: CheinCopy(zh: title, en: title),
                subtitle: CheinCopy(zh: record["when"] ?? "", en: record["when"] ?? ""),
                tag: status.isEmpty ? nil : CheinCopy(zh: status, en: used ? "Used" : "Ready"),
                expiry: nil,
                tone: used ? .mute : .ok,
                team: nil,
                orderID: order,
                locked: false,
                completed: used,
                noGame: themes.isEmpty,
                play: play
            )
        }
    }

    /// True for a ticket id that came from the fixture (string, starts with a letter); live registration ids are digits.
    public static func isFixtureID(_ id: String) -> Bool {
        guard let first = id.unicodeScalars.first else { return false }
        return CharacterSet.letters.contains(first)
    }
}
#endif
