import CheinRoute
import SwiftUI
import CheinDesign

// MARK: - 项目 console with live data (a club manager's view of one theme)

/// One theme's numbers as the server counts them (the old console's manage stats). Nil is left out, never 0.
public struct L10ThemeNumbers: Equatable, Sendable {
    public let stops: Int?
    public let waitingCheckin: Int?
    public let checkedByMe: Int?

    public init(stops: Int?, waitingCheckin: Int?, checkedByMe: Int?) {
        self.stops = stops
        self.waitingCheckin = waitingCheckin
        self.checkedByMe = checkedByMe
    }
}

/// One coming session: the start as the place's wall time (`yyyy-MM-dd` and `HH:mm`), its name and place.
public struct L10ThemeSession: Equatable, Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let date: String?
    public let time: String?
    public let place: String

    public init(id: Int, name: String, date: String?, time: String?, place: String) {
        self.id = id
        self.name = name
        self.date = date
        self.time = time
        self.place = place
    }
}

/// The console's theme: name, numbers and the coming sessions, in the server's order. `owner` is the club's owner
/// (pin, members only and content editing); `seesAnswers` is a host who may read the play answers.
public struct L10ThemeConsole: Equatable, Sendable {
    public let topicID: Int
    public let name: String
    public let numbers: L10ThemeNumbers
    public let sessions: [L10ThemeSession]
    public let owner: Bool
    public let seesAnswers: Bool

    public init(topicID: Int, name: String, numbers: L10ThemeNumbers, sessions: [L10ThemeSession],
                owner: Bool = false, seesAnswers: Bool = false) {
        self.topicID = topicID
        self.name = name
        self.numbers = numbers
        self.sessions = sessions
        self.owner = owner
        self.seesAnswers = seesAnswers
    }
}

public enum L10ThemeConsoleResult: Equatable, Sendable {
    case loaded(L10ThemeConsole)
    /// The viewer manages nothing of this theme (or is signed out): the public theme page instead.
    case refused
    case failed(offline: Bool)
}

/// One day of sign-ups. `date` is the server's own day (`yyyy-MM-dd`, counted in the server's time zone).
public struct L10TrendDay: Equatable, Sendable {
    public let date: String
    public let count: Int

    public init(date: String, count: Int) {
        self.date = date
        self.count = count
    }
}

public enum L10ThemeTrendResult: Equatable, Sendable {
    case loaded([L10TrendDay])
    /// The trend read is not open in this build: the section is hidden.
    case unavailable
    case refused
    case failed(offline: Bool)
}

/// The live reader of the console. Nothing registered, or `themeConsoleAvailable` false (no China host), keeps the
/// public theme page for every 项目 row.
@MainActor public protocol L10ThemeConsoleData: AnyObject {
    var themeConsoleAvailable: Bool { get }
    /// The signed-in account the reads belong to (nil when signed out): an answer for another account is dropped.
    var themeConsoleAccount: String? { get }
    func themeConsole(clubID: Int, topicID: Int) async -> L10ThemeConsoleResult
    func themeSignupTrend(clubID: Int, topicID: Int) async -> L10ThemeTrendResult
    /// The parts this reader can answer; any other part is hidden.
    var themeConsoleParts: Set<L10ThemePart> { get }
    /// The theme's own customers, by session.
    func themeCustomers(clubID: Int, topicID: Int, filter: L10ThemeCustomerFilter) async -> L10ThemeLoad<L10ThemeCustomers>
    /// The owner's display switches of the theme on the club page.
    func themeSettings(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeSettings>
    /// Saves all switches at once (the server refuses a missing one).
    func saveThemeSettings(clubID: Int, topicID: Int, settings: L10ThemeSettings) async -> L10ThemeSave
    /// The theme's story, chapter by chapter.
    func themeStory(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeStory>
    /// One play node's answer, for a host only.
    func themeNodeAnswer(clubID: Int, topicID: Int, nodeID: Int) async -> L10ThemeLoad<L10NodeAnswer>
    /// This build can open the end-theme page (结束主题, `ClubThemeEnd.swift`).
    var themeEndOffered: Bool { get }
    /// The end-theme page for one theme, or nil when it can't be opened.
    func themeEndPage(_ target: L10ThemeEndTarget) -> AnyView?
}

/// A reader without these parts keeps them hidden.
public extension L10ThemeConsoleData {
    var themeConsoleParts: Set<L10ThemePart> { [] }
    func themeCustomers(clubID: Int, topicID: Int, filter: L10ThemeCustomerFilter) async -> L10ThemeLoad<L10ThemeCustomers> { .unavailable }
    func themeSettings(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeSettings> { .unavailable }
    func saveThemeSettings(clubID: Int, topicID: Int, settings: L10ThemeSettings) async -> L10ThemeSave { .notSent }
    func themeStory(clubID: Int, topicID: Int) async -> L10ThemeLoad<L10ThemeStory> { .unavailable }
    func themeNodeAnswer(clubID: Int, topicID: Int, nodeID: Int) async -> L10ThemeLoad<L10NodeAnswer> { .unavailable }
}

/// A part of the console beyond the numbers.
public enum L10ThemePart: String, Hashable, Sendable {
    case customers, settings, edit, story
}

/// One read of a console part.
public enum L10ThemeLoad<Value: Equatable & Sendable>: Equatable, Sendable {
    case loaded(Value)
    /// Not open in this build: the part is hidden.
    case unavailable
    /// The server refused; `message` is its short sentence, when it sent one.
    case refused(message: String?)
    case failed(offline: Bool)
}

/// The theme customer filter, as the server names it.
public enum L10ThemeCustomerFilter: String, CaseIterable, Equatable, Sendable, Identifiable {
    case all = ""
    case pending, contacted, verified

    public var id: String { rawValue }

    public var title: CheinCopy {
        switch self {
        case .all: return CheinCopy(zh: "全部", en: "All")
        case .pending: return CheinCopy(zh: "待核销", en: "To check in")
        case .contacted: return CheinCopy(zh: "已联系", en: "Contacted")
        case .verified: return CheinCopy(zh: "已核销", en: "Checked in")
        }
    }
}

/// One customer of the theme. `phone` is set only for a viewer the server lets call (a full number marked callable).
public struct L10ThemeCustomer: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let phone: String?
    public let status: String?
    public let checkedAt: String?

    public init(id: String, name: String, phone: String?, status: String?, checkedAt: String?) {
        self.id = id
        self.name = name
        self.phone = phone
        self.status = status
        self.checkedAt = checkedAt
    }
}

public struct L10ThemeCustomerSession: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String?
    public let customers: [L10ThemeCustomer]

    public init(id: String, title: String?, customers: [L10ThemeCustomer]) {
        self.id = id
        self.title = title
        self.customers = customers
    }
}

/// The theme's customers. A count the server left out stays nil (never 0).
public struct L10ThemeCustomers: Equatable, Sendable {
    public let sold: Int?
    public let pending: Int?
    public let verified: Int?
    public let sessions: [L10ThemeCustomerSession]

