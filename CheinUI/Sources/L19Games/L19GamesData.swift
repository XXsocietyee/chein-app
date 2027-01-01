import L22StoryRun
import Foundation
import CheinRoute
import SRStory
import SwiftUI

// Live data for the L19Games pages (12-17 data wave 2).
//
// - play-session (L11): the server-authoritative runtime the old `PlayExperienceView` used,
//   `AppSession.playExperience(for:)` (nodes + route state, journaled arrive / answer / checkin, original receipt
//   readback). Progress, points and completion come only from the server's receipt and readback. Without the
//   reviewed write grant the play is read-only. The app maps `PlaySnapshot` into these lane types
//   (`App/CheinDataL19GamesLive.swift`).
// - xmas-hunt (book / flip / hunting / finale) opens the native `journey-xmas` page (L05, live) instead of
//   the old xmas screen; that needs no L19 data.
//
// When nothing is registered (previews, CheinHost, tests) the pages keep their prototype sample data.

/// Which play a play-session link is about. Only explicit `activityId` / `topicId` params select one:
/// ticket or record ids from other lanes never select a real play.
public enum L19PlayScope: Sendable, Equatable, Hashable {
    case activity(Int)
    case topic(Int)

    public var id: Int {
        switch self {
        case .activity(let id): return id
        case .topic(let id): return id
        }
    }

    /// `activityId` wins over `topicId`; anything else (or a non-positive id) is no scope.
    public static func from(params: [String: String]) -> L19PlayScope? {
        if let raw = params["activityId"], let id = Int(raw), id > 0 { return .activity(id) }
        if let raw = params["topicId"], let id = Int(raw), id > 0 { return .topic(id) }
        return nil
    }
}

/// `PlaySnapshot.availability`, as the page needs it.
public enum L19PlayAvailability: Sendable, Equatable {
    case active
    case completed
    /// Not signed up for the activity (and not a lead spectator).
    case registrationRequired
    /// The server wants a ticket first: none, or one that has run out (402).
    case ticketRequired
    /// Paused, ended or not playable right now.
    case unavailable
    /// No stations configured yet.
    case empty
    /// A route mode this build does not know.
    case unknown
}

/// `PlayNodesResult.mode`: 1 city story, 2 free exploration, anything else unknown.
public enum L19PlayMode: Sendable, Equatable {
    case story
    case free
    case unknown
}

/// What the server asks for at a station (`PlayNodeTask` for city story). Anything this page cannot submit is `.other`.
public enum L19StationTask: Sendable, Equatable {
    case arrive
    case answer
    case scan
    case other
}

/// One answer option in server order; `id` is what the answer command sends.
public struct L19PlayOption: Sendable, Equatable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// One visible station (`PlaySnapshot.visibleNodes`), in server order.
public struct L19PlayStation: Sendable, Equatable {
    public let id: Int
    public let name: String
    public let address: String
    /// `storyText`, else `description`, else empty.
    public let story: String
    /// `passText`, else empty.
    public let passed: String
    public let done: Bool
    public let locked: Bool
    public let lockReason: String?
    public let task: L19StationTask
    /// The question for `.answer`; empty otherwise.
    public let question: String
    /// Choice options for `.answer`; empty means a typed answer.
    public let options: [L19PlayOption]
    /// The station must be reached (located arrive or its code) before the answer is accepted.
    public let needsArrival: Bool
    public let arrived: Bool
    /// The station runs a playkit (qa pick, dice, hint ladder, photo check…) or a task this page does not draw:
    /// it opens the app's full station page (`L19GamesData.l19StationPage`), as MP pages/play opens advanced-game.
    public let kit: Bool
    /// O5: the place is closed (已打烊 / weather lock) or unsafe right now; the page offers a safe way on, never "go there".
    public let closed: Bool
    /// The server's words for `closed` (营业状态, weather), else empty.
    public let closedReason: String
    /// The server lets this closed station be skipped (archived, 0 points) instead of played.
    public let skippable: Bool
    /// ui-1 play-story: the station's playkit is a branch (`branch:choose`); it opens the fork card.
    public private(set) var fork: Bool
    /// The chapter the station belongs to (`chapterId`), for the chapter narration; nil when the server sends none.
    public let chapterID: Int?
    /// ui-1 play-story: the branch was read this launch, still open and not chosen (the player closed the card). Only
    /// then the story shows the entry card; a branch not read yet or already ended draws none.
    public private(set) var forkOpen: Bool
    /// 这一站的特殊玩法里有七种题之一时，那一段配置的名字（`qa`、`hangman`、`sort`、`match`、`classify`、`branch`）。
    /// 只看站点配置，不开局。nil：没有，或主机还没给，照旧走站点页。
    public let questionKit: String?
    /// A skipped station can be marked done, but never earns a stamp.
    public let skipped: Bool

