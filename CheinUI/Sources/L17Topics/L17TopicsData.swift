import Foundation
import CheinDesign
import CheinRoute

// MARK: - Live data contract (L17Topics)
//
// The app registers `L17TopicsData` at launch (App/CheinDataL17TopicsLive.swift) and maps Core readers into the
// value types below. When nothing is registered (previews, CheinHost, tests) every page keeps its sample data.

/// One row of the income ledger (`api/user/balance/list`), already formatted for display.
public struct L17LiveIncomeRow: Sendable, Identifiable {
    public let id: String
    /// Source event type: 1 theme sales, 2 event share, 3 withdrawal, 4 returned, 5 invite / merchant referral.
    public let event: Int
    public let title: String
    /// Display date (zh and en), e.g. "12月3日" / "Dec 3".
    public let dateZH: String
    public let dateEN: String
    public let income: Bool
    /// Unsigned amount text, e.g. "23.40".
    public let amount: String

    public init(id: String, event: Int, title: String, dateZH: String, dateEN: String, income: Bool, amount: String) {
        self.id = id
        self.event = event
        self.title = title
        self.dateZH = dateZH
        self.dateEN = dateEN
        self.income = income
        self.amount = amount
    }
}

/// 账户收益 overview: balance (`api/user/info`), fund stages (`api/wallet/stages`) and this month's income rows.
public struct L17LiveEarnings: Sendable {
    public let balance: Double
    /// nil when the fund stages read failed or its amounts are unknown (shown as an em dash).
    public let withdrawable: Double?
    public let pending: Double?
    public let month: [L17LiveIncomeRow]
    /// Month label for the 本月收入明细 link, e.g. "12月" / "Dec".
    public let monthZH: String
    public let monthEN: String

    public init(balance: Double, withdrawable: Double?, pending: Double?, month: [L17LiveIncomeRow], monthZH: String, monthEN: String) {
        self.balance = balance
        self.withdrawable = withdrawable
        self.pending = pending
        self.month = month
        self.monthZH = monthZH
        self.monthEN = monthEN
    }
}

/// Income ledger filter, as the old screen's `WalletIncomeFilter` (all / creation / brand).
public enum L17LiveIncomeFilter: Int, Sendable {
    case all = 0
    case create = 1
    case brand = 2
}

public struct L17LiveIncomePage: Sendable {
    public let rows: [L17LiveIncomeRow]
    public let hasMore: Bool

    public init(rows: [L17LiveIncomeRow], hasMore: Bool) {
        self.rows = rows
        self.hasMore = hasMore
    }
}

/// One income source of the current month (`topic`, `activity`, `returned`, `invitation`, `other`).
public struct L17LiveSource: Sendable {
    public let key: String
    public let amount: Double

    public init(key: String, amount: Double) {
        self.key = key
        self.amount = amount
    }
}

/// Six-month income / withdrawal analysis built from the income ledger.
public struct L17LiveAnalysis: Sendable {
    /// Oldest first, six entries, "yyyy-MM".
    public let months: [String]
    public let income: [Double]
    public let withdraw: [Double]
    public let sources: [L17LiveSource]

    public init(months: [String], income: [Double], withdraw: [Double], sources: [L17LiveSource]) {
        self.months = months
        self.income = income
        self.withdraw = withdraw
        self.sources = sources
    }
}

/// A gameplay document (`informationList`).
public struct L17LiveDoc: Sendable, Identifiable {
    public let id: Int
    public let title: String
    public let summary: String
    public let time: String
    /// Plain-text paragraphs of the article body.
    public let paragraphs: [String]

    public init(id: Int, title: String, summary: String, time: String, paragraphs: [String]) {
        self.id = id
        self.title = title
        self.summary = summary
        self.time = time
        self.paragraphs = paragraphs
    }
}

/// A play template (game) from the template home or the shelf list.
public struct L17LiveGame: Sendable, Identifiable {
    public let id: Int
    public let title: String
    public let summary: String
    public let minutes: Int
    public let players: String
    public let difficulty: String
    public let uses: Int

    public init(id: Int, title: String, summary: String, minutes: Int, players: String, difficulty: String, uses: Int) {
        self.id = id
        self.title = title
        self.summary = summary
        self.minutes = minutes
        self.players = players
        self.difficulty = difficulty
        self.uses = uses
    }
}

/// A topic (theme) template from the public topic template catalog.
public struct L17LiveTheme: Sendable, Identifiable {
    public let id: Int
    /// Server template name; the shelf keys its curated themes by this name.
    public let name: String
    public let subtitle: String
    public let productType: Int
    public let minutes: Int
    public let chapters: Int
    public let games: Int

    public init(id: Int, name: String, subtitle: String, productType: Int, minutes: Int, chapters: Int, games: Int) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.productType = productType
        self.minutes = minutes
        self.chapters = chapters
        self.games = games
    }
}