    public init(sold: Int?, pending: Int?, verified: Int?, sessions: [L10ThemeCustomerSession]) {
        self.sold = sold
        self.pending = pending
        self.verified = verified
        self.sessions = sessions
    }
}

/// The theme's switches on the club page. `canManage` false: shown, not changed.
public struct L10ThemeSettings: Equatable, Sendable {
    public var pinned: Bool
    public var memberOnly: Bool
    /// Not shown here, sent back as read.
    public var coopOpen: Bool
    public let canManage: Bool
    /// The read's `cancellationEpoch` as decimal text (结束主题 sends it back); nil when the read had none.
    public let endEpoch: String?

    public init(pinned: Bool, memberOnly: Bool, coopOpen: Bool, canManage: Bool, endEpoch: String? = nil) {
        self.pinned = pinned
        self.memberOnly = memberOnly
        self.coopOpen = coopOpen
        self.canManage = canManage
        self.endEpoch = endEpoch
    }
}

public enum L10ThemeSave: Equatable, Sendable {
    /// The server confirmed; its own values.
    case saved(L10ThemeSettings)
    case refused(message: String?)
    /// Sent, outcome not known: read again.
    case unknown
    case failed(offline: Bool)
    /// Not sent at all (not available, or busy).
    case notSent
}

public struct L10StoryStop: Equatable, Sendable, Identifiable {
    public let id: Int
    public let seq: Int
    public let name: String?
    public let address: String?
    public let hours: String?
    public let walkMinutes: Int?
    public let latitude: Double?
    public let longitude: Double?

