import Foundation
import SwiftUI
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
    /// Unsigned amount text, e.g. "23.40"; empty when the server sent no amount (the row then shows none).
    public let amount: String
    /// The row's currency code as the server sent it (`CNY`, `USD`); nil when it sent none.
    public let currency: String?

    public init(id: String, event: Int, title: String, dateZH: String, dateEN: String, income: Bool, amount: String,
                currency: String? = nil) {
        self.id = id
        self.event = event
        self.title = title
        self.dateZH = dateZH
        self.dateEN = dateEN
        self.income = income
        self.amount = amount
        self.currency = currency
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
    /// The balance's currency code as the server sent it; nil when it sent none.
    public let currency: String?
    /// False when the server sent no balance (`balance` is then 0 and the page shows a dash).
    public let balanceSent: Bool

    public init(balance: Double, withdrawable: Double?, pending: Double?, month: [L17LiveIncomeRow], monthZH: String, monthEN: String,
                currency: String? = nil, balanceSent: Bool = true) {
        self.balance = balance
        self.withdrawable = withdrawable
        self.pending = pending
        self.month = month
        self.monthZH = monthZH
        self.monthEN = monthEN
        self.currency = currency
        self.balanceSent = balanceSent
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
    /// The currency the figures are in (the ledger's, `CNY` first); nil when the rows name none.
    public let currency: String?

    public init(months: [String], income: [Double], withdraw: [Double], sources: [L17LiveSource], currency: String? = nil) {
        self.months = months
        self.income = income
        self.withdraw = withdraw
        self.sources = sources
        self.currency = currency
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
    /// Server rating text (`api/template/info`); nil when the read omitted it.
    public let rating: String?
    /// Detail fields of `api/template/info`. Empty when the read omitted them; the page then leaves the section out.
    public let rules: [String]
    /// Check method name (`validationMethod`), nil when not sent.
    public let method: String?
    /// Stop prompt (`questionName`), nil when not sent.
    public let question: String?
    /// Scenes (`usageLocation`) and materials (`requiredMaterials`).
    public let scenes: [String]
    /// English names of `scenes`, item by item; an empty or missing item shows the server value.
    public let scenesEN: [String]
    public let materials: [String]

    public init(id: Int, title: String, summary: String, minutes: Int, players: String, difficulty: String, uses: Int, rating: String? = nil,
                rules: [String] = [], method: String? = nil, question: String? = nil, scenes: [String] = [], scenesEN: [String] = [],
                materials: [String] = []) {
        self.id = id
        self.title = title
        self.summary = summary
        self.minutes = minutes
        self.players = players
        self.difficulty = difficulty
        self.uses = uses
        self.rating = rating
        self.rules = rules
        self.method = method
        self.question = question
        self.scenes = scenes
        self.scenesEN = scenesEN
        self.materials = materials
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

/// One row of 我的项目 (`api/project/my`, `CreatorContentProject`).
public struct L17LiveProject: Sendable, Identifiable {
    /// Server source id.
    public let id: Int
    /// "topic", "activity" or "template".
    public let kind: String
    public let title: String
    /// Server state code: draft, pending, notStarted, running, completed, offline, rejected (nil = unknown).
    public let state: String?
    /// Server state label, shown when the code is unknown.
    public let stateText: String
    /// Display window, already formatted (may be empty).
    public let when: String
    public let address: String?
    public let signups: Int
    public let views: Int
    /// Join card with a pending chapter invite (`projectTypeText` 受邀).
    public let invite: Bool
    /// The row's cover (`L17LiveCover.address` of the server's `cover`); nil draws the symbol tile.
    public let cover: String?
    /// `when` in English (`L17LiveWhen`); nil uses `when`.
    public let whenEN: String?
    /// False when the server sent no sign-up / view count: the page leaves the figure out (never 0).
    public let signupsKnown: Bool
    public let viewsKnown: Bool

    public init(id: Int, kind: String, title: String, state: String?, stateText: String, when: String, address: String?, signups: Int, views: Int, invite: Bool,
                cover: String? = nil, whenEN: String? = nil, signupsKnown: Bool = true, viewsKnown: Bool = true) {
        self.id = id
        self.kind = kind
        self.title = title
        self.state = state
        self.stateText = stateText
        self.when = when
        self.address = address
        self.signups = signups
        self.views = views
        self.invite = invite
        self.cover = cover
        self.whenEN = whenEN
        self.signupsKnown = signupsKnown
        self.viewsKnown = viewsKnown
    }
}

/// The date line of a live 我的项目 row in the approved forms: a route's days `12月13日 – 1月31日` / `Dec 13 – Jan 31`
/// (no year, China days as sent); an event's start `12月12日 19:30` / `Dec 12, 19:30`, with its end `19:30—21:30` on
/// the same day. The server's times are China time; an event's time is shown in `zone` (the phone's). A day without a
/// time (or 00:00) gets no time. Unreadable values and an end without a start are left out.
public enum L17LiveWhen {
    static let china: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
    private static let months: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    /// The moment and whether it carries a time; nil for an unreadable value.
    static func parse(_ raw: String?) -> (date: Date, timed: Bool)? {
        let text: String = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "T", with: " ")
        guard text.count >= 10 else { return nil }
        let dayPart: String = String(text.prefix(10))
        let rest: String = String(text.dropFirst(10)).trimmingCharacters(in: .whitespaces)
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = china
        format.dateFormat = "yyyy-MM-dd"
        guard let day: Date = format.date(from: dayPart) else { return nil }
        guard rest.count >= 5 else { return (day, false) }
        let clock: String = String(rest.prefix(5))
        format.dateFormat = "yyyy-MM-dd HH:mm"
        guard clock != "00:00", let instant: Date = format.date(from: dayPart + " " + clock) else { return (day, false) }
        return (instant, true)
    }

    static func day(_ date: Date, zone: TimeZone) -> (zh: String, en: String) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts: DateComponents = calendar.dateComponents([.month, .day], from: date)
        let month: Int = parts.month ?? 1
        let dayOfMonth: Int = parts.day ?? 1
        return ("\(month)月\(dayOfMonth)日", "\(months[max(0, min(11, month - 1))]) \(dayOfMonth)")
    }

    static func clock(_ date: Date, zone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts: DateComponents = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    public static func label(start: String?, end: String?, kind: String, zone: TimeZone) -> (zh: String, en: String) {
        guard let first = parse(start) else { return ("", "") }
        let last: (date: Date, timed: Bool)? = parse(end)
        // A route's window is days; an event's untimed start is a day too.
        guard kind == "activity", first.timed else {
            let a: (zh: String, en: String) = day(first.date, zone: china)
            guard let last else { return a }
            let b: (zh: String, en: String) = day(last.date, zone: china)
            if a == b || last.date < first.date { return a }
            return ("\(a.zh) – \(b.zh)", "\(a.en) – \(b.en)")
        }
        let a: (zh: String, en: String) = day(first.date, zone: zone)
        let t1: String = clock(first.date, zone: zone)
        guard let last, last.date > first.date else { return ("\(a.zh) \(t1)", "\(a.en), \(t1)") }
        let b: (zh: String, en: String) = day(last.date, zone: last.timed ? zone : china)
        guard last.timed else {
            if a == b { return ("\(a.zh) \(t1)", "\(a.en), \(t1)") }
            return ("\(a.zh) \(t1) – \(b.zh)", "\(a.en), \(t1) – \(b.en)")
        }
        let t2: String = clock(last.date, zone: zone)
        if a == b { return ("\(a.zh) \(t1)—\(t2)", "\(a.en), \(t1)—\(t2)") }
        return ("\(a.zh) \(t1) – \(b.zh) \(t2)", "\(a.en), \(t1) – \(b.en), \(t2)")
    }

    /// The same line at the place (`CheinPlaceTime`): with a known `timezone`, times are the server's UTC moments (else
    /// the China text) written in the place's zone, and an event gets the zone's short name when it differs from the
    /// phone's (`zone`). A day without a time stays the day as sent. Without a known zone: today's line.
    public static func label(start: String?, end: String?, kind: String, zone: TimeZone, place: L17LivePlace?) -> (zh: String, en: String) {
        guard let place, let local: TimeZone = CheinPlaceTime.zone(place.timezone) else {
            return label(start: start, end: end, kind: kind, zone: zone)
        }
        guard let first: (date: Date, timed: Bool) = resolve(start, utc: place.startAtUtc) else { return ("", "") }
        let last: (date: Date, timed: Bool)? = resolve(end, utc: place.endAtUtc)
        let text: (zh: String, en: String) = placeLine(first: first, last: last, kind: kind, local: local)
        guard kind == "activity", first.timed, CheinPlaceTime.needsZoneName(place: local, phone: zone, at: first.date) else { return text }
        let name: String = CheinPlaceTime.shortName(local, at: first.date)
        return ("\(text.zh) \(name)", "\(text.en) \(name)")
    }

    /// A timed value at its UTC moment when the server sent a readable one; a day without a time stays that day.
    static func resolve(_ raw: String?, utc: String?) -> (date: Date, timed: Bool)? {
        let text: (date: Date, timed: Bool)? = parse(raw)
        if let text, !text.timed { return text }
        if let instant: Date = CheinPlaceTime.utcMoment(utc) { return (instant, true) }
        return text
    }

    private static func placeLine(first: (date: Date, timed: Bool), last: (date: Date, timed: Bool)?, kind: String,
                                  local: TimeZone) -> (zh: String, en: String) {
        guard kind == "activity", first.timed else {
            let a: (zh: String, en: String) = day(first.date, zone: first.timed ? local : china)
            guard let last else { return a }
            let b: (zh: String, en: String) = day(last.date, zone: last.timed ? local : china)
            if a == b || last.date < first.date { return a }
            return ("\(a.zh) – \(b.zh)", "\(a.en) – \(b.en)")
        }
        let a: (zh: String, en: String) = day(first.date, zone: local)
        let t1: String = clock(first.date, zone: local)
        guard let last, last.date > first.date else { return ("\(a.zh) \(t1)", "\(a.en), \(t1)") }
        let b: (zh: String, en: String) = day(last.date, zone: last.timed ? local : china)
        guard last.timed else {
            if a == b { return ("\(a.zh) \(t1)", "\(a.en), \(t1)") }
            return ("\(a.zh) \(t1) – \(b.zh)", "\(a.en), \(t1) – \(b.en)")
        }
        let t2: String = clock(last.date, zone: local)
        if a == b { return ("\(a.zh) \(t1)—\(t2)", "\(a.en), \(t1)—\(t2)") }
        return ("\(a.zh) \(t1) – \(b.zh) \(t2)", "\(a.en), \(t1) – \(b.en), \(t2)")
    }
}

/// A 我的项目 row's place time as the server may send it (`timezone`, `startAtUtc`, `endAtUtc`); every field nil when unknown.
public struct L17LivePlace: Sendable, Equatable {
    /// IANA zone name of the place.
    public let timezone: String?
    public let startAtUtc: String?
    public let endAtUtc: String?

    public init(timezone: String?, startAtUtc: String?, endAtUtc: String?) {
        self.timezone = timezone
        self.startAtUtc = startAtUtc
        self.endAtUtc = endAtUtc
    }
}

/// A ledger row's day: 今天 / 昨天, else `12月3日` / `Dec 3` (no time, no year), as the approved rows write it. A time is
/// shown in `zone` (the phone's); a day without a time is that day as sent (China). Nil date: no label.
public enum L17LiveDay {
    private static let months: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    public static func label(_ date: Date?, timed: Bool, now: Date = Date(), zone: TimeZone = .current) -> (zh: String, en: String) {
        guard let date else { return ("", "") }
        var local = Calendar(identifier: .gregorian)
        local.timeZone = zone
        var own = Calendar(identifier: .gregorian)
        own.timeZone = timed ? zone : L17LiveWhen.china
        let day: DateComponents = own.dateComponents([.year, .month, .day], from: date)
        let today: DateComponents = local.dateComponents([.year, .month, .day], from: now)
        let before: Date = local.date(byAdding: .day, value: -1, to: now) ?? now
        let yesterday: DateComponents = local.dateComponents([.year, .month, .day], from: before)
        func same(_ a: DateComponents, _ b: DateComponents) -> Bool { a.year == b.year && a.month == b.month && a.day == b.day }
        if same(day, today) { return ("今天", "Today") }
        if same(day, yesterday) { return ("昨天", "Yesterday") }
        let month: Int = day.month ?? 1
        let dayOfMonth: Int = day.day ?? 1
        return ("\(month)月\(dayOfMonth)日", "\(months[max(0, min(11, month - 1))]) \(dayOfMonth)")
    }
}

/// Parts of a line joined with ` · `; empty parts are left out (never a leftover dot).
public enum L17LiveJoin {
    public static func line(_ parts: [String]) -> String {
        parts.map { (part: String) -> String in part.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { (part: String) -> Bool in !part.isEmpty }
            .joined(separator: " · ")
    }
}

/// A picture address as the topic reads take theirs: the first `https://` picture of a `,` / `;` list, trimmed.
/// Blank text, a relative path or anything else that is not a usable address: nil.
public enum L17LiveCover {
    public static func address(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let parts: [String] = raw.split(whereSeparator: { (c: Character) -> Bool in c == "," || c == ";" })
            .map { (part: Substring) -> String in part.trimmingCharacters(in: .whitespacesAndNewlines) }
        return parts.first { (part: String) -> Bool in
            guard part.lowercased().hasPrefix("https://"), let url = URL(string: part), let host = url.host else { return false }
            return !host.isEmpty
        }
    }
}

/// A my-project write, sent through the app's `MyProjectMutating` (the old list's writer).
public enum L17LiveProjectAction: Sendable {
    /// 上架 / 下架 for a topic or activity.
    case setOnline(kind: String, id: Int, online: Bool)
    case cancelActivity(id: Int)
    case delete(kind: String, id: Int)
    case deleteTemplate(id: Int)
    /// 广场 上架 / 下架 for a play template.
    case setTemplateLibrary(id: Int, published: Bool)
}

public enum L17LiveWriteResult: Sendable {
    case done
    case failed(message: String)
    /// The write is gated in this build (or for this account); nothing was sent.
    case unavailable
}

// MARK: - 我的项目: review record, appeal, 另存为模板, 提交广场

/// One row of a project's review record (`api/audit/timeline`).
public struct L17LiveAuditRow: Sendable, Identifiable, Equatable {
    public let id: String
    /// SUBMIT, APPROVE, REJECT, REVERT or CANCEL; nil for a problem the reviewer named on one part.
    public let action: String?
    /// The round: SUBMIT, REPORT or APPEAL.
    public let round: String
    /// The reviewer's reasons and the time, as the server wrote them; empty when it sent none.
    public let detail: String

    public init(id: String, action: String?, round: String, detail: String) {
        self.id = id
        self.action = action
        self.round = round
        self.detail = detail
    }
}

/// What the page says under the record after a step of the appeal.
public enum L17LiveAppealNote: Sendable, Equatable {
    /// The receipt names this appeal.
    case confirmed
    /// Sent, but its answer is not known yet: read the receipt before anything else.
    case unconfirmed
    /// The receipt could not be read.
    case readFailed
    /// The server refused; its own sentence when it sent one.
    case refused(message: String?)
    /// The appeal could not be kept on this device; nothing more is sent.
    case storageFailed
    /// A picture was not attached; the server's sentence when it sent one.
    case imageFailed(message: String?)
}

/// A review record and its appeal, as they stand after a read or a step.
public struct L17LiveAudit: Sendable, Equatable {
    public let rows: [L17LiveAuditRow]
    /// SUBMITTED, REVIEWING, ACCEPTED, REJECTED or WITHDRAWN as the server sent it; nil without an appeal.
    public let appealState: String?
    /// The server allows an appeal and none is on its way or made.
    public let canAppeal: Bool
    public let canAddImages: Bool
    public let imageSlots: Int
    public let attachments: Int
    /// An appeal was sent without a known answer: only its receipt is read, nothing is sent again.
    public let pending: Bool
    public let uploading: Bool
    public let note: L17LiveAppealNote?

    public init(rows: [L17LiveAuditRow], appealState: String?, canAppeal: Bool, canAddImages: Bool, imageSlots: Int,
                attachments: Int, pending: Bool, uploading: Bool, note: L17LiveAppealNote?) {
        self.rows = rows
        self.appealState = appealState
        self.canAppeal = canAppeal
        self.canAddImages = canAddImages
        self.imageSlots = imageSlots
        self.attachments = attachments
        self.pending = pending
        self.uploading = uploading
        self.note = note
    }
}

/// One step of the review sheet.
public enum L17LiveAppealStep: Sendable {
    case read
    /// Picked pictures, as the picker gave them; the app makes them JPEG.
    case addImages([Data])
    case removeImage(Int)
    case dismissImageProblem
    case submit(reason: String)
    /// Read the receipt of the appeal that was sent.
    case receipt
}

/// The answer to 另存为模板 and 提交广场.
public enum L17LiveSaveResult: Sendable, Equatable {
    /// The server confirmed it, or a read after an unclear answer shows it.
    case done
    /// The server refused; its own sentence when it sent one.
    case refused(message: String?)
    /// Nothing was sent (a read before it failed, or the row no longer allows it).
    case failed
    /// Sent without a known answer; the next tap reads first and sends again only when the read shows nothing.
    case unconfirmed
    /// Not in this build or for this account.
    case unavailable
}

/// 我的项目's review record and appeal (`api/audit/timeline`, `api/audit/appeal`, `api/audit/appeal/receipt`),
/// 另存为模板 (`api/template/topic-template/save-as`) and 提交广场 (`api/template/{id}/market-submit`).
/// China host only; a build without it registers nothing and the pages hide the entries.
@MainActor public protocol L17ProjectReviewData: AnyObject {
    /// `kind`: topic, activity or template; `state`: the row's server state (rejected, offline …).
    func l17ReviewOffered(kind: String, id: Int, state: String) -> Bool
    func l17Review(kind: String, id: Int, state: String, step: L17LiveAppealStep) async -> CheinLoad<L17LiveAudit>
    /// The reason saved with the appeal (a draft or the one sent); empty when none.
    func l17AppealReason(kind: String, id: Int, state: String) -> String
    var l17SaveAsTemplateOpen: Bool { get }
    func l17SaveAsTemplate(topicID: Int) async -> L17LiveSaveResult
    /// The template is approved and not on the plaza (or was sent back), as the last read of 我的模板 says.
    func l17MarketSubmitOffered(templateID: Int) -> Bool
    func l17MarketSubmit(templateID: Int) async -> L17LiveSaveResult
}

public struct L17LiveStop: Sendable {
    public let name: String
    public let address: String
    public let game: String
    public let minutes: Int
    /// Server node id (`TopicNode.id`); 0 when the source has none (theme templates).
    public let nodeID: Int

    public init(name: String, address: String, game: String, minutes: Int, nodeID: Int = 0) {
        self.name = name
        self.address = address
        self.game = game
        self.minutes = minutes
        self.nodeID = nodeID
    }
}

public struct L17LiveChapter: Sendable, Identifiable {
    public let id: Int
    public let title: String
    public let story: String
    public let stops: [L17LiveStop]
    /// Server chapter time (`totalTime`) in minutes; nil when not sent.
    public let minutes: Int?
    /// First chapter picture (`imgArr`); nil when none.
    public let coverURL: String?
    /// QA-207: the server keeps this chapter locked for the viewer (chapter `locked`, or past `unlockedChapterCount`
    /// while `storyLocked`, without a ticket). Its story arrives empty and the row shows the lock.
    public let locked: Bool

    public init(id: Int, title: String, story: String, stops: [L17LiveStop], minutes: Int? = nil, coverURL: String? = nil, locked: Bool = false) {
        self.id = id
        self.title = title
        self.story = story
        self.stops = stops
        self.minutes = minutes
        self.coverURL = coverURL
        self.locked = locked
    }
}

/// One sellable session of a topic detail (`tickets[]`).
public struct L17LiveTicket: Sendable, Identifiable, Equatable {
    public let id: Int
    public let name: String
    /// Yuan, rounded up; 0 when free or unknown.
    public let price: Int
    /// Server start / end text, already joined; empty when the row has none.
    public let time: String
    public let remaining: Int?
    public let soldOut: Bool

    public init(id: Int, name: String, price: Int, time: String, remaining: Int?, soldOut: Bool) {
        self.id = id
        self.name = name
        self.price = price
        self.time = time
        self.remaining = remaining
        self.soldOut = soldOut
    }
}

/// A public topic (`api/topic/list` row or `api/topic/info-to-user` detail).
public struct L17LiveTopic: Sendable, Identifiable {
    public let id: Int
    public let title: String
    public let subtitle: String
    /// 1 city orienteering, otherwise free explore.
    public let productType: Int
    /// Lowest ticket price in yuan (rounded up); 0 when free or unknown.
    public let price: Int
    public let minutes: Int
    public let stops: Int
    public let sold: Int
    public let rating: Double
    public let author: String
    public let place: String
    /// Empty for list rows.
    public let chapters: [L17LiveChapter]
    public let soldOut: Bool
    public let ended: Bool
    public let signedUp: Bool
    /// Server cover (`imgUrl` / `imgArr`); nil when none.
    public let coverURL: String?
    /// Self-play (自助开玩) price in yuan; nil when the topic has no self-play. Empty for list rows.
    public let selfPlayPrice: Int?
    /// Empty for list rows.
    public let tickets: [L17LiveTicket]
    /// Route length in km (`totalMileage`); 0 when the server sends none.
    public let km: Double

    public init(id: Int, title: String, subtitle: String, productType: Int, price: Int, minutes: Int, stops: Int, sold: Int, rating: Double, author: String, place: String, chapters: [L17LiveChapter], soldOut: Bool, ended: Bool, signedUp: Bool, coverURL: String? = nil, selfPlayPrice: Int? = nil, tickets: [L17LiveTicket] = [], km: Double = 0) {
        self.km = km.isFinite ? max(km, 0) : 0
        self.coverURL = coverURL
        self.selfPlayPrice = selfPlayPrice
        self.tickets = tickets
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.productType = productType
        self.price = price
        self.minutes = minutes
        self.stops = stops
        self.sold = sold
        self.rating = rating
        self.author = author
        self.place = place
        self.chapters = chapters
        self.soldOut = soldOut
        self.ended = ended
        self.signedUp = signedUp
    }
}

/// 复制为新模板 of one of my own templates.
public enum L17TemplateCopyResult: Sendable, Equatable {
    /// The new draft's member-template id.
    case copied(id: Int)
    /// The source could not be read: nothing was made.
    case sourceUnavailable
    /// The server refused: nothing was made.
    case rejected
    /// Sent without a known answer: a copy may exist, so it is not sent again.
    case unconfirmed
}

/// The answer to 用这个模板 (`L17TopicsData.l17UseTheme`).
public enum L17ThemeUseResult: Sendable, Equatable {
    /// The server made the draft (`data.topicId`), or this is the draft an earlier tap made.
    case copied(topicID: Int)
    /// Signed out: nothing was sent.
    case signIn
    /// The server refused; nothing was made. Its own sentence when it sent one.
    case refused(message: String?)
    /// Sent without a known answer (timeout, lost connection, 5xx, unreadable answer): a draft may exist.
    case unconfirmed
    /// The same copy is still on its way: nothing more was sent.
    case busy
}

/// Public topic template detail (`PublicTopicTemplateDetail`).
public struct L17LiveThemeDetail: Sendable {
    public let theme: L17LiveTheme
    public let author: String
    public let chapters: [L17LiveChapter]

    public init(theme: L17LiveTheme, author: String, chapters: [L17LiveChapter]) {
        self.theme = theme
        self.author = author
        self.chapters = chapters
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
    /// 我的项目 rows of one tab ("topic", "activity", "template").
    func l17MyProjects(kind: String) async -> CheinLoad<[L17LiveProject]>
    func l17ProjectAction(_ action: L17LiveProjectAction) async -> L17LiveWriteResult
    /// True once the app has a my-project writer; while false the pages offer no card write (each would end in
    /// "not available").
    var l17ProjectWrites: Bool { get }
    /// True when 取消活动 (a refund) may be sent: China only, behind the refund switch.
    var l17CancelActivity: Bool { get }
    /// Public topic catalog (主题 tickets list).
    func l17Topics() async -> CheinLoad<[L17LiveTopic]>
    func l17Topic(id: Int) async -> CheinLoad<L17LiveTopic>
    /// The account's own ended runs of a topic, newest first; `before` continues from `L17LiveRunPage.next`.
    func l17Runs(topicID: Int, before: Int?) async -> CheinLoad<L17LiveRunPage>
    /// Play template detail. Library templates and own templates have separate numbers: `own` reads one of my own
    /// templates (`api/template/myinfo`, the member-template id), otherwise the public library (`api/template/info`).
    /// `.empty`: nothing there, or (own) the server refused its author a taken-down, unapproved or in-review template;
    /// `.failed`: no answer.
    func l17Game(id: Int, own: Bool) async -> CheinLoad<L17LiveGame>
    /// The signed-in account (nil signed out). When it changes, the lane drops what it kept of the last one.
    var l17AccountKey: String? { get }
    /// 复制为新模板: one of my own templates (member-template id) copied into a new draft of mine.
    func l17CopyTemplate(id: Int) async -> L17TemplateCopyResult
    /// Public topic template detail.
    func l17Theme(id: Int) async -> CheinLoad<L17LiveThemeDetail>
    /// 用这个模板 can reach the server in this build (`api/template/topic-template/use`).
    var l17ThemeUseOpen: Bool { get }
    /// 用这个模板: the server copies the theme into a draft of this account. One copy per intent: a second call while
    /// one runs answers `.busy`, after a lost answer it asks again for the same copy, after a copy it hands that draft back.
    func l17UseTheme(id: Int) async -> L17ThemeUseResult
    /// The app's free self-play sign-up for a topic `l17Topic` read; nil while it can't open (signed out, not
    /// free, not approved). It owns its navigation, so the lane presents it as a sheet.
    func l17SelfPlayPage(topicID: Int) -> AnyView?
    /// Why this account can't sign up when `l17SelfPlayPage` is nil (the server's rule, e.g. merchants); nil when unknown.
    func l17SelfPlayRefusal(topicID: Int) -> CheinCopy?
    /// Self-play can open for this topic: signed in, `l17SelfPlayPage` would open now (server switch, approval and role
    /// all say yes); signed out, self-play is on sale at all. When it says no, the topic offers no self-play button.
    func l17SelfPlayOpens(topicID: Int) -> Bool
    /// US: what the main button of a route `l17Topic` read offers. Read while drawing, so a pass that becomes available
    /// or is bought changes the button.
    func l17StartOffer(topicID: Int) -> L17StartOffer
    /// US: "Included in Chein Pass" stands where a price would.
    func l17PassIncluded(topicID: Int) -> Bool
    /// US: the pass sold through Apple is active for this member.
    var l17PassHeld: Bool { get }
    /// Creates the order without name and phone. One order per intent; a repeat after a lost answer is safe.
    func l17Start(topicID: Int) async -> L17StartOutcome
    /// The route after `.opened`; it owns its navigation, so the lane presents it as a sheet.
    func l17StartedPage(topicID: Int) -> AnyView?
}

public extension L17TopicsData {
    /// Conformers without accounts keep one lane cache.
    var l17AccountKey: String? { nil }
    /// Conformers without the copy make nothing.
    func l17CopyTemplate(id: Int) async -> L17TemplateCopyResult { .sourceUnavailable }
    var l17ProjectWrites: Bool { false }
    var l17CancelActivity: Bool { false }
    func l17Runs(topicID: Int, before: Int?) async -> CheinLoad<L17LiveRunPage> { .empty }
    func l17SelfPlayPage(topicID: Int) -> AnyView? { nil }
    func l17SelfPlayRefusal(topicID: Int) -> CheinCopy? { nil }
    func l17SelfPlayOpens(topicID: Int) -> Bool { false }
    /// Conformers without the copy draw no 用这个模板 on a live theme.
    var l17ThemeUseOpen: Bool { false }
    func l17UseTheme(id: Int) async -> L17ThemeUseResult { .unconfirmed }
}

/// 举报 of a library play template (mini-program `templatedetail.js` reportTemplate, `POST api/template/report`): the
/// app's shared report sheet, which reads the platform's reasons, sends one report per intent and says done, refused
/// (with the server's sentence), not confirmed or sign in. A provider without it draws no 举报 on a live page.
@MainActor public protocol L17TemplateReportData: AnyObject {
    /// The report sheet for library template `id`; nil when it can't be sent now.
    func l17TemplateReportPage(id: Int, title: String) -> AnyView?
}

@MainActor enum L17TemplateReport {
    /// The live provider when it also reports templates. A DEBUG `@live` sample does not: 举报 stays hidden.
    static var provider: L17TemplateReportData? { L17Live.provider as? L17TemplateReportData }

    /// A live 举报 row is drawn only for a library template (never my own), with a provider that sends it.
    static func offered(live: Bool, libraryID: String?, mine: Bool, hasProvider: Bool) -> Bool {
        guard live, !mine, hasProvider, let libraryID, let id = Int(libraryID), id > 0 else { return false }
        return true
    }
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
    /// My-project rows by tab kind; `L17Data.projects` reads their union.
    static var projects: [String: [L17Project]] = [:]
    /// Server source id and kind of a live my-project card (`live-<kind>-<id>`).
    static var projectRefs: [String: (kind: String, id: Int)] = [:]
    /// Topics read from the catalog or a detail, by lane id (`live-<id>`).
    static var topics: [String: L17Topic] = [:]
    static var topicOrder: [String] = []
    /// Live topic states (sold-out / ended / applied) by lane id.
    static var topicStates: [String: String] = [:]
    /// Self-play price (yuan) of a live topic detail with self-play on, by lane id.
    static var selfPlayPrices: [String: Int] = [:]
    /// Sessions of a live topic detail, by lane id.
    static var tickets: [String: [L17LiveTicket]] = [:]
    /// Chapters by owner key (topic `live-<id>`, theme id). `L17Data.chapters` reads `chaptersKey`'s entry.
    static var chapters: [String: [L17Chapter]] = [:]
    static var chaptersKey: String?
    /// What a live template read sent for the detail sections, by lane id (`L17Live.detail`).
    static var gameDetails: [String: L17GameDetail] = [:]
    /// Server picture URLs by lane id (topic `live-<id>`, chapter `live-<id>-ch<id>`).
    static var covers: [String: String] = [:]
    /// Server chapter minutes by chapter lane id.
    static var chapterMinutes: [String: Int] = [:]
    /// Server ids of shelf / guide games and themes whose lane id is a curated sample id.
    static var gameServerIDs: [String: Int] = [:]
    /// Themes read from the public topic template detail, by lane id.
    static var themeDetails: [String: L17Theme] = [:]
    /// Games by lane id: `live-<id>` read from the library (`api/template/info`), `live-template-<id>` one of my own
    /// (`api/template/myinfo`). The two never share an entry.
    static var games: [String: L17Game] = [:]
    /// Own templates drawn only from their 我的模板 row (title), not read: their stats are not known.
    static var gameSeeds: Set<String> = []
    static var themeServerIDs: [String: Int] = [:]

    static var hasProjects: Bool { !projects.isEmpty }

    /// The account the account's part was kept for (`l17AccountKey`); nil until a provider was first seen.
    private static var keptFor: String?? = nil

    /// The signed-in account changed: drop my projects, their refs and my own templates (`live-template-…`), so the
    /// next account never sees the last one's titles. Library reads stay. The first account seen drops nothing.
    static func fence(account: String?) {
        defer { keptFor = .some(account) }
        guard let previous = keptFor, previous != account else { return }
        projects = [:]
        projectRefs = [:]
        let own: (String) -> Bool = { (key: String) -> Bool in key.hasPrefix("live-template-") }
        games = games.filter { (entry: (key: String, value: L17Game)) -> Bool in !own(entry.key) }
        gameDetails = gameDetails.filter { (entry: (key: String, value: L17GameDetail)) -> Bool in !own(entry.key) }
        gameSeeds = []
    }

    /// Push params for L18 `topic-merchant-info` / `topic-merchant-apply` (wave 3 L18-merchant reads `topicId` /
    /// `nodeId`). `topicLaneID` must be a live topic (`live-<id>`); sample ids send nothing, so previews are unchanged
    /// and a live viewer without ids sees the page's missing-param state as before.
    static func merchantParams(topicLaneID: String?, node: L17Node? = nil) -> [String: String] {
        guard let topicLaneID, topics[topicLaneID] != nil || projectRefs[topicLaneID]?.kind == "topic",
              let topic: Int = L17Live.serverID(topicLaneID) else { return [:] }
        var params: [String: String] = ["topicId": String(topic)]
        if let node, node.serverNodeID > 0 { params["nodeId"] = String(node.serverNodeID) }
        return params
    }

    /// The id another lane receives in push params: the server id of a live item (`live-12` → `12`), else unchanged.
    static func wireID(_ laneID: String) -> String {
        guard laneID.hasPrefix("live-"), let last = laneID.split(separator: "-").last, Int(last) != nil else { return laneID }
        return String(last)
    }
}

@MainActor enum L17Live {
    /// The page state my own template opens in, from its row's server state: taken down (`offline`) opens with 重新上架,
    /// not approved (`rejected`) as such, anything else as mine.
    nonisolated static func ownTemplateState(_ serverState: String?) -> String {
        switch serverState {
        case "offline": return "off-shelf"
        case "rejected": return "rejected"
        default: return "mine"
        }
    }

    /// A 我的模板 row opens its page: my own template by its member-template id (`projectRefs`), with the row's title
    /// until the read answers (or when `myinfo` refuses its author a taken-down or unapproved one). Returns the lane id.
    static func openOwnTemplate(id: Int, title: CheinCopy) -> String {
        let laneID: String = "live-template-\(id)"
        L17LiveCache.projectRefs[laneID] = ("template", id)
        if L17LiveCache.games[laneID] == nil {
            L17LiveCache.games[laneID] = L17Game(id: laneID, title: title, short: CheinCopy(zh: "", en: ""), group: "city", minutes: 0,
                                                 people: CheinCopy(zh: "", en: ""), difficulty: CheinCopy(zh: "", en: ""),
                                                 uses: 0, symbol: "sparkles")
            L17LiveCache.gameSeeds.insert(laneID)
        }
        return laneID
    }

    static var provider: L17TopicsData? {
        #if DEBUG
        // A `@live` host state (L17LiveSample.swift): the live views with scripted answers.
        if let sample = sampleOverride { return sample }
        #endif
        let live: L17TopicsData? = CheinData.resolve(L17TopicsData.self)
        if let live { L17LiveCache.fence(account: live.l17AccountKey) }
        return live
    }
    /// True while a live provider is registered (signed-in app). The lane then never bridges to an old screen.
    static var isLive: Bool { provider != nil }
    /// Card writes (上架, 下架, 删除, 取消活动) reach the server; false without a provider or while the writer is gated.
    static var projectWrites: Bool { provider?.l17ProjectWrites ?? false }
    /// 取消活动 may be offered (writer installed, China, refund switch on).
    static var cancelActivity: Bool { provider?.l17CancelActivity ?? false }

    /// Numeric server id from a lane id (`live-12`, `live-topic-12`, `12`).
    nonisolated static func serverID(_ laneID: String?) -> Int? {
        guard let laneID else { return nil }
        if let value = Int(laneID), value > 0 { return value }
        if let last = laneID.split(separator: "-").last, laneID.hasPrefix("live-"), let value = Int(last), value > 0 { return value }
        return nil
    }

    /// The statuses `L17StatusCopy` has words for.
    static let knownStatuses: Set<String> = ["进行中", "报名中", "已上架", "审核中", "未通过", "草稿", "已下架", "已取消", "已结束", "未开始"]

    static func projectStatus(_ live: L17LiveProject) -> String {
        switch live.state {
        case "draft": return "草稿"
        case "pending": return "审核中"
        case "rejected": return "未通过"
        case "offline": return "已下架"
        case "completed": return "已结束"
        case "notStarted": return live.kind == "activity" ? "报名中" : "未开始"
        case "running":
            if live.kind == "template" { return "已上架" }
            return live.kind == "activity" ? "报名中" : "进行中"
        default:
            // A label we have our own words for (已取消, 进行中 …) keeps them; any other server text reads 状态未知 /
            // Status unknown, never the server's words (nor Chinese in English).
            let text: String = live.stateText.trimmingCharacters(in: .whitespacesAndNewlines)
            return knownStatuses.contains(text) ? text : "未知"
        }
    }

    static func project(_ live: L17LiveProject) -> L17Project {
        let laneID = "live-\(live.kind)-\(live.id)"
        let symbol: String
        switch live.kind {
        case "activity": symbol = "calendar"
        case "template": symbol = "sparkles"
        default: symbol = "map"
        }
        let status = projectStatus(live)
        return L17Project(
            id: laneID,
            kind: live.kind,
            title: copy(live.title),
            status: live.invite ? "招募中" : status,
            when: L17Copy(live.when, live.whenEN ?? live.when),
            address: live.address.map { copy($0) },
            signups: live.signups,
            views: live.views,
            invite: live.invite,
            market: live.kind == "template" ? (status == "已上架" ? "on" : "none") : "none",
            shortStatus: copy(status),
            price: 0,
            sold: live.signups,
            symbol: symbol,
            // A server address, or (scripted host rows) a bundled picture; anything else keeps the symbol tile.
            liveCover: L17LiveCover.address(live.cover) ?? L17Pic.usable(live.cover),
            signupsKnown: live.signupsKnown,
            viewsKnown: live.viewsKnown
        )
    }

    /// Chapters without a stop are dropped (pages index the first stop of a chapter).
    static func chapters(_ live: [L17LiveChapter], prefix: String) -> [L17Chapter] {
        live.filter { !$0.stops.isEmpty }.map { chapter in
            L17Chapter(
                id: "\(prefix)-ch\(chapter.id)",
                title: copy(chapter.title),
                story: copy(chapter.story),
                locked: chapter.locked,
                nodes: chapter.stops.enumerated().map { index, stop in
                    L17Node(
                        id: "\(prefix)-ch\(chapter.id)-n\(index)",
                        name: copy(stop.name),
                        address: copy(stop.address),
                        game: copy(stop.game),
                        gameID: "",
                        minutes: stop.minutes,
                        symbol: "mappin",
                        serverNodeID: stop.nodeID
                    )
                }
            )
        }
    }

    static func topic(_ live: L17LiveTopic) -> L17Topic {
        let free = live.productType != 1
        return L17Topic(
            id: "live-\(live.id)",
            title: copy(live.title),
            subtitle: copy(live.subtitle),
            type: free ? L17Copy("自由探索", "Free Explore") : L17Copy("城市定向", "City Orienteering"),
            price: live.price,
            hours: max(1, Int((Double(live.minutes) / 60).rounded(.up))),
            nodes: live.stops,
            sold: live.sold,
            rating: live.rating,
            author: copy(live.author),
            city: copy(city(live.place)),
            symbol: free ? "point.topleft.down.to.point.bottomright.curvepath" : "flag",
            look: L17Copy("城市", "City"),
            km: live.km
        )
    }

    /// `上海市黄浦区外滩钟楼广场` → `上海` (the topic sends only an address); text without a city stays as sent.
    static func city(_ address: String) -> String {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if let province = text.range(of: "省"), text.distance(from: text.startIndex, to: province.lowerBound) <= 4 {
            text = String(text[province.upperBound...])
        }
        if let mark = text.range(of: "市") {
            let name = String(text[text.startIndex..<mark.lowerBound])
            if (2...4).contains(name.count) { return name }
        }
        return address.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Stores a live topic (and its chapters / state) in the lane cache; returns the lane topic. Only a `detail`
    /// read sets self-play and sessions (list rows carry neither).
    @discardableResult
    static func remember(_ live: L17LiveTopic, detail: Bool = false) -> L17Topic {
        let mapped = topic(live)
        L17LiveCache.topics[mapped.id] = mapped
        if let url = live.coverURL, !url.isEmpty { L17LiveCache.covers[mapped.id] = url }
        for chapter in live.chapters {
            let key = "\(mapped.id)-ch\(chapter.id)"
            if let url = chapter.coverURL, !url.isEmpty { L17LiveCache.covers[key] = url }
            if let minutes = chapter.minutes, minutes > 0 { L17LiveCache.chapterMinutes[key] = minutes }
        }
        let liveChapters: [L17Chapter] = chapters(live.chapters, prefix: mapped.id)
        if !liveChapters.isEmpty {
            L17LiveCache.chapters[mapped.id] = liveChapters
        }
        if live.signedUp { L17LiveCache.topicStates[mapped.id] = "applied" }
        // Free self-play has its own quota on the server (`selfPlayQuota`, refused there as 自玩票已售罄), not the
        // session tickets: sold-out sessions leave 免费开玩 open, as the mini-program's `buildHeroCta` does.
        else if live.soldOut && live.selfPlayPrice != 0 { L17LiveCache.topicStates[mapped.id] = "sold-out" }
        else if live.ended { L17LiveCache.topicStates[mapped.id] = "ended" }
        else { L17LiveCache.topicStates[mapped.id] = nil }
        if detail {
            L17LiveCache.selfPlayPrices[mapped.id] = live.selfPlayPrice
            L17LiveCache.tickets[mapped.id] = live.tickets
        }
        return mapped
    }

    /// v1 opens only free self-play; a paid one stays behind the app's money switch.
    static func offersFreeSelfPlay(_ laneID: String) -> Bool { L17LiveCache.selfPlayPrices[laneID] == 0 }

    nonisolated static func copy(_ text: String) -> CheinCopy { L17Copy(text, text) }

    /// A template's `players` arrives as "1-4", "1-4人" or "4 人" (`DiscoveryPlayTemplate.playersRange`): Chinese as
    /// sent, English "1-4 players" / "1 player". Any other text stays as sent in both.
    nonisolated static func people(_ raw: String) -> CheinCopy {
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var range: String = text
        for unit in ["人数", "人"] where range.hasSuffix(unit) {
            range = String(range.dropLast(unit.count))
            break
        }
        range = range.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed: Set<Character> = Set("0123456789-–~～ ")
        guard !range.isEmpty, range.allSatisfy({ allowed.contains($0) }), range.contains(where: { $0.isNumber }) else {
            return L17Copy(text, text)
        }
        return L17Copy(text, range == "1" ? "1 player" : "\(range) players")
    }

    static func income(_ row: L17LiveIncomeRow) -> L17Income {
        L17Income(id: row.id, event: row.event, title: copy(row.title), date: L17Copy(row.dateZH, row.dateEN), income: row.income, amount: row.amount,
                  currency: row.currency)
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

    /// Which play-template the detail page opens. The push `id` wins, then the in-lane handoff.
    /// Live pages with neither id do not fall back to the sample `g1` card.
    nonisolated static func gameID(params: [String: String], handoff: String?, samplesAllowed: Bool) -> String? {
        if let id = params["id"]?.trimmingCharacters(in: .whitespacesAndNewlines), !id.isEmpty { return id }
        if let handoff, !handoff.isEmpty { return handoff }
        return samplesAllowed ? "g1" : nil
    }

    /// Live detail stats follow MP `buildDetailStats`: real use count, rating and duration, omit what the server did not send.
    nonisolated static func stats(uses: Int, minutes: Int, rating: String?, live: Bool) -> [(value: String, labelZH: String, labelEN: String)] {
        var rows: [(String, String, String)] = []
        if live {
            rows.append(("\(uses)", "采用次数", "Times adopted"))
            if let rating, !rating.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                rows.append((rating, "评分", "Rating"))
            }
            rows.append(("\(minutes) 分钟", "预计时长", "Estimated duration"))
            return rows
        }
        rows.append(("\(uses)", "采用次数", "Times adopted"))
        if let rating, !rating.isEmpty { rows.append((rating, "评分", "Rating")) }
        rows.append(("\(minutes) 分钟", "预计时长", "Estimated duration"))
        return rows
    }

    /// The detail sections of a live game: only what the server sent, nothing generated from the title.
    nonisolated static func detail(_ live: L17LiveGame) -> L17GameDetail {
        func clean(_ list: [String]) -> [CheinCopy] {
            list.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.map(copy)
        }
        // Chinese is the server value (the shelf filters by it); English is the place type's own name when known.
        func scenes(_ live: L17LiveGame) -> [CheinCopy] {
            live.scenes.enumerated().compactMap { index, raw -> CheinCopy? in
                let zh = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !zh.isEmpty else { return nil }
                let en = index < live.scenesEN.count ? live.scenesEN[index].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                return L17Copy(zh, en.isEmpty ? zh : en)
            }
        }
        let method = (live.method ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let question = (live.question ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return L17GameDetail(
            description: copy(live.summary),
            rules: clean(live.rules),
            method: -1,
            methodName: copy(method),
            question: question.isEmpty ? nil : copy(question),
            options: [],
            scenes: scenes(live),
            sceneIcons: [],
            materials: clean(live.materials),
            rating: live.rating ?? "",
            comments: 0,
            story: copy("")
        )
    }

    /// A guide card for a live game. A curated sample with the same title keeps its group and symbol.
    nonisolated static func game(_ live: L17LiveGame, samples: [L17Game], id laneID: String? = nil) -> L17Game {
        let curated: L17Game? = samples.first(where: { $0.title.zh == live.title })
        var short: CheinCopy = copy(live.summary)
        if let curated, live.summary.isEmpty || curated.short.zh == live.summary {
            short = curated.short
        }
        return L17Game(
            id: laneID ?? "live-\(live.id)",
            title: curated?.title ?? copy(live.title),
            short: short,
            group: curated?.group ?? "city",
            minutes: live.minutes,
            people: live.players.isEmpty ? (curated?.people ?? copy("")) : people(live.players),
            difficulty: live.difficulty.isEmpty ? (curated?.difficulty ?? copy("")) : copy(live.difficulty),
            uses: live.uses,
            symbol: curated?.symbol ?? "sparkles",
            lead: curated?.lead,
            rest: curated?.rest,
            rating: live.rating
        )
    }

    /// Shelf games keep the curated shelf order, group, symbol and copy; the server decides which are listed
    /// and supplies the use count and duration. Server-only games follow them under their live id (`live-12`), as
    /// server-only themes do, so a listed game is never hidden and a list of new games never reads as empty.
    static func shelf(_ live: [L17LiveGame], samples: [L17Game]) -> [L17Game] {
        var rows: [L17Game] = []
        var used: Set<Int> = []
        for sample in samples {
            guard let match = live.first(where: { $0.title == sample.title.zh }) else { continue }
            used.insert(match.id)
            L17LiveCache.gameServerIDs[sample.id] = match.id
            var game = sample
            game.uses = match.uses
            if match.minutes > 0 { game.minutes = match.minutes }
            rows.append(game)
        }
        for match in live where !used.contains(match.id) && match.id > 0 {
            used.insert(match.id)
            rows.append(game(match, samples: []))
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
            L17LiveCache.themeServerIDs[sample.id] = match.id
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

    /// Server id of a theme lane id (`live-12`, `12`, or a curated theme the server listed).
    nonisolated static func themeServerID(_ key: String) -> Int? {
        serverID(key) ?? L17LiveCache.themeServerIDs[key]
    }

    /// Reads a public topic template (`L17TopicsData.l17Theme`) into the lane cache under `key`
    /// (theme + chapters). Returns the page phase: normal, missing-param or error.
    static func loadTheme(_ key: String) async -> String {
        await readTheme(key).phase
    }

    /// `loadTheme`, and whether the server answered: a failed read over a cached theme keeps the page `normal`, and a
    /// pull to refresh still says 刷新失败，请重试.
    static func readTheme(_ key: String) async -> (phase: String, answered: Bool) {
        guard let provider, let id = themeServerID(key) else { return ("normal", false) }
        switch await provider.l17Theme(id: id) {
        case .loaded(let value):
            let live = value.theme
            let base: L17Theme? = L17LiveCache.themeDetails[key]
                ?? L17Data.themes.first(where: { $0.id == key })
                ?? L17Data.sampleThemes.first(where: { $0.key == live.name })
            let free = live.productType != 1
            var theme = L17Theme(
                id: key,
                key: live.name,
                title: base?.title ?? copy(live.name),
                subtitle: base?.subtitle ?? copy(live.subtitle),
                kind: free ? L17Copy("自由探索", "Free Explore") : L17Copy("城市定向", "City Orienteering"),
                productType: free ? 2 : 1,
                minutes: base?.minutes ?? 0,
                chapters: base?.chapters ?? 0,
                games: base?.games ?? 0,
                author: value.author.isEmpty ? (base?.author ?? L17Copy("城瘾", "Chein")) : copy(value.author),
                official: base?.official ?? value.author.isEmpty,
                symbol: base?.symbol ?? "map"
            )
            if live.minutes > 0 { theme.minutes = live.minutes }
            if live.chapters > 0 { theme.chapters = live.chapters }
            if live.games > 0 { theme.games = live.games }
            L17LiveCache.themeDetails[key] = theme
            let mapped: [L17Chapter] = chapters(value.chapters, prefix: key)
            if !mapped.isEmpty { L17LiveCache.chapters[key] = mapped }
            return ("normal", true)
        case .empty:
            return ("missing-param", true)
        case .failed:
            return (L17LiveCache.themeDetails[key] == nil ? "error" : "normal", false)
        case .loading:
            return ("loading", false)
        }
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

/// What the dock button of a live topic offers before the player holds a ticket (not sold out, not ended, no US route
/// offer). Free self-play only where `l17SelfPlayOpens` says it opens (signed out it then asks to sign in first).
/// Otherwise the session list, and with no session at all nothing to tap:
/// the button stays, off, and says so. A free topic without self-play has no sign-up here, so it never says 免费报名.
enum L17LiveOffer: Equatable {
    case selfPlay
    case sessions
    case none

    static func of(freeSelfPlay: Bool, selfPlayOpens: Bool, hasSessions: Bool) -> L17LiveOffer {
        if freeSelfPlay && selfPlayOpens { return .selfPlay }
        return hasSessions ? .sessions : .none
    }

    var title: CheinCopy {
        switch self {
        case .selfPlay: return L17Copy("免费开玩", "Play free")
        case .sessions: return L17Copy("查看场次", "See sessions")
        case .none: return L17Copy("暂无场次", "No sessions")
        }
    }
}

/// play-session reads a real play only with `activityId` or `topicId` (`L19GamesData` scope); without one a live
/// play shows 链接已失效. Every L17 push of play-session takes its params from here.
enum L17PlayLink {
    /// Previews (no live provider): no params, the sample play. Live: the topic's server id, or nil when the lane id
    /// is not a server topic; the caller then offers no play button.
    @MainActor static func params(topicLaneID: String?) -> [String: String]? {
        params(topicLaneID: topicLaneID, live: L17Live.isLive)
    }

    static func params(topicLaneID: String?, live: Bool) -> [String: String]? {
        guard live else { return [:] }
        guard let id = L17Live.serverID(topicLaneID) else { return nil }
        return ["topicId": "\(id)"]
    }
}