    public init(id: Int, name: String, address: String, story: String, passed: String, done: Bool, locked: Bool, lockReason: String?,
                task: L19StationTask = .other, question: String = "", options: [L19PlayOption] = [], needsArrival: Bool = false, arrived: Bool = false, kit: Bool = false,
                closed: Bool = false, closedReason: String = "", skippable: Bool = false,
                fork: Bool = false, chapterID: Int? = nil, forkOpen: Bool = false, questionKit: String? = nil, skipped: Bool = false) {
        self.id = id
        self.name = name
        self.address = address
        self.story = story
        self.passed = passed
        self.done = done
        self.locked = locked
        self.lockReason = lockReason
        self.task = task
        self.question = question
        self.options = options
        self.needsArrival = needsArrival
        self.arrived = arrived
        self.kit = kit
        self.closed = closed
        self.closedReason = closedReason
        self.skippable = skippable
        self.fork = fork
        self.chapterID = chapterID
        self.forkOpen = forkOpen
        self.questionKit = questionKit
        self.skipped = skipped
    }

    /// The same station once its branch kit has ended (no fork card, no entry card; the station page and its base
    /// task follow).
    /// Copies the value and changes only the fork fields, so fields added later are never reset.
    public func withoutFork() -> L19PlayStation {
        var copy = self
        copy.fork = false
        copy.forkOpen = false
        return copy
    }

    /// The same station with its branch read as open and not chosen yet (the entry card shows).
    public func withOpenFork() -> L19PlayStation {
        var copy = self
        copy.forkOpen = fork
        return copy
    }

    /// The story's entry card (先不选 · 还没选) is drawn for this station.
    public var showsForkEntry: Bool { fork && forkOpen && !done && !locked }

    /// The station's place as the server sends it (`latitude` / `longitude`, GCJ-02 for the mainland backend, the datum
    /// Apple Maps takes there): the run page's map and 开始导航. Nil when the server sends no valid pair.
    public private(set) var place: L19MapStop?

    /// The same station with its place (a pair out of range or not finite leaves it without one).
    public func placed(latitude: Double?, longitude: Double?) -> L19PlayStation {
        var copy = self
        if let latitude, let longitude, latitude.isFinite, longitude.isFinite,
           (-90.0...90.0).contains(latitude), (-180.0...180.0).contains(longitude), latitude != 0 || longitude != 0 {
            copy.place = L19MapStop(latitude: latitude, longitude: longitude, name: L19GameMaps.name(name))
        } else {
            copy.place = nil
        }
        return copy
    }
}

/// The last command of this run that the server has not settled for the page yet (journal + original receipt).
public enum L19Submission: Sendable, Equatable {
    /// Reading the original receipt after a restart or a lost reply.
    case checking(stationID: Int)
    /// Sent, no settled receipt yet. Not a failure; the same command is never sent twice.
    case pending(stationID: Int)
    /// The server's receipt confirms it.
    case confirmed(stationID: Int)
    /// The server settled it as not applied; `message` is the server's words.
    case failed(stationID: Int, message: String)

    public var stationID: Int {
        switch self {
        case .checking(let id), .pending(let id), .confirmed(let id), .failed(let id, _): return id
        }
    }
}

/// Why a command did not pass or was not sent. `server` carries the server's words verbatim.
public enum L19Refusal: Sendable, Equatable {
    case server(String)
    case tooFar(meters: Int?)
    case accuracyLow
    case locationOff
    case scanRequired
    /// The station cannot take this command now (locked, done, needs arrival first, not this build).
    case notOpen
    /// O5: the camera was refused (the scan falls back to the typed code).
    case cameraOff
    /// O5: the recognition model this station needs is unavailable.
    case modelUnavailable
    /// O5: the place is closed or unsafe now.
    case placeClosed
    /// The network failed before anything was sent; the same tap can be tried again.
    case network
    /// The sign-in expired before anything was sent.
    case signedOut
}