    public init(id: Int, seq: Int, name: String?, address: String?, hours: String?, walkMinutes: Int?,
                latitude: Double?, longitude: Double?) {
        self.id = id
        self.seq = seq
        self.name = name
        self.address = address
        self.hours = hours
        self.walkMinutes = walkMinutes
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// A play of a stop. `nodeID` is set only when its answer can be read (answerable, with a known node).
public struct L10StoryPlay: Equatable, Sendable, Identifiable {
    public let id: Int
    public let title: String?
    public let stopName: String?
    public let method: String?
    public let answerNodeID: Int?

    public init(id: Int, title: String?, stopName: String?, method: String?, answerNodeID: Int?) {
        self.id = id
        self.title = title
        self.stopName = stopName
        self.method = method
        self.answerNodeID = answerNodeID
    }
}

public struct L10StoryChapter: Equatable, Sendable, Identifiable {
    public let id: Int
    public let name: String?
    public let detail: String?
    public let stops: [L10StoryStop]
    public let plays: [L10StoryPlay]

    public init(id: Int, name: String?, detail: String?, stops: [L10StoryStop], plays: [L10StoryPlay]) {
        self.id = id
        self.name = name
        self.detail = detail
        self.stops = stops
        self.plays = plays
    }
}

/// The theme's story. `seesAnswers` comes from the server's grant for this viewer; without it no answer is offered.
public struct L10ThemeStory: Equatable, Sendable {
    public let chapters: [L10StoryChapter]
    public let seesAnswers: Bool

    public init(chapters: [L10StoryChapter], seesAnswers: Bool) {
        self.chapters = chapters
        self.seesAnswers = seesAnswers
    }
}

public struct L10NodeAnswer: Equatable, Sendable {
    public let question: String?
    public let answer: String?
    public let hints: [String]
    public let feedback: String?

    public init(question: String?, answer: String?, hints: [String], feedback: String?) {
        self.question = question
        self.answer = answer
        self.hints = hints
        self.feedback = feedback
    }
}

/// Which read an answer belongs to. A pull or a retry starts a new one.
struct L10ConsoleKey: Hashable {
    let account: String
    let clubID: Int
    let topicID: Int
    let attempt: Int
}

/// A number cell of the console.
struct L10ConsoleCell: Equatable, Identifiable {
    let id: String
    let value: Int
    let title: CheinCopy
    let spoken: CheinCopy
}

enum L10ConsoleRules {
    /// The console's live reader, when this build has one that can answer.
    @MainActor static var data: (any L10ThemeConsoleData)? {
        guard let data: any L10ThemeConsoleData = CheinData.resolve(L10ThemeConsoleData.self),
              data.themeConsoleAvailable else { return nil }
        return data
    }

    /// An answer is used only while it is still the read on screen (same account, club, theme and attempt).
    static func accepts(_ answer: L10ConsoleKey, current: L10ConsoleKey?, account: String?) -> Bool {
        answer == current && account == answer.account
    }

    /// The number cells with a value; a missing number is left out. 场次 is the count of the coming sessions.
    static func cells(_ console: L10ThemeConsole) -> [L10ConsoleCell] {
        var cells: [L10ConsoleCell] = []
        let sessions: Int = console.sessions.count
        cells.append(L10ConsoleCell(id: "sessions", value: sessions, title: CheinCopy(zh: "场次", en: "Sessions"),
                                    spoken: CheinCopy(zh: "场次 \(sessions)", en: cheinCount(sessions, "session", "sessions"))))
        if let stops = console.numbers.stops, stops >= 0 {
            cells.append(L10ConsoleCell(id: "stops", value: stops, title: CheinCopy(zh: "站点", en: "Stops"),
                                        spoken: CheinCopy(zh: "站点 \(stops)", en: cheinCount(stops, "stop", "stops"))))
        }
        if let waiting = console.numbers.waitingCheckin, waiting >= 0 {
            cells.append(L10ConsoleCell(id: "waiting", value: waiting, title: CheinCopy(zh: "待核销", en: "To check in"),
                                        spoken: CheinCopy(zh: "待核销 \(waiting)", en: cheinCount(waiting, "person to check in", "people to check in"))))
        }
        if let mine = console.numbers.checkedByMe, mine >= 0 {
            cells.append(L10ConsoleCell(id: "mine", value: mine, title: CheinCopy(zh: "我已核销", en: "Checked in by me"),
                                        spoken: CheinCopy(zh: "我已核销 \(mine)", en: "Checked in by me: " + cheinCount(mine, "person", "people"))))
        }
        return cells
    }

    /// The server's day as month and day, read from its own text: no time zone of the phone moves it.
    static func day(_ text: String) -> (month: Int, day: Int)? {
        let parts: [Substring] = text.prefix(10).split(separator: "-")
        guard parts.count == 3, parts[0].count == 4,
              let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        return (month, day)
    }

    static func dayText(_ text: String) -> CheinCopy {
        guard let parsed = day(text) else { return CheinCopy(zh: text, en: text) }
        let months: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return CheinCopy(zh: "\(parsed.month)月\(parsed.day)日", en: "\(months[parsed.month - 1]) \(parsed.day)")
    }

    /// `12月20日 19:30` / `Dec 20, 19:30`; nil when neither part reads.
    static func whenText(date: String?, time: String?) -> CheinCopy? {
        let dayCopy: CheinCopy? = date.flatMap { (text: String) -> CheinCopy? in day(text) == nil ? nil : dayText(text) }
        let clock: String? = time.flatMap { (text: String) -> String? in
            let parts: [Substring] = text.prefix(5).split(separator: ":")
            guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
                  (0...23).contains(hour), (0...59).contains(minute) else { return nil }
            return String(format: "%02d:%02d", hour, minute)
        }
        switch (dayCopy, clock) {
        case let (found?, hhmm?): return CheinCopy(zh: "\(found.zh) \(hhmm)", en: "\(found.en), \(hhmm)")
        case let (found?, nil): return found
        case let (nil, hhmm?): return CheinCopy(zh: hhmm, en: hhmm)
        default: return nil
        }
    }

    /// The trend as one VoiceOver sentence: each day with its count.
    static func trendSpoken(_ days: [L10TrendDay]) -> CheinCopy {
        let zh: [String] = days.map { (row: L10TrendDay) -> String in "\(dayText(row.date).zh) \(row.count) 人" }
        let en: [String] = days.map { (row: L10TrendDay) -> String in "\(dayText(row.date).en): " + cheinCount(row.count, "sign-up", "sign-ups") }
        return CheinCopy(zh: "报名趋势，" + zh.joined(separator: "，"), en: "Sign-up trend. " + en.joined(separator: ". "))
    }
}

/// Which read of a console part an answer belongs to: `scope` tells apart reads of one part (a filter, a node).
struct L10PartKey: Hashable {
    let account: String
    let clubID: Int
    let topicID: Int
    let scope: String
    let attempt: Int

    func sameRead(_ other: L10PartKey?) -> Bool {
        guard let other else { return false }
        return account == other.account && clubID == other.clubID && topicID == other.topicID && scope == other.scope
    }
}

/// A switch of the theme on the club page.
enum L10ThemeSwitch: String, CaseIterable, Identifiable {
    case pinned, memberOnly

    var id: String { rawValue }

    var title: CheinCopy {
        switch self {
        case .pinned: return CheinCopy(zh: "置顶在俱乐部主页", en: "Pin on club page")
        case .memberOnly: return CheinCopy(zh: "只对成员可见", en: "Members only")
        }
    }

    func value(_ settings: L10ThemeSettings) -> Bool {
        switch self {
        case .pinned: return settings.pinned
        case .memberOnly: return settings.memberOnly
        }
    }

    func applied(_ value: Bool, to settings: L10ThemeSettings) -> L10ThemeSettings {
        var next: L10ThemeSettings = settings
        switch self {
        case .pinned: next.pinned = value
        case .memberOnly: next.memberOnly = value
        }
        return next
    }
}

/// What the page does after a save answered.
struct L10SaveOutcome: Equatable {
    /// The switches to show.
    let shown: L10ThemeSettings
    let notice: CheinCopy?
    let saved: Bool
    /// The outcome is unclear: read the switches again.
    let reread: Bool
}

extension L10ConsoleRules {
    /// A refusal: the server's own short sentence on the Chinese page, our line in English. Never a code.
    static func refusal(_ message: String?, zh: String, en: String) -> CheinCopy {
        let sentence: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let usable: Bool = !sentence.isEmpty && sentence.count <= 80 && sentence.rangeOfCharacter(from: .letters) != nil
        return CheinCopy(zh: usable ? sentence : zh, en: en)
    }

    /// A save's answer: success only from the server's own values, the switch back on any failure.
    static func afterSave(_ result: L10ThemeSave, before: L10ThemeSettings) -> L10SaveOutcome {
        switch result {
        case .saved(let confirmed):
            return L10SaveOutcome(shown: confirmed, notice: nil, saved: true, reread: false)
        case .refused(let message):
            return L10SaveOutcome(shown: before, notice: refusal(message, zh: "没能保存，请重试", en: "Couldn’t save. Try again."),
                                  saved: false, reread: false)
        case .failed(let offline):
            let notice: CheinCopy = offline ? CheinCopy(zh: "网络未连接，未保存", en: "No connection. Not saved.")
                : CheinCopy(zh: "没能保存，请重试", en: "Couldn’t save. Try again.")
            return L10SaveOutcome(shown: before, notice: notice, saved: false, reread: false)
        case .unknown:
            return L10SaveOutcome(shown: before, notice: CheinCopy(zh: "不确定是否已保存，正在重新读取", en: "Not sure it saved. Checking again."),
                                  saved: false, reread: true)
        case .notSent:
            return L10SaveOutcome(shown: before, notice: nil, saved: false, reread: false)
        }
    }

    /// The customer counts the server sent; a missing one is left out.
    static func customerCells(_ list: L10ThemeCustomers) -> [L10ConsoleCell] {
        var cells: [L10ConsoleCell] = []
        if let sold = list.sold, sold >= 0 {
            cells.append(L10ConsoleCell(id: "sold", value: sold, title: CheinCopy(zh: "报名", en: "Signed up"),
                                        spoken: CheinCopy(zh: "报名 \(sold)", en: "Signed up: " + cheinCount(sold, "person", "people"))))
        }
        if let pending = list.pending, pending >= 0 {
            cells.append(L10ConsoleCell(id: "pending", value: pending, title: CheinCopy(zh: "待核销", en: "To check in"),
                                        spoken: CheinCopy(zh: "待核销 \(pending)", en: cheinCount(pending, "person to check in", "people to check in"))))
        }
        if let verified = list.verified, verified >= 0 {
            cells.append(L10ConsoleCell(id: "verified", value: verified, title: CheinCopy(zh: "已核销", en: "Checked in"),
                                        spoken: CheinCopy(zh: "已核销 \(verified)", en: "Checked in: " + cheinCount(verified, "person", "people"))))
        }
        return cells
    }

    /// The node whose answer this viewer may open: a host's answerable play only.
    static func answerNode(_ play: L10StoryPlay, story: L10ThemeStory) -> Int? {
        guard story.seesAnswers, let node = play.answerNodeID, node > 0 else { return nil }
        return node
    }

    /// The console rows beyond the numbers: customers and story for every manager, settings and editing for the owner.
    static func parts(_ console: L10ThemeConsole, offered: Set<L10ThemePart>) -> [L10ThemePart] {
        let order: [L10ThemePart] = [.customers, .story, .settings, .edit]
        return order.filter { (part: L10ThemePart) -> Bool in
            guard offered.contains(part) else { return false }
            switch part {
            case .settings, .edit: return console.owner
            case .customers, .story: return true
            }
        }
    }
}

/// Reads one console part, keeping only the answer of the read on screen.
@MainActor final class L10PartModel<Value: Equatable & Sendable>: ObservableObject {
    /// Nil while loading.
    @Published private(set) var load: L10ThemeLoad<Value>?
    /// A pull failed over content that is already shown: the content stays and the page says so.
    @Published private(set) var refreshFailed = false
    private var current: L10PartKey?
    private var ticket = 0

    func run(_ key: L10PartKey, account: @escaping () -> String?, read: () async -> L10ThemeLoad<Value>) async {
        if !key.sameRead(current) {
            load = nil
            refreshFailed = false
        }
        if case .failed = load { load = nil }
        current = key
        ticket &+= 1
        let mine: Int = ticket
        let result: L10ThemeLoad<Value> = await read()
        guard !Task.isCancelled, mine == ticket, current == key, account() == key.account else { return }
        if case .failed = result, case .loaded? = load {
            refreshFailed = true
            return
        }
        refreshFailed = false
        load = result
    }

    func leave() {
        current = nil
        ticket &+= 1
    }
}

/// The owner's switches: one save at a time, shown only once the server confirmed, back when it fails.
@MainActor final class L10SettingsModel: ObservableObject {
    @Published private(set) var load: L10ThemeLoad<L10ThemeSettings>?
    @Published private(set) var shown: L10ThemeSettings?
    @Published private(set) var saving = false
    @Published private(set) var notice: CheinCopy?
    @Published private(set) var savedTick = 0
    /// A pull failed over the switches already shown: they stay and the page says so.
    @Published private(set) var refreshFailed = false
    private var current: L10PartKey?
    private var ticket = 0

    /// `keeps`: a failed pull leaves the switches on screen. After an unclear save they are not known, so it does not.
    func read(_ key: L10PartKey, data: any L10ThemeConsoleData, keeps: Bool = true) async {
        if !key.sameRead(current) {
            load = nil
            shown = nil
            notice = nil
            refreshFailed = false
        }
        current = key
        ticket &+= 1
        let mine: Int = ticket
        let result: L10ThemeLoad<L10ThemeSettings> = await data.themeSettings(clubID: key.clubID, topicID: key.topicID)
        guard !Task.isCancelled, mine == ticket, current == key, data.themeConsoleAccount == key.account else { return }
        if keeps, case .failed = result, case .loaded? = load {
            refreshFailed = true
            return
        }
        refreshFailed = false
        load = result
        if case .loaded(let settings) = result { shown = settings }
    }

    func set(_ which: L10ThemeSwitch, to value: Bool, data: any L10ThemeConsoleData) async {
        guard !saving, let key = current, let before = shown, before.canManage, which.value(before) != value else { return }
        let next: L10ThemeSettings = which.applied(value, to: before)
        shown = next
        saving = true
        notice = nil
        let result: L10ThemeSave = await data.saveThemeSettings(clubID: key.clubID, topicID: key.topicID, settings: next)
        saving = false
        guard current == key, data.themeConsoleAccount == key.account else { return }
        let outcome: L10SaveOutcome = L10ConsoleRules.afterSave(result, before: before)
        shown = outcome.shown
        notice = outcome.notice
        if outcome.saved {
            load = .loaded(outcome.shown)
            savedTick &+= 1
        }
        if outcome.reread {
            await read(key, data: data, keeps: false)
            if case .loaded = load {
                notice = CheinCopy(zh: "已重新读取，请核对开关", en: "Checked again. Review the switches.")
            }
        }
    }

    func leave() {
        current = nil
        ticket &+= 1
    }
}

/// Reads the console and the trend, keeping only answers of the read on screen.
@MainActor final class L10ConsoleModel: ObservableObject {
    enum Phase: Equatable {
        case loading
        case loaded(L10ThemeConsole)
        case refused
        case failed(offline: Bool)
    }

    enum Trend: Equatable {
        case loading
        case loaded([L10TrendDay])
        case hidden
        case failed(offline: Bool)
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var trend: Trend = .loading
    /// A pull failed over a page that is already shown: the page stays and says so.
    @Published private(set) var refreshFailed = false
    private var current: L10ConsoleKey?
    /// Each read's ticket: a pull of the same key overtakes an older read of it.
    private var ticket = 0

    func load(_ key: L10ConsoleKey, data: any L10ThemeConsoleData) async {
        let sameTheme: Bool = current?.account == key.account && current?.clubID == key.clubID && current?.topicID == key.topicID
        current = key
        ticket &+= 1
        let mine: Int = ticket
        // A pull of the same theme keeps what is shown until the answer; another theme or account starts empty.
        if !sameTheme {
            phase = .loading
            trend = .loading
            refreshFailed = false
        }
        let result: L10ThemeConsoleResult = await data.themeConsole(clubID: key.clubID, topicID: key.topicID)
        guard !Task.isCancelled, mine == ticket,
              L10ConsoleRules.accepts(key, current: current, account: data.themeConsoleAccount) else { return }
        switch result {
        case .loaded(let console):
            phase = .loaded(console)
            refreshFailed = false
        case .refused:
            phase = .refused
            trend = .hidden
            return
        case .failed(let offline):
            if case .loaded = phase {
                refreshFailed = true
                if trend == .loading { trend = .hidden }
            } else {
                phase = .failed(offline: offline)
                trend = .hidden
            }
            return
        }
        let answer: L10ThemeTrendResult = await data.themeSignupTrend(clubID: key.clubID, topicID: key.topicID)
        guard !Task.isCancelled, mine == ticket,
              L10ConsoleRules.accepts(key, current: current, account: data.themeConsoleAccount) else { return }
        switch answer {
        case .loaded(let days): trend = .loaded(days)
        case .unavailable, .refused: trend = .hidden
        case .failed(let offline):
            if case .loaded = trend { refreshFailed = true } else { trend = .failed(offline: offline) }
        }
    }

    func leave() {
        current = nil
        ticket &+= 1
    }
}

/// A page the console pushes.
enum L10ConsolePush: Hashable, Identifiable {
    case theme, customers, story, edit

    var id: Self { self }
}

/// The live 项目 console: the theme's numbers, its sign-up trend by day and the coming sessions; its customers and
/// story for the managers; pin, members only and content editing for the owner. Prices, settlement and payout stay
/// out (closed in 1.0).
struct ClubThemeConsoleView: View {
    let clubID: Int
    let topicID: Int
    let data: any L10ThemeConsoleData
    @StateObject private var model = L10ConsoleModel()
    @StateObject private var settings = L10SettingsModel()
    @State private var attempt = 0
    @State private var settingsAttempt = 0
    @State private var push: L10ConsolePush?
    @State private var taps = 0
    /// The end-theme page shown as a sheet; closing it reads the page again.
    @State private var ending: L10ThemeEndTarget?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var key: L10ConsoleKey? {
        data.themeConsoleAccount.map { (account: String) -> L10ConsoleKey in
            L10ConsoleKey(account: account, clubID: clubID, topicID: topicID, attempt: attempt)
        }
    }

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "项目", en: "Project")) {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await pull() }
        .task(id: key) {
            guard let key else { return }
            await model.load(key, data: data)
        }
        .task(id: settingsKey) {
            guard let settingsKey else { return }
            await settings.read(settingsKey, data: data)
        }
        .onDisappear {
            model.leave()
            settings.leave()
        }
        .cheinHaptic(.light, trigger: taps)
        .cheinHaptic(.success, trigger: settings.savedTick)
        .navigationDestination(item: $push) { (page: L10ConsolePush) in
            pushed(page)
        }
        .sheet(item: $ending, onDismiss: { afterEnd() }) { (target: L10ThemeEndTarget) in
            if let page: AnyView = data.themeEndPage(target) {
                page
            }
        }
    }