@MainActor public protocol L17TopicsData: AnyObject {
    /// False when signed out; the earnings pages then show their signed-out state.
    var l17SignedIn: Bool { get }
    func l17Earnings() async -> CheinLoad<L17LiveEarnings>
    /// `page` starts at 1.
    func l17Income(filter: L17LiveIncomeFilter, page: Int) async -> CheinLoad<L17LiveIncomePage>
    func l17Analysis() async -> CheinLoad<L17LiveAnalysis>
    func l17GuideDocs() async -> CheinLoad<[L17LiveDoc]>
    func l17GuideGames() async -> CheinLoad<[L17LiveGame]>
    func l17ShelfGames() async -> CheinLoad<[L17LiveGame]>
    func l17ShelfThemes() async -> CheinLoad<[L17LiveTheme]>
}

// MARK: - Lane-side cache
//
// Lists that several L17 pages read through `L17Data` (docs, guide games, shelf games, themes). Set only when a live
// provider answered, so previews and tests keep the samples.
enum L17LiveCache {
    static var docs: [L17Doc]?
    static var guideTemplates: [L17Game]?
    static var shelfGames: [L17Game]?
    static var themes: [L17Theme]?
}

@MainActor enum L17Live {
    static var provider: L17TopicsData? { CheinData.resolve(L17TopicsData.self) }

    static func copy(_ text: String) -> CheinCopy { L17Copy(text, text) }

    static func income(_ row: L17LiveIncomeRow) -> L17Income {
        L17Income(id: row.id, event: row.event, title: copy(row.title), date: L17Copy(row.dateZH, row.dateEN), income: row.income, amount: row.amount)
    }

    static func doc(_ live: L17LiveDoc) -> L17Doc {
        L17Doc(
            id: "info-\(live.id)",
            title: copy(live.title),
            summary: copy(live.summary),
            time: copy(live.time),
            blocks: live.paragraphs.map { L17Block.paragraph(copy($0)) }
        )
    }

    /// A guide card for a live game. A curated sample with the same title keeps its group and symbol.
    static func game(_ live: L17LiveGame, samples: [L17Game]) -> L17Game {
        let curated: L17Game? = samples.first(where: { $0.title.zh == live.title })
        var short: CheinCopy = copy(live.summary)
        if let curated, live.summary.isEmpty || curated.short.zh == live.summary {
            short = curated.short
        }
        return L17Game(
            id: "live-\(live.id)",
            title: curated?.title ?? copy(live.title),
            short: short,
            group: curated?.group ?? "city",
            minutes: live.minutes > 0 ? live.minutes : (curated?.minutes ?? 0),
            people: live.players.isEmpty ? (curated?.people ?? copy("")) : copy(live.players),
            difficulty: live.difficulty.isEmpty ? (curated?.difficulty ?? copy("")) : copy(live.difficulty),
            uses: live.uses,
            symbol: curated?.symbol ?? "sparkles",
            lead: curated?.lead,
            rest: curated?.rest
        )
    }

    /// Shelf games keep the curated shelf order, group, symbol and copy; the server decides which are listed
    /// and supplies the use count and duration.
    static func shelf(_ live: [L17LiveGame], samples: [L17Game]) -> [L17Game] {
        var rows: [L17Game] = []
        for sample in samples {
            guard let match = live.first(where: { $0.title == sample.title.zh }) else { continue }
            var game = sample
            game.uses = match.uses
            if match.minutes > 0 { game.minutes = match.minutes }
            rows.append(game)
        }
        return rows
    }

    /// Curated themes the server lists keep their copy; server-only themes are added after them.
    static func themes(_ live: [L17LiveTheme], samples: [L17Theme]) -> [L17Theme] {
        var rows: [L17Theme] = []
        var used: Set<Int> = []
        for sample in samples {
            guard let match = live.first(where: { $0.name == sample.key }) else { continue }
            used.insert(match.id)
            var theme = sample
            if match.minutes > 0 { theme.minutes = match.minutes }
            if match.chapters > 0 { theme.chapters = match.chapters }
            if match.games > 0 { theme.games = match.games }
            rows.append(theme)
        }
        for match in live where !used.contains(match.id) {
            rows.append(L17Theme(
                id: "live-\(match.id)",
                key: match.name,
                title: copy(match.name),
                subtitle: copy(match.subtitle),
                kind: match.productType == 1 ? L17Copy("城市定向", "City Orienteering") : L17Copy("自由探索", "Free Explore"),
                productType: match.productType == 1 ? 1 : 2,
                minutes: match.minutes,
                chapters: match.chapters,
                games: match.games,
                author: L17Copy("城瘾", "Chein"),
                official: true,
                symbol: "map"
            ))
        }
        return rows
    }

    /// Short month label for "yyyy-MM".
    static func month(_ key: String) -> CheinCopy {
        let parts = key.split(separator: "-")
        guard parts.count == 2, let month = Int(parts[1]), (1...12).contains(month) else { return copy(key) }
        let en = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][month - 1]
        return L17Copy("\(month)月", en)
    }

    static func source(_ key: String) -> CheinCopy {
        switch key {
        case "topic": return L17Copy("主题售卖", "Theme sales")
        case "activity": return L17Copy("活动分润", "Event revenue share")
        case "returned": return L17Copy("提现退回", "Returned withdrawals")
        case "invitation": return L17Copy("邀请奖励", "Invite rewards")
        default: return L17Copy("其他", "Other")
        }
    }
}