/// Result of one play command. Progress on the page only changes from `read`, never locally.
public enum L19CommandOutcome: Sendable, Equatable {
    /// Receipt and readback agree: the station is done (or arrived).
    case confirmed(L19PlayRead)
    /// A settled refusal (wrong answer, too far, wrong code): stay and say why.
    case rejected(L19Refusal, read: L19PlayRead?)
    /// Outcome unknown: the command is journaled and will be settled from its receipt.
    case pending(L19PlayRead?)
    /// Nothing was sent.
    case unavailable(L19Refusal)
}

/// What play-session shows for one play.
public struct L19PlayRead: Sendable, Equatable {
    public let scope: L19PlayScope
    public let title: String
    public let summary: String
    public let mode: L19PlayMode
    public let availability: L19PlayAvailability
    public private(set) var stations: [L19PlayStation]
    public let doneCount: Int
    /// The activity to sign up for when `availability == .registrationRequired`.
    public let activityID: Int?
    /// This build holds the reviewed write grant for this play; false shows the stations read-only.
    public let canSubmit: Bool
    public let submission: L19Submission?
    /// No network: the runtime answered with its last good read (old content). The page says so and, when it is on
    /// screen, keeps what it shows.
    public private(set) var showsLastGoodRead = false
    /// The run's dice seed from the server, when the server sends one: online D20 checks roll on it
    /// (`L19StoryRun.online`), so a roll is the same on every device and after a reinstall.
    public let rollSeed: String?
    /// O5: the unsettled command may be sent again with its journaled request id (the runtime verified the readback).
    public let retryAllowed: Bool
    /// O5: the play's content version; a change mid-play asks the player before the run goes on.
    public let contentVersion: String?
    /// ui-1 play-story: chapters that have a narration recording (https only). Empty draws no bar.
    public let narrations: [L19ChapterNarration]
    /// ui-1 play-story: the server's decision log (own route), as plain data for the run report. Empty when none.
    public let decisions: [L19StoryDecision]
    /// ui-1 play-chapter: the run's chapters in server order (open ones with their text, picture and recording; locked
    /// ones with their number and the title only when the server sends it). Empty draws no 章节 and no chapter page.
    public let chapters: [L19PlayChapter]
    /// The server says the run is over (route ENDED / CANCELLED / EXPIRED). Only then is an `unavailable` play 已结束.
    public let over: Bool
    /// The server's own line while the play is not playable (`timeNote`), else nil.
    public let unavailableNote: String?
    /// 这个主题的外观和配色（`stardust`、`paper`…；`default`、`red`…），玩家选中的宠物（`peng`、`douya`…）。没有就给 nil。
    public let lookFamily: String?
    public let lookPalette: String?
    public let pet: String?

    public init(
        scope: L19PlayScope,
        title: String,
        summary: String,
        mode: L19PlayMode,
        availability: L19PlayAvailability,
        stations: [L19PlayStation],
        doneCount: Int,
        activityID: Int?,
        canSubmit: Bool = false,
        submission: L19Submission? = nil,
        rollSeed: String? = nil,
        retryAllowed: Bool = false,
        contentVersion: String? = nil,
        narrations: [L19ChapterNarration] = [],
        decisions: [L19StoryDecision] = [],
        chapters: [L19PlayChapter] = [],
        over: Bool = false,
        unavailableNote: String? = nil,
        lookFamily: String? = nil,
        lookPalette: String? = nil,
        pet: String? = nil
    ) {
        self.scope = scope
        self.title = title
        self.summary = summary
        self.mode = mode
        self.availability = availability
        self.stations = stations
        self.doneCount = doneCount
        self.activityID = activityID
        self.canSubmit = canSubmit
        self.submission = submission
        self.rollSeed = rollSeed
        self.retryAllowed = retryAllowed
        self.contentVersion = contentVersion
        self.narrations = narrations
        self.decisions = decisions
        self.chapters = chapters
        self.over = over
        self.unavailableNote = unavailableNote
        self.lookFamily = lookFamily
        self.lookPalette = lookPalette
        self.pet = pet
    }

    /// The same read with other stations (used by the live side to close ended forks).
    /// Copies the value and changes only `stations`, so fields added later are never reset.
    public func replacingStations(_ stations: [L19PlayStation]) -> L19PlayRead {
        var copy = self
        copy.stations = stations
        return copy
    }