    /// The switches are read only for the owner, once the console says so.
    private var settingsKey: L10PartKey? {
        guard case .loaded(let console) = model.phase, console.owner, data.themeConsoleParts.contains(.settings),
              let account: String = data.themeConsoleAccount else { return nil }
        return L10PartKey(account: account, clubID: clubID, topicID: topicID, scope: "settings", attempt: settingsAttempt)
    }

    @ViewBuilder private func pushed(_ page: L10ConsolePush) -> some View {
        switch page {
        case .theme:
            CheinRoutedPage(id: "topic-detail", params: ["id": String(topicID), "via": "session"])
                .environment(\.cheinPushedPage, true)
        case .customers:
            L10ThemeCustomersView(clubID: clubID, topicID: topicID, data: data)
        case .story:
            L10ThemeStoryLiveView(clubID: clubID, topicID: topicID, data: data)
        case .edit:
            CheinRoutedPage(id: "project-edit", params: ["topicId": String(topicID)])
                .environment(\.cheinPushedPage, true)
        }
    }

    @ViewBuilder private var content: some View {
        if key == nil {
            L10Status(title: CheinCopy(zh: "请先登录", en: "Sign in first"),
                      detail: CheinCopy(zh: "登录后查看项目数据", en: "Sign in to see this project"),
                      systemImage: "person.crop.circle")
        } else {
            switch model.phase {
            case .loading:
                L10Skeleton(rows: 4)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            case .refused:
                L10Status(title: CheinCopy(zh: "无权查看项目数据", en: "You can’t view this project"),
                          detail: CheinCopy(zh: "可以查看公开的主题页", en: "You can open the public theme page"),
                          systemImage: "lock.fill",
                          primary: CheinCopy(zh: "查看主题页", en: "Open theme page"),
                          primaryKind: .secondary,
                          onPrimary: { openTheme() })
            case .failed(let offline):
                L10Status(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                          detail: CheinCopy(zh: "请稍后重试", en: "Try again later"),
                          systemImage: "exclamationmark.triangle.fill",
                          primary: CheinCopy(zh: "重试", en: "Retry"),
                          onPrimary: { retry() })
            case .loaded(let console):
                loaded(console)
            }
        }
    }

    @ViewBuilder private func loaded(_ console: L10ThemeConsole) -> some View {
        L10Text(copy: CheinCopy(zh: console.name, en: console.name), style: .largeTitle, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .accessibilityAddTraits(.isHeader)
        if model.refreshFailed {
            L10InlineError(title: CheinCopy(zh: "刷新失败，请重试", en: "Couldn’t refresh"),
                           action: CheinCopy(zh: "重试", en: "Retry"), onAction: { retry() })
        }
        numbers(console)
        manage(console)
        trendSection
        sessions(console)
        Button { openTheme() } label: {
            HStack {
                L10Text(copy: CheinCopy(zh: "查看主题页", en: "Open theme page"), style: .body, weight: .semibold)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    private func numbers(_ console: L10ThemeConsole) -> some View {
        let cells: [L10ConsoleCell] = L10ConsoleRules.cells(console)
        let columns: Int = typeSize.isAccessibilitySize ? 1 : 2
        let grid: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs, alignment: .leading), count: columns)
        return VStack(alignment: .leading, spacing: 0) {
            L10SectionTitle(title: CheinCopy(zh: "数据", en: "Numbers"), compact: true)
            LazyVGrid(columns: grid, alignment: .leading, spacing: CheinRadius.xs) {
                ForEach(cells) { (cell: L10ConsoleCell) in
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(String(cell.value))
                            .font(.chein(.title2, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                            .monospacedDigit()
                        L10Text(copy: cell.title, style: .footnote, color: CheinPaper.ink2)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(cell.spoken.text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder private var trendSection: some View {
        switch model.trend {
        case .hidden:
            EmptyView()
        case .loading:
            L10SectionTitle(title: CheinCopy(zh: "报名趋势", en: "Sign-up trend"), compact: true)
            L10Skeleton(rows: 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "报名趋势正在加载", en: "Sign-up trend loading").text(lang)))
        case .failed(let offline):
            L10SectionTitle(title: CheinCopy(zh: "报名趋势", en: "Sign-up trend"), compact: true)
            L10InlineError(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "报名趋势加载失败", en: "Couldn’t load the sign-up trend"),
                           action: CheinCopy(zh: "重试", en: "Retry"),
                           onAction: { attempt &+= 1 })
        case .loaded(let days):
            L10SectionTitle(title: CheinCopy(zh: "报名趋势", en: "Sign-up trend"), compact: true)
            if days.isEmpty {
                L10Foot(copy: CheinCopy(zh: "暂无报名", en: "No sign-ups yet"))
            } else {
                L10TrendBars(days: days)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    @ViewBuilder private func sessions(_ console: L10ThemeConsole) -> some View {
        L10SectionTitle(title: CheinCopy(zh: "接下来", en: "Coming up"), compact: true)
        if console.sessions.isEmpty {
            L10Foot(copy: CheinCopy(zh: "暂无场次", en: "No sessions yet"))
        } else {
            L10Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(console.sessions) { (row: L10ThemeSession) in
                        sessionRow(row)
                        if row.id != console.sessions.last?.id {
                            Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                        }
                    }
                }
            }
        }
    }

    private func sessionRow(_ row: L10ThemeSession) -> some View {
        let when: CheinCopy? = L10ConsoleRules.whenText(date: row.date, time: row.time)
        let name: String = row.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let title: CheinCopy = when ?? (name.isEmpty ? CheinCopy(zh: "场次 \(row.id)", en: "Session \(row.id)") : CheinCopy(zh: name, en: name))
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L10Text(copy: title, style: .body, weight: .semibold)
            if when != nil, !name.isEmpty {
                L10Text(copy: CheinCopy(zh: name, en: name), style: .footnote, color: CheinPaper.ink2)
            }
            if !row.place.isEmpty {
                L10Text(copy: CheinCopy(zh: row.place, en: row.place), style: .footnote, color: CheinPaper.ink3)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func manage(_ console: L10ThemeConsole) -> some View {
        let parts: [L10ThemePart] = L10ConsoleRules.parts(console, offered: data.themeConsoleParts)
        let rows: [L10ThemePart] = parts.filter { (part: L10ThemePart) -> Bool in part != .settings }
        if !rows.isEmpty {
            L10SectionTitle(title: CheinCopy(zh: "管理", en: "Manage"), compact: true)
            L10Card {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows, id: \.self) { (part: L10ThemePart) in
                        manageRow(part)
                        if part != rows.last {
                            Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                        }
                    }
                }
            }
        }
        if parts.contains(.settings) {
            settingsSection
        }
    }

    private func manageRow(_ part: L10ThemePart) -> some View {
        let title: CheinCopy
        let symbol: String
        let page: L10ConsolePush
        switch part {
        case .customers:
            title = CheinCopy(zh: "客户", en: "Customers")
            symbol = "person.2"
            page = .customers
        case .story:
            title = CheinCopy(zh: "剧情与玩法", en: "Story and gameplay")
            symbol = "book"
            page = .story
        case .edit, .settings:
            title = CheinCopy(zh: "编辑内容", en: "Edit content")
            symbol = "square.and.pencil"
            page = .edit
        }
        return Button {
            taps &+= 1
            push = page
        } label: {
            HStack(spacing: CheinRadius.s) {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .foregroundStyle(CheinPaper.ink2)
                    .accessibilityHidden(true)
                L10Text(copy: title, style: .body, weight: .semibold)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L10Press())
        .accessibilityLabel(Text(title.text(lang)))
    }

    @ViewBuilder private var settingsSection: some View {
        switch settings.load {
        case nil:
            L10SectionTitle(title: CheinCopy(zh: "在俱乐部页的展示", en: "On the club page"), compact: true)
            L10Skeleton(rows: 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
        case .unavailable?, .refused?:
            EmptyView()
        case .failed(let offline)?:
            L10SectionTitle(title: CheinCopy(zh: "在俱乐部页的展示", en: "On the club page"), compact: true)
            L10InlineError(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "设置加载失败", en: "Couldn’t load the settings"),
                           action: CheinCopy(zh: "重试", en: "Retry"),
                           onAction: { settingsAttempt &+= 1 })
        case .loaded?:
            if let shown: L10ThemeSettings = settings.shown {
                L10SectionTitle(title: CheinCopy(zh: "在俱乐部页的展示", en: "On the club page"), compact: true)
                L10Card {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(L10ThemeSwitch.allCases) { (which: L10ThemeSwitch) in
                            switchRow(which, shown: shown)
                            if which != L10ThemeSwitch.allCases.last {
                                Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                            }
                        }
                    }
                }
                if settings.refreshFailed {
                    L10InlineError(title: CheinCopy(zh: "刷新失败，请重试", en: "Couldn’t refresh"),
                               action: CheinCopy(zh: "重试", en: "Retry"), onAction: { settingsAttempt &+= 1 })
                }
                if let notice: CheinCopy = settings.notice {
                    L10Foot(copy: notice, tone: .danger)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                endRow(shown)
            }
        }
    }

    /// 结束主题: only for someone the topic-setting read lets manage the theme, never while a switch is saving.
    @ViewBuilder private func endRow(_ shown: L10ThemeSettings) -> some View {
        if case .loaded(let console) = model.phase,
           let target: L10ThemeEndTarget = L10ThemeEndRules.target(clubID: clubID, topicID: topicID, name: console.name,
                                                                  settings: shown, offered: data.themeEndOffered) {
            L10ThemeEndRow {
                guard !settings.saving, ending == nil else { return }
                taps &+= 1
                ending = target
            }
            .disabled(settings.saving)
        }
    }

    /// The end-theme page closed: read the console and the switches again (the theme may have ended).
    private func afterEnd() {
        attempt &+= 1
        if !settings.saving { settingsAttempt &+= 1 }
    }

    private func switchRow(_ which: L10ThemeSwitch, shown: L10ThemeSettings) -> some View {
        let binding: Binding<Bool> = Binding<Bool>(
            get: { which.value(settings.shown ?? shown) },
            set: { (next: Bool) in
                Task { await settings.set(which, to: next, data: data) }
            })
        return Toggle(isOn: binding) {
            L10Text(copy: which.title, style: .body)
        }
        .tint(CheinPaper.ink)
        .disabled(settings.saving || !shown.canManage)
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityLabel(Text(which.title.text(lang)))
        .accessibilityHint(Text(settings.saving ? CheinCopy(zh: "正在保存", en: "Saving").text(lang) : ""))
    }

    private func openTheme() {
        taps &+= 1
        push = .theme
    }

    private func retry() {
        taps &+= 1
        attempt &+= 1
    }

    /// The pull waits for its own read of the same key (its ticket overtakes any older read).
    private func pull() async {
        guard let current: L10ConsoleKey = key else { return }
        await model.load(current, data: data)
        if !settings.saving { settingsAttempt &+= 1 }
    }
}

/// Sign-ups by day as grey bars (black, white and grey only), one VoiceOver sentence for the whole trend.
struct L10TrendBars: View {
    let days: [L10TrendDay]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let top: Int = max(days.map(\.count).max() ?? 0, 1)
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ForEach(days.indices, id: \.self) { (index: Int) in
                let row: L10TrendDay = days[index]
                HStack(spacing: CheinRadius.s) {
                    Text(L10ConsoleRules.dayText(row.date).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minWidth: 64, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                    GeometryReader { (proxy: GeometryProxy) in
                        Capsule()
                            .fill(CheinPaper.ink2)
                            .frame(width: max(4, proxy.size.width * CGFloat(row.count) / CGFloat(top)))
                    }
                    .frame(height: 8)
                    Text(String(row.count))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .monospacedDigit()
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L10ConsoleRules.trendSpoken(days).text(lang)))
    }
}

/// The theme's own customers by session, with a filter and a call button where the server allows calling.
struct L10ThemeCustomersView: View {
    let clubID: Int
    let topicID: Int
    let data: any L10ThemeConsoleData
    @StateObject private var model = L10PartModel<L10ThemeCustomers>()
    @State private var filter: L10ThemeCustomerFilter = .all
    @State private var attempt = 0
    @State private var taps = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    private var key: L10PartKey? {
        data.themeConsoleAccount.map { (account: String) -> L10PartKey in
            L10PartKey(account: account, clubID: clubID, topicID: topicID, scope: "customers|" + filter.rawValue, attempt: attempt)
        }
    }

    var body: some View {
        L10Scaffold(title: CheinCopy(zh: "客户", en: "Customers")) {
            VStack(alignment: .leading, spacing: 0) {
                L10Text(copy: CheinCopy(zh: "客户", en: "Customers"), style: .largeTitle, weight: .bold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                filterRow
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .refreshable { await pull() }
        .task(id: key) {
            guard let key else { return }
            let chosen: L10ThemeCustomerFilter = filter
            await model.run(key, account: { data.themeConsoleAccount }) {
                await data.themeCustomers(clubID: key.clubID, topicID: key.topicID, filter: chosen)
            }
        }
        .onDisappear { model.leave() }
        .cheinHaptic(.selection, trigger: taps)
    }

    private var filterRow: some View {
        Picker(selection: $filter) {
            ForEach(L10ThemeCustomerFilter.allCases) { (item: L10ThemeCustomerFilter) in
                Text(item.title.text(lang)).tag(item)
            }
        } label: {
            Text(CheinCopy(zh: "筛选", en: "Filter").text(lang))
        }
        .pickerStyle(.menu)
        .tint(CheinPaper.ink)
        .onChange(of: filter) { _, _ in taps &+= 1 }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityLabel(Text(CheinCopy(zh: "筛选：", en: "Filter: ").text(lang) + filter.title.text(lang)))
    }

    @ViewBuilder private var content: some View {
        if key == nil {
            L10Status(title: CheinCopy(zh: "请先登录", en: "Sign in first"), systemImage: "person.crop.circle")
        } else {
            switch model.load {
            case nil:
                L10Skeleton(rows: 4)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
            case .unavailable?:
                L10Status(title: CheinCopy(zh: "暂不可用", en: "Not available"), systemImage: "person.2")
            case .refused(let message)?:
                L10Status(title: CheinCopy(zh: "无权查看客户", en: "You can’t view these customers"),
                          detail: L10ConsoleRules.refusal(message, zh: "请联系主理人开通权限", en: "Ask the club owner for access"),
                          systemImage: "lock.fill")
            case .failed(let offline)?:
                L10Status(title: offline ? CheinCopy(zh: "网络未连接", en: "No connection") : CheinCopy(zh: "加载失败", en: "Couldn’t load"),
                          detail: CheinCopy(zh: "请稍后重试", en: "Try again later"),
                          systemImage: "exclamationmark.triangle.fill",
                          primary: CheinCopy(zh: "重试", en: "Retry"),
                          onPrimary: { attempt &+= 1 })
            case .loaded(let list)?:
                if model.refreshFailed {
                    L10InlineError(title: CheinCopy(zh: "刷新失败，请重试", en: "Couldn’t refresh"),
                               action: CheinCopy(zh: "重试", en: "Retry"), onAction: { attempt &+= 1 })
                }
                loaded(list)
            }
        }
    }

    @ViewBuilder private func loaded(_ list: L10ThemeCustomers) -> some View {
        let cells: [L10ConsoleCell] = L10ConsoleRules.customerCells(list)
        if !cells.isEmpty {
            let columns: Int = typeSize.isAccessibilitySize ? 1 : 3
            let grid: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs, alignment: .leading), count: columns)
            LazyVGrid(columns: grid, alignment: .leading, spacing: CheinRadius.xs) {
                ForEach(cells) { (cell: L10ConsoleCell) in
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        Text(String(cell.value))
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                            .monospacedDigit()
                        L10Text(copy: cell.title, style: .footnote, color: CheinPaper.ink2)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .background(CheinPaper.card, in: CheinRadius.continuous(CheinRadius.card))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(cell.spoken.text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        let sessions: [L10ThemeCustomerSession] = list.sessions.filter { (row: L10ThemeCustomerSession) -> Bool in !row.customers.isEmpty }
        if sessions.isEmpty {
            L10Status(title: filter == .all ? CheinCopy(zh: "暂无客户", en: "No customers yet") : CheinCopy(zh: "没有符合条件的客户", en: "No matching customers"),
                      systemImage: "person.2",
                      primary: filter == .all ? nil : CheinCopy(zh: "查看全部", en: "Show all"),
                      primaryKind: .secondary,
                      onPrimary: { filter = .all })
        } else {
            ForEach(sessions) { (session: L10ThemeCustomerSession) in
                L10SectionTitle(title: CheinCopy(zh: session.title ?? "时间待定", en: session.title ?? "Time to be set"), compact: true)
                L10Card {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(session.customers) { (row: L10ThemeCustomer) in
                            customerRow(row)
                            if row.id != session.customers.last?.id {
                                Divider().overlay(CheinPaper.ink3.opacity(0.3)).padding(.leading, CheinSpace.side)
                            }
                        }
                    }
                }
            }
        }
    }

    private func customerRow(_ row: L10ThemeCustomer) -> some View {
        let name: CheinCopy = row.name.isEmpty ? CheinCopy(zh: "未命名", en: "No name") : CheinCopy(zh: row.name, en: row.name)
        let call: URL? = row.phone.flatMap { (phone: String) -> URL? in URL(string: "tel:" + phone) }
        return HStack(alignment: .center, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L10Text(copy: name, style: .body, weight: .semibold)
                if let phone: String = row.phone {
                    Text(phone)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .monospacedDigit()
                }
                if let status: String = row.status {
                    L10Text(copy: CheinCopy(zh: status, en: status), style: .footnote, color: CheinPaper.ink2)
                }
                if let checked: String = row.checkedAt {
                    L10Text(copy: CheinCopy(zh: checked, en: checked), style: .caption, color: CheinPaper.ink3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if let call {
                Button {
                    taps &+= 1
                    openURL(call)
                } label: {
                    Image(systemName: "phone")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(L10Press())
                .accessibilityLabel(Text(CheinCopy(zh: "拨打 " + name.zh, en: "Call " + name.en).text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
    }

    private func pull() async {
        guard let current: L10PartKey = key else { return }
        let chosen: L10ThemeCustomerFilter = filter
        await model.run(current, account: { data.themeConsoleAccount }) {
            await data.themeCustomers(clubID: current.clubID, topicID: current.topicID, filter: chosen)
        }
    }
}