    /// The same read, marked as the runtime's last good read when `on` (no network).
    public func markingLastGood(_ on: Bool) -> L19PlayRead {
        var copy = self
        copy.showsLastGoodRead = on
        return copy
    }

    /// The same read with what this launch learned about the branch kits: an `ended` station is no longer a fork (its
    /// station page opens), an `open` one shows the entry card. Stations in neither set stay as the server read them.
    public func markingForks(ended: Set<Int>, open: Set<Int>) -> L19PlayRead {
        guard stations.contains(where: { $0.fork && (ended.contains($0.id) || open.contains($0.id)) }) else { return self }
        return replacingStations(stations.map { station in
            guard station.fork else { return station }
            if ended.contains(station.id) { return station.withoutFork() }
            return open.contains(station.id) ? station.withOpenFork() : station
        })
    }

    /// The narration of a station's chapter, when that chapter has one.
    public func narration(for station: L19PlayStation) -> L19ChapterNarration? {
        guard let chapter = station.chapterID else { return nil }
        return narrations.first { $0.id == chapter }
    }
}

/// 一站的特殊玩法里那道题，服务器给什么就是什么（JSON 原样，不带答案）。
public struct L19QuestionRead: Sendable, Equatable {
    /// `qa`、`hangman`、`sort`、`match`、`classify`、`branch`。
    public let kit: String
    /// 那一段配置，连同服务器记着的 `attempts`、`passed`、`lastFeedback`…
    public let config: Data
    /// 站点的题干；配置里没有题面时用。
    public let title: String
    /// 逐项判题的接口（`POST check`，用 `nodeId` 认题）能不能用。连线、分类没有它就走原来的画面。
    public let stepwise: Bool
    /// 这道题逐项判到哪了：`judges[nodeId]` 那一份。没判过是 nil。
    public let judge: Data?
    /// 上一次的提交还没有结果。
    public let unsettled: Bool
    public let canHint: Bool
    /// 这一局的编号，重玩会换。题在本机存的东西按它分开。
    public let run: String
    /// 限时的局取题那一刻还剩几秒，按服务器的钟算。不限时、服务器没给钟都是 nil。
    public let secondsLeft: Int?

    public init(kit: String, config: Data, title: String = "", stepwise: Bool = false, judge: Data? = nil, unsettled: Bool = false, canHint: Bool = false, run: String = "", secondsLeft: Int? = nil) {
        self.run = run; self.secondsLeft = secondsLeft
        self.kit = kit; self.config = config; self.title = title; self.stepwise = stepwise
        self.judge = judge; self.unsettled = unsettled; self.canHint = canHint
    }
}

/// 交一次。`requestID` 就是幂等键：同一个编号再来，只能结清或原样重放那一次，绝不新建一条。
public struct L19QuestionSend: Sendable, Equatable {
    public enum Way: Sendable, Equatable {
        /// 现有接口，动作名和字段不变（`SUBMIT_QA`、`SUBMIT_SORT`…）。
        case whole(action: String, payload: Data)
        /// 逐项判的第几次。
        case step(seq: Int, payload: Data)
    }
    public let requestID: String
    public let kit: String
    public let way: Way

    public init(requestID: String, kit: String, way: Way) { self.requestID = requestID; self.kit = kit; self.way = way }
}

/// 服务器对一次提交的回话。对错在 JSON 里，主机不另外解释。
public enum L19QuestionReply: Sendable, Equatable {
    /// 整份收下了：交过以后的那一段配置。
    case config(Data)
    /// 逐项判：`judges[nodeId]` 那一份。
    case judge(Data)
    /// 冷却没过，还要等几秒。没收。
    case wait(seconds: Double)
    /// 没收，不是答错（还没轮到、同时改了、参数不对）。
    case refused(String)
    /// 次数用完、过时、这一局已经结束。
    case over(String)
    /// 不知道收没收到。
    case unknown
    /// 什么都没发出去，这道题现在交不了（没登录、没有写权限、这种题不能逐项判）。
    case unavailable
}

/// 主机只引 `L19Games` 就能写这几个方法，不用再引 `SRStory`。
public typealias L19StoryToolsRead = StoryToolsRead
public typealias L19StoryToolsAct = StoryToolsAct
public typealias L19StoryToolsStop = StoryToolsStop
public typealias L19StoryToolsClue = StoryToolsClue
public typealias L19StoryToolsPast = StoryToolsPast
public typealias L19StoryToolsPerson = StoryToolsPerson
public typealias L19StoryThemeBag = StoryThemeBag
public typealias L19StoryThing = StoryThing

/// 工具卡上按了一下以后，主机的回话。
public enum L19StoryToolsReply: Sendable, Equatable {
    /// 办好了。带着新的一份就直接换上，没带就重读。
    case done(StoryToolsRead?)
    /// 服务器没收，原话。
    case refused(String)
    /// 不知道收没收到，重读一次，不自动再发。
    case unknown
    /// 做不了，什么都没发出去。
    case unavailable
}

@MainActor
public protocol L19GamesData: AnyObject {
    /// True when a player account is signed in.
    var l19SignedIn: Bool { get }
    /// `.loaded` — the play; `.empty` — the play cannot be opened for this account or build (a retry would
    /// not change it); `.failed` — network or server trouble, retryable. A journaled command from an earlier
    /// launch is settled from its original receipt here before progress is shown.
    func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead>
    /// `/api/play/arrive` with a one-shot fix (accuracy, sampling time, simulated flag, coordinate system).
    func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome
    /// `/api/play/answer`; the server judges it.
    func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome
    /// `/api/play/checkin` with a scanned or typed station code.
    func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome
    /// The camera scanner scan-entry uses; nil when the camera is not available in this build.
    func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView?
    /// The full station page for a `kit` station (playkit first, then its base task), on the same run as `l19Play`.
    func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView?
    /// O5: an opaque key of the signed-in account (memory only, never logged or sent). A change drops the open run.
    var l19AccountKey: String? { get }
    /// O5: send the unsettled command again with its journaled request id, only when `L19PlayRead.retryAllowed`.
    /// Never called automatically.
    func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome
    /// O5: pause the run's clock and keep its journal before leaving. False when the save could not be confirmed.
    func l19SaveAndExit(scope: L19PlayScope) async -> Bool
    /// O5: skip a closed / unsafe station where the server allows it (`L19PlayStation.skippable`).
    func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome
    /// ui-1 play-story: the branch playkit of a `fork` station, read through the same playkit runtime as the station
    /// page. `.empty` when the station has no branch kit for this account or build; `.failed` is retryable.
    func l19StoryFork(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19StoryForkRead>
    /// `CHOOSE` with the option id, through the station's playkit runtime (one command, one idempotency key).
    func l19ChooseFork(scope: L19PlayScope, stationID: Int, optionID: String) async -> L19StoryForkOutcome
    /// Settles or replays the frozen command after an unknown result: same key, never a new choice.
    func l19RetryFork(scope: L19PlayScope, stationID: Int) async -> L19StoryForkOutcome
    /// 这一站特殊玩法里的那道题，和站点页同一个运行时。`.empty`：不是七种题、有限时、或前面还有别的玩法没做，走站点页。
    func l19Question(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19QuestionRead>
    /// 交一次，见 `L19QuestionSend`。
    func l19SubmitQuestion(scope: L19PlayScope, stationID: Int, send: L19QuestionSend) async -> L19QuestionReply
    /// 要一句提示；没有就是 nil。
    func l19QuestionHint(scope: L19PlayScope, stationID: Int) async -> String?
    /// 游玩菜单里那几张卡的数据，字段见 `Checks/story/HANDOVER-tools.md`。`.empty`：主机没有接，界面只用 `L19PlayRead` 里有的；
    /// `.failed`：没读到，可以重试。
    func l19StoryTools(scope: L19PlayScope) async -> CheinLoad<StoryToolsRead>
    /// 卡上按了什么。`.reload` 不会来这里，界面自己重读。
    func l19StoryToolsAct(scope: L19PlayScope, act: StoryToolsAct) async -> L19StoryToolsReply
    /// 读掷骰状态：请求原样发出去，交回原文，HTTP 不是 200 也交。没送到是 nil。活动局页面不知道 `topicId`，空着的由主机补。
    func l19RunState(scope: L19PlayScope, request: L19RunRequest) async -> Data?
    /// 发掷骰动作，同上。只发一次；没登记的路径会被拦下，也是 nil。
    func l19RunSend(scope: L19PlayScope, request: L19RunRequest) async -> Data?
    /// 离某一站几米、在手机正前方哪边。不为它要权限。
    func l19StopFinder(scope: L19PlayScope) -> L19StopFinder?
    /// The end of a run (`App/PlayLiveFinish.swift`). True when the post editor can publish for this account.
    var l19CanPost: Bool { get }
    /// The run's ending and what is kept of it. `.empty`: this play has none; `.failed`: retryable.
    func l19FinishEnding(scope: L19PlayScope) async -> CheinLoad<L19FinishEnding>
    /// The app's own page for one part of the ending; nil when it cannot open now. `toSquare`: the ending letter's 去广场.
    func l19FinishPage(scope: L19PlayScope, part: L19FinishPart, toSquare: @escaping @MainActor () -> Void) -> AnyView?
    /// The next route after a completed run, only while its server switch is on. `.failed` is retryable.
    func l19FinishRoute(scope: L19PlayScope) async -> CheinLoad<L19FinishRoute>
    /// Whether the server lets this run be played again.
    func l19ReplayOffer(scope: L19PlayScope) async -> L19ReplayOffer
    /// The existing replay request. `.started` only after the server's read names the new run.
    func l19Replay(scope: L19PlayScope) async -> L19ReplayOutcome
    /// games-1226 S: the server offers its help ladder at this open stop, so the stop sheet shows 提示.
    func l19OffersHelp(scope: L19PlayScope, stationID: Int) async -> Bool
    /// The app's help ladder for the stop (hints, skip, answer, and the team's pool in a team run), as a sheet's page.
    /// `changed` runs when the server took one of them; `close` closes the sheet.
    func l19StopHelp(scope: L19PlayScope, stationID: Int, changed: @escaping () -> Void, close: @escaping () -> Void) -> AnyView?
    /// What the player can do after a refused arrival at the stop (next step, replacement stop, appeal); nil without one.
    func l19RefusedArrival(scope: L19PlayScope, stationID: Int, ways: L19RefusedArrivalWays) -> AnyView?
    /// The app's report sheet for a problem at the stop.
    func l19ReportIssue(scope: L19PlayScope, stationID: Int, close: @escaping () -> Void) -> AnyView?
    /// The tools of this run in the order they are listed: only those the server or the run says exist. Read inside a
    /// view's body, so an adapter that reads `@Observable` state redraws the list by itself. Empty draws no button.
    func l19Tools(scope: L19PlayScope) -> [L19LiveTool]
    /// A tool's own page, pushed in the tools sheet's stack; nil while the run cannot be opened.
    func l19ToolPage(scope: L19PlayScope, tool: L19LiveToolID) -> AnyView?
    /// The player moved a tool's switch (`L19LiveTool.isOn`).
    func l19SetTool(scope: L19PlayScope, tool: L19LiveToolID, on: Bool)
    /// Shows nothing. Mounted behind the play page for as long as it holds this run, for reads and sharing that belong to
    /// the run and not to a tool's page; nil when the run needs none.
    func l19RunHost(scope: L19PlayScope) -> AnyView?
}

/// What a finished run has to read again. Each part draws its row only when it is true.
public struct L19FinishEnding: Sendable, Equatable {
    /// The ending letter (`/api/play/ending`): opener and one block per stop; its page keeps it as a picture.
    public let letter: Bool
    /// The free exploration archive kept on the phone.
    public let archive: Bool
    /// The run's own ending record: badge, people, exhibits, photos.
    public let record: Bool
    /// The letter could not be read while another part is there.
    public let letterFailed: Bool

    public init(letter: Bool, archive: Bool, record: Bool, letterFailed: Bool = false) {
        self.letter = letter
        self.archive = archive
        self.record = record
        self.letterFailed = letterFailed
    }
}

public enum L19FinishPart: String, Sendable, Equatable {
    case letter, archive, record
}

/// The one route offered after a run. It opens the route's own page; it is not a sign-up.
public struct L19FinishRoute: Sendable, Equatable {
    public enum Target: Sendable, Equatable {
        case topic(Int)
        case activity(Int)
    }

    public let target: Target
    public let title: String?
    /// The server's one line about the route, or the place of a nearby one.
    public let detail: String?
    /// https only.
    public let cover: URL?
    /// Metres from the run's last located stop (never from the phone).
    public let distanceMeters: Double?

    public init(target: Target, title: String?, detail: String?, cover: URL?, distanceMeters: Double? = nil) {
        self.target = target
        self.title = title
        self.detail = detail
        self.cover = cover
        self.distanceMeters = distanceMeters
    }
}

public enum L19ReplayOffer: Sendable, Equatable {
    /// Not allowed, or not known: no button.
    case hidden
    case offered
    /// An earlier tap was sent and its result is still unknown; the next tap only checks it.
    case unconfirmed
}

public enum L19ReplayOutcome: Sendable, Equatable {
    case started
    case unconfirmed
    case failed
}

/// The ways on that the stop sheet itself has, for `l19RefusedArrival`. A nil way draws no button.
public struct L19RefusedArrivalWays {
    /// A new arrival with a new location reading, as 我到了.
    public let arriveAgain: (() -> Void)?
    public let scan: (() -> Void)?
    public let refresh: () -> Void
    /// Opens the replacement stop the server approved.
    public let openStation: (Int) -> Void

    public init(arriveAgain: (() -> Void)?, scan: (() -> Void)?, refresh: @escaping () -> Void, openStation: @escaping (Int) -> Void) {
        self.arriveAgain = arriveAgain
        self.scan = scan
        self.refresh = refresh
        self.openStation = openStation
    }
}

extension L19GamesData {
    public func l19StationPage(scope: L19PlayScope, stationID: Int) -> AnyView? { nil }
    public var l19AccountKey: String? { nil }
    public func l19RetryPending(scope: L19PlayScope) async -> L19CommandOutcome { .unavailable(.notOpen) }
    public func l19SaveAndExit(scope: L19PlayScope) async -> Bool { true }
    public func l19SkipClosed(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .unavailable(.notOpen) }
    public func l19StoryFork(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19StoryForkRead> { .empty }
    public func l19ChooseFork(scope: L19PlayScope, stationID: Int, optionID: String) async -> L19StoryForkOutcome { .unavailable }
    public func l19RetryFork(scope: L19PlayScope, stationID: Int) async -> L19StoryForkOutcome { .unavailable }
    public var l19CanPost: Bool { false }
    public func l19FinishEnding(scope: L19PlayScope) async -> CheinLoad<L19FinishEnding> { .empty }
    public func l19FinishPage(scope: L19PlayScope, part: L19FinishPart, toSquare: @escaping @MainActor () -> Void) -> AnyView? { nil }
    public func l19FinishRoute(scope: L19PlayScope) async -> CheinLoad<L19FinishRoute> { .empty }
    public func l19ReplayOffer(scope: L19PlayScope) async -> L19ReplayOffer { .hidden }
    public func l19Replay(scope: L19PlayScope) async -> L19ReplayOutcome { .failed }
    public func l19OffersHelp(scope: L19PlayScope, stationID: Int) async -> Bool { false }
    public func l19StopHelp(scope: L19PlayScope, stationID: Int, changed: @escaping () -> Void, close: @escaping () -> Void) -> AnyView? { nil }
    public func l19RefusedArrival(scope: L19PlayScope, stationID: Int, ways: L19RefusedArrivalWays) -> AnyView? { nil }
    public func l19ReportIssue(scope: L19PlayScope, stationID: Int, close: @escaping () -> Void) -> AnyView? { nil }
    public func l19Tools(scope: L19PlayScope) -> [L19LiveTool] { [] }
    public func l19ToolPage(scope: L19PlayScope, tool: L19LiveToolID) -> AnyView? { nil }
    public func l19SetTool(scope: L19PlayScope, tool: L19LiveToolID, on: Bool) {}
    public func l19RunHost(scope: L19PlayScope) -> AnyView? { nil }
    public func l19Question(scope: L19PlayScope, stationID: Int) async -> CheinLoad<L19QuestionRead> { .empty }
    public func l19SubmitQuestion(scope: L19PlayScope, stationID: Int, send: L19QuestionSend) async -> L19QuestionReply { .unavailable }
    public func l19QuestionHint(scope: L19PlayScope, stationID: Int) async -> String? { nil }
    public func l19StoryTools(scope: L19PlayScope) async -> CheinLoad<StoryToolsRead> { .empty }
    public func l19StoryToolsAct(scope: L19PlayScope, act: StoryToolsAct) async -> L19StoryToolsReply { .unavailable }
    public func l19RunState(scope: L19PlayScope, request: L19RunRequest) async -> Data? { nil }
    public func l19RunSend(scope: L19PlayScope, request: L19RunRequest) async -> Data? { nil }
    public func l19StopFinder(scope: L19PlayScope) -> L19StopFinder? { nil }
}
