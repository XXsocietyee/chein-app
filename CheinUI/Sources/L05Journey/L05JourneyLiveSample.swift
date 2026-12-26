#if DEBUG
import Foundation
import CheinRoute
import CheinDesign
import Observation

/// `<page>@live` picture states (PAGE-STANDARD "Pictures for 27"): the REAL live view of journey-report, journey-xmas,
/// p3-badge-wall, p3-stamp-album and p3-object-cards, fed by scripted answers that arrive late (a loading frame first),
/// in CheinHost and previews only. No real player, address or place of a player: public places and generic names.
/// The app never shows it (DEBUG only; `L05JourneyFlow` installs it only for the state `live`).
@MainActor enum L05LiveSample {
    static let pages: Set<String> = ["journey-report", "journey-xmas", "p3-badge-wall", "p3-stamp-album", "p3-object-cards", "journey-landing", "journey-seats", "journey-xmas-city"]

    /// batch 28: journey-seats has one picture state per outcome the live page draws (`live`, `live-unknown`, …).
    static let seatStates: Set<String> = ["live", "live-unknown", "live-refused", "live-signed-out", "live-denied", "live-error", "live-missing"]

    /// The lobby picture opens at its message, which stands below the fold (journey-seats only).
    private(set) static var opensAtMessage = false

    /// Whether `state` asks for the live view of `pageID`.
    static func isLive(pageID: String, state: String) -> Bool {
        state == "live" || (pageID == "journey-seats" && seatStates.contains(state))
    }

    /// The link params a live lobby arrives with (none for `live-missing`).
    static func seatsParams(state: String) -> [String: String] {
        state == "live-missing" ? [:] : ["registrationId": "31"]
    }

    /// For `state == "live"` on one of `pages`: registers the scripted providers and answers the state the page
    /// opens in (`normal`), else returns `state` unchanged.
    static func start(pageID: String, state: String) -> String {
        opensAtMessage = pageID == "journey-seats" && ["live-refused", "live-unknown"].contains(state)
        // batch 28: journey-settle has one picture per outcome (`live`, `live-rank`, `live-share`, `live-rate-failed`,
        // `live-signed-out`); the page keeps the state name so it opens on that step.
        if isSettleLive(pageID: pageID, state: state) {
            CheinData.register(L05JourneySettleData.self, L05SettleLiveSampleData(state: state))
            return state
        }
        guard isLive(pageID: pageID, state: state), pages.contains(pageID) else { return state }
        CheinData.register(L05JourneyData.self, L05JourneyLiveSampleData())
        CheinData.register(JourneyReportData.self, JourneyReportLiveSampleData())
        // batch 28: a seat invitation handed over by a link, answered late; the claim answers after the tap.
        if pageID == "journey-landing" { CheinData.register(L05JourneyInviteData.self, L05InviteLiveSampleData()) }
        // batch 28: one buyer's lobby, read late; invitation, withdrawal and hand-over answer after the same wait.
        if pageID == "journey-seats" { CheinData.register(L05JourneySeatsData.self, L05SeatsLiveSampleData(scenario: state)) }
        if pageID == "journey-xmas-city" { CheinData.register(L05XmasHuntData.self, L05XmasHuntLiveSampleData()) }
        return "normal"
    }

    /// The link params a live report arrives with.
    static let reportParams: [String: String] = ["activityId": "9", "runId": "55"]

    /// journey-report@live: the saved track through the four public stops along the Bund, so the page draws its
    /// route line without walking directions (the picture host has no network).
    static let reportTrack: [JourneyReportLiveTrackPoint] = {
        let points: [(Double, Double)] = [
            (31.2433, 121.4880), (31.2428, 121.4879), (31.2421, 121.4879), (31.2430, 121.4889),
            (31.2440, 121.4898), (31.2449, 121.4905), (31.2453, 121.4888), (31.2456, 121.4870)
        ]
        return points.map { JourneyReportLiveTrackPoint(latitude: $0.0, longitude: $0.1) }
    }()

    /// journey-report@live: the photo of stop 2, a CheinAssets picture.
    static let reportPhoto = JourneyReportLiveMapping.samplePhotoPrefix + "shanghai-slice.jpg"

    static let settleStates: Set<String> = ["live", "live-rank", "live-share", "live-rate-failed", "live-signed-out"]
    /// The link params a live settle arrives with.
    static let settleParams: [String: String] = ["activityId": "9", "runId": "55"]

    /// Whether `state` asks for the live view of journey-settle.
    static func isSettleLive(pageID: String, state: String) -> Bool {
        pageID == "journey-settle" && settleStates.contains(state)
    }

    /// Scripted answers come after a short wait, as a server's would.
    static func late() async {
        try? await Task.sleep(nanoseconds: 700_000_000)
    }
}

@MainActor private final class L05JourneyLiveSampleData: L05JourneyData {
    private var objects: [L05JourneyObjectLive] = [
        L05JourneyObjectLive(id: "o1", title: "旧书摊的诗集", category: "books", place: "福州路", picture: "", generating: false),
        L05JourneyObjectLive(id: "o2", title: "生煎", category: "food", place: "黄河路", picture: "", generating: false),
        L05JourneyObjectLive(id: "o3", title: "帆布包", category: "bags", place: "武康路", picture: "", generating: true),
        L05JourneyObjectLive(id: "o4", title: "铁皮青蛙", category: "toys", place: "城隍庙", picture: "", generating: false)
    ]

    let l05IsSignedIn = true
    let l05StampCameraEnabled = true

    func l05Promo() async -> CheinLoad<L05JourneyPromoLive> {
        await L05LiveSample.late()
        return .empty
    }

    func l05Xmas() async -> CheinLoad<L05JourneyXmasLive> {
        await L05LiveSample.late()
        return .loaded(L05JourneyXmasLive(cities: L05Xmas.cities.enumerated().map { index, city in
            L05JourneyXmasCity(id: city.id, trees: city.trees.count, routes: city.routes.count, lit: index == 1 ? 1 : 0)
        }))
    }

    func l05Badges() async -> CheinLoad<L05JourneyBadgeWallLive> {
        await L05LiveSample.late()
        func badge(_ id: String, _ family: L05JourneyBadgeLive.Family, _ name: String, _ en: String, track: Int = 0,
                   statement: String = "", condition: String = "", obtained: String? = nil, locked: Bool = false, image: String = "") -> L05JourneyBadgeLive {
            L05JourneyBadgeLive(id: id, code: id, family: family, name: name, nameEn: en, track: track, statement: statement,
                                condition: condition, obtained: obtained, locked: locked, image: image)
        }
        return .loaded(L05JourneyBadgeWallLive(badges: [
            // As the server answers: identities by code without a picture, a city medal with its template's picture,
            // an achievement this build has no pin for (the letter disc).
            badge("FIRST_STEP", .identity, "开始在场", "Start being here", track: 0, statement: "我不是路过，我开始在场。",
                  condition: "完成你的第一个有效节点", obtained: "2026-09-28"),
            badge("TOPIC_CLEAR", .identity, "完成一程", "Route complete", track: 0, obtained: "2026-12-18"),
            badge("bund", .city, "外滩源", "Rockbund", obtained: "2026-12-10", image: "roam-journey/pins/etch.jpg"),
            badge("night", .achievement, "夜行者", "Night walker", obtained: "2026-12-18"),
            badge("ID_CITY_PROPOSAL", .identity, "城市提案", "City proposal", track: 1, condition: "发布一条路线", locked: true)
        ], partial: false))
    }

    func l05Stamps(page: Int, pageSize: Int) async -> CheinLoad<L05JourneyStampPageLive> {
        await L05LiveSample.late()
        guard page <= 1 else { return .loaded(L05JourneyStampPageLive(stamps: [], hasMore: false)) }
        let pictures = ["fe-night.jpg", "shanghai-slice.jpg", "flavor-tour.jpg", "city-camera.jpg"]
        let captions = ["外滩夜色", "梧桐区", "弄堂早点", "苏州河"]
        let dates = ["12.18", "12.10", "11.28", "11.02"]
        return .loaded(L05JourneyStampPageLive(stamps: pictures.indices.map { index in
            L05JourneyStampLive(id: "s\(index + 1)", picture: pictures[index], caption: captions[index], date: dates[index])
        }, hasMore: false))
    }

    func l05Objects(category: String) async -> CheinLoad<L05JourneyObjectsLive> {
        await L05LiveSample.late()
        let picked = category == "all" || category.isEmpty ? objects : objects.filter { $0.category == category }
        return picked.isEmpty ? .empty : .loaded(L05JourneyObjectsLive(objects: picked))
    }

    func l05RenameObject(id: String, title: String) async -> L05JourneyRenameResult {
        await L05LiveSample.late()
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = objects.firstIndex(where: { $0.id == id }) else { return .failed(message: nil) }
        objects[index].title = trimmed
        return .renamed(title: trimmed)
    }

    func l05SaveStamp(jpeg: Data, caption: String) async -> L05JourneyStampSaveResult {
        await L05LiveSample.late()
        return .saved(id: 7001)
    }
}

@MainActor private final class JourneyReportLiveSampleData: JourneyReportData {
    let journeyReportAccount: String? = "sample"

    func journeyReport(_ ask: JourneyReportAsk) async -> CheinLoad<JourneyReportLive> {
        await L05LiveSample.late()
        let names = ["外滩源", "圆明园路", "乍浦路桥", "北苏州路"]
        let scores = [150, 120, 160, 145]
        return .loaded(JourneyReportLive(
            account: "sample", legacy: false, result: .cleared, finished: true, inProgress: false,
            dateText: "12月18日", nodesText: "4/4", elapsedText: "1:14", score: 575, rank: 2,
            penaltyText: "-20", backpackItems: 3, runID: ask.runID, activityID: ask.activityID, topicID: ask.topicID,
            // One stop with the player's photo (a bundled picture: no network in the picture host).
            nodes: names.indices.map { JourneyReportLiveNode(id: "\($0 + 1)", name: names[$0], assist: nil, score: scores[$0],
                                                             photoURL: $0 == 1 ? L05LiveSample.reportPhoto : nil) },
            shareURL: nil
        ))
    }

    func journeyReportMemory(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLiveMemory> {
        await L05LiveSample.late()
        return .empty
    }

    func journeyReportPlay(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLivePlay> {
        await L05LiveSample.late()
        // Public places along the Bund (no player's own location).
        let stops = [
            JourneyReportLiveStop(nodeID: 1, name: "外滩源", latitude: 31.2433, longitude: 121.4880),
            JourneyReportLiveStop(nodeID: 2, name: "圆明园路", latitude: 31.2421, longitude: 121.4879),
            JourneyReportLiveStop(nodeID: 3, name: "乍浦路桥", latitude: 31.2449, longitude: 121.4905),
            JourneyReportLiveStop(nodeID: 4, name: "北苏州路", latitude: 31.2456, longitude: 121.4870)
        ]
        let choices = [
            JourneyReportLiveChoice(fromNodeID: 1, toNodeID: 2, at: "2026-12-18 19:02:10"),
            JourneyReportLiveChoice(fromNodeID: 2, toNodeID: 3, at: "2026-12-18 19:31:40")
        ]
        return .loaded(JourneyReportLivePlay(topicName: "外滩夜行", stops: stops, choices: choices, track: L05LiveSample.reportTrack))
    }

    func journeyReportNearby(_ ask: JourneyReportAsk, report: JourneyReportLive, play: JourneyReportLivePlay?) async -> JourneyReportLiveNearby? {
        await L05LiveSample.late()
        return JourneyReportLiveNearby(activityID: 12, title: "苏州河晨跑", coverURL: nil, distanceMeters: 640)
    }
}

/// `journey-landing@live`: one seat invitation in the slot (taken once), read after a short wait. A tap on
/// 领取同行席位 answers seat 2 after the same wait. Generic names only.
@MainActor private final class L05InviteLiveSampleData: L05JourneyInviteData {
    private var slot = L05HandOver<String>()
    let l05HandOvers = 1

    init() {
        slot.put("sample-seat", owner: "sample")
    }

    func l05TakeLanding() -> (any L05InviteLanding)? {
        guard slot.take(owner: "sample") != nil else { return nil }
        return L05InviteLiveSampleLanding()
    }
}

@MainActor @Observable private final class L05InviteLiveSampleLanding: L05InviteLanding {
    private(set) var l05Live: L05LandingLive = .loading
    let l05SignInShown = false
    private var content = L05LandingContent(
        kind: .seat, inviterName: "小周", title: "外滩夜行",
        facts: [.inviteValid("12月24日 21:00")],
        modes: [
            L05LandingMode(key: "SHARED_TEAM", name: .together, note: .teamScore, reason: nil, available: true,
                           rules: [L05LandingRule(kind: .hint, on: true), L05LandingRule(kind: .progress, on: true),
                                   L05LandingRule(kind: .score, on: true), L05LandingRule(kind: .team, on: true, count: "2/4")]),
            L05LandingMode(key: "SOLO", name: .solo, note: nil, reason: nil, available: true,
                           rules: [L05LandingRule(kind: .hint, on: false), L05LandingRule(kind: .progress, on: false),
                                   L05LandingRule(kind: .score, on: false)])
        ],
        activeMode: "SHARED_TEAM", primary: .claimSeat, activityID: "9", topicID: "4"
    )

    func l05Load() {
        l05Live = .loading
        Task { @MainActor in
            await L05LiveSample.late()
            l05Live = .ready(content)
        }
    }

    func l05SelectMode(_ key: String) {
        content.activeMode = key
        l05Live = .ready(content)
    }

    func l05Claim() {
        guard !content.busy, !content.claimed else { return }
        content.busy = true
        l05Live = .ready(content)
        Task { @MainActor in
            await L05LiveSample.late()
            content.busy = false
            content.claimed = true
            content.seatNo = "2"
            content.facts = [.seat("2")]
            content.primary = .enterRun
            l05Live = .ready(content)
        }
    }

    func l05SignIn() {}
}
/// `journey-seats@live…`: a buyer's lobby of four seats (generic names, no real person): the buyer, a claimed seat,
/// a waiting invitation and an open seat that can be handed over. The scenario picks the outcome the page shows first.
@MainActor private final class L05SeatsLiveSampleData: L05JourneySeatsData {
    let scenario: String
    let l05SeatsAccount: String? = "sample"

    init(scenario: String) { self.scenario = scenario }

    func l05Lobby(registrationID: String) -> (any L05SeatsLobby)? {
        L05SeatsLiveSampleLobby(scenario: scenario)
    }
}

@MainActor @Observable private final class L05SeatsLiveSampleLobby: L05SeatsLobby {
    private(set) var l05Live: L05SeatsLive = .loading
    let l05SignInShown = false
    private(set) var l05InviteLink: String?
    let l05PlayPage: String? = "play-session?activityId=9&topicId=4"
    private let scenario: String
    private var transfers = 0
    private var content = L05SeatsContent(
        title: "外滩夜行", meName: "小周", showsParty: true, occupied: 2, seatCount: 4,
        circles: [
            L05SeatCircle(no: 1, kind: .me, initial: "小"),
            L05SeatCircle(no: 2, kind: .claimed),
            L05SeatCircle(no: 3, kind: .invited),
            L05SeatCircle(no: 4, kind: .open, tappable: true)
        ],
        canInvite: true, openCount: 1,
        invited: [
            L05SeatInvited(id: "3002", no: 2, kind: .claimed),
            L05SeatInvited(id: "3003", no: 3, kind: .invited, expires: "12月25日 21:00", canCancel: true)
        ],
        modes: [
            L05LandingMode(key: "SHARED_TEAM", name: .together, note: .teamScore, reason: nil, available: true, rules: []),
            L05LandingMode(key: "SOLO", name: .solo, note: nil, reason: nil, available: true, rules: [])
        ],
        transferable: [4], canGoToStart: true
    )

    init(scenario: String) {
        self.scenario = scenario
        if scenario == "live-unknown" { content.unconfirmed = true }
        if scenario == "live-refused" { content.actionError = "邀请失败" }
    }

    private var answer: L05SeatsLive {
        switch scenario {
        case "live-signed-out": return .signedOut
        case "live-denied": return .denied(nil)
        case "live-error": return .failed
        default: return .ready(content)
        }
    }

    func l05Load() {
        if case .ready = l05Live {} else { l05Live = .loading }
        Task { @MainActor in
            await L05LiveSample.late()
            l05Live = answer
            l05Reads += 1
        }
    }

    func l05ReloadOnShow() { l05Load() }

    private(set) var l05Reads = 0

    func l05Refresh() async {
        await L05LiveSample.late()
        l05Live = answer
        l05Reads += 1
    }

    func l05Invite() {
        guard !content.writing else { return }
        content.writing = true
        content.actionError = nil
        l05Live = .ready(content)
        Task { @MainActor in
            await L05LiveSample.late()
            content.writing = false
            content.unconfirmed = false
            content.hasInviteLink = true
            // The app's own link stands in for a seat link: the sample carries no code.
            l05InviteLink = CheinShareLink.link()
            l05Live = .ready(content)
        }
    }

    func l05InviteShared() {
        content.hasInviteLink = false
        l05InviteLink = nil
        l05Live = .ready(content)
    }

    func l05Cancel(_ invitationID: String) {
        guard !content.writing else { return }
        content.writing = true
        l05Live = .ready(content)
        Task { @MainActor in
            await L05LiveSample.late()
            content.writing = false
            content.invited.removeAll { $0.id == invitationID }
            content.circles = content.circles.map { $0.no == 3 ? L05SeatCircle(no: 3, kind: .open, tappable: true) : $0 }
            content.openCount = 2
            content.transferable = [3, 4]
            l05Live = .ready(content)
        }
    }

    /// The first hand-over gets no clear answer, the second (the same form) is accepted.
    func l05Transfer(seat: Int, name: String, phone: String) async -> L05SeatTransferResult {
        await L05LiveSample.late()
        transfers += 1
        guard transfers > 1 else { return .unconfirmed }
        content.transferable.removeAll { $0 == seat }
        content.circles = content.circles.map { $0.no == seat ? L05SeatCircle(no: seat, kind: .invited) : $0 }
        content.invited.append(L05SeatInvited(id: "300\(seat)", no: seat, kind: .invited, expires: "12月25日 21:00", canCancel: true))
        content.openCount = max(content.openCount - 1, 0)
        l05Live = .ready(content)
        return .sent
    }

    func l05SignIn() {}
}
/// `journey-xmas-city@live`: the sample city with a published topic for each route and a paused run on the first one.
@MainActor private final class L05XmasHuntLiveSampleData: L05XmasHuntData {
    func l05XmasCity(id: String) async -> CheinLoad<L05City> {
        await L05LiveSample.late()
        guard let city = L05Xmas.city(id) else { return .empty }
        return .loaded(L05City(
            id: city.id, name: city.name, blurb: city.blurb, best: city.best, trees: city.trees,
            routes: city.routes.enumerated().map { index, route in
                L05Route(name: route.name, kilometers: route.kilometers, minutes: route.minutes, story: route.story, rests: route.rests,
                         from: route.from, fit: route.fit, paid: route.paid, stops: route.stops, topicID: String(701 + index))
            }))
    }

    func l05XmasUnfinished(topicIDs: [String]) async -> String? { topicIDs.first }
}
/// `journey-settle@live…`: one finished run, read after a short wait; the board, a rating and a share link answer
/// the same way. Generic names and a public route only.
@MainActor private final class L05SettleLiveSampleData: L05JourneySettleData {
    let state: String
    let l05SettleAccountEpoch = 0
    let l05SettleReadAgain = 0

    init(state: String) { self.state = state }

    func l05OpenSettle(_ ask: JourneySettleAsk) -> (any L05SettleRun)? { L05SettleLiveSampleRun(state: state) }
}

@MainActor @Observable private final class L05SettleLiveSampleRun: L05SettleRun {
    private(set) var l05Live: L05SettleLive = .loading
    private(set) var l05Rank = L05SettleRank(tabs: [.everyone, .team], scope: .everyone)
    private(set) var l05Rate: L05SettleRate = .idle
    let l05SignInShown = false
    private let state: String

    init(state: String) {
        self.state = state
        if state == "live-rate-failed" { l05Rate = .failed(.kept) }
    }

    private static let content = L05SettleContent(
        title: "外滩夜行", result: .cleared, dateText: "12月23日", score: 860, nodesText: "6/6", rank: 4,
        assistedCount: 1, flawless: false, start: nil, coverURL: nil, canShare: true,
        medalName: "外滩守夜人", quote: "钟声落下，灯还亮着。"
    )

    private static func board(_ kind: L05SettleRankKind) -> [L05SettleRankEntry] {
        if kind == .team {
            return [L05SettleRankEntry(id: "t1", place: 1, name: "小周", avatarURL: nil, score: "880", mine: false),
                    L05SettleRankEntry(id: "t2", place: 2, name: "探索者", avatarURL: nil, score: "860", mine: true)]
        }
        let names = ["阿青", "小林", "米粒", "探索者", "橙子", "老陈"]
        let scores = ["990", "940", "905", "860", "820", "760"]
        return names.indices.map { index in
            L05SettleRankEntry(id: "e\(index)", place: index + 1, name: names[index], avatarURL: nil, score: scores[index], mine: index == 3)
        }
    }

    func l05Load() {
        l05Live = .loading
        Task { @MainActor in
            await L05LiveSample.late()
            l05Live = state == "live-signed-out" ? .signedOut : .ready(Self.content)
            if state == "live-rank" { l05LoadRank() }
        }
    }

    func l05SignIn() {}

    func l05LoadRank() {
        let scope = l05Rank.scope ?? .everyone
        l05Rank.phase = .loading
        Task { @MainActor in
            await L05LiveSample.late()
            l05Rank.phase = .ready(Self.board(scope))
            l05Rank.basis = scope == .team ? .tasks : .stops
            l05Rank.windowText = scope == .everyone && l05Rank.period == .week ? "2026.12.21 – 2026.12.27" : nil
        }
    }

    func l05SelectRankScope(_ kind: L05SettleRankKind) {
        l05Rank.scope = kind
        l05LoadRank()
    }

    func l05SelectRankPeriod(_ period: L05SettleRankPeriod) {
        l05Rank.period = period
        l05LoadRank()
    }

    func l05RefreshRank() async -> L05SettleRefresh {
        l05LoadRank()
        await L05LiveSample.late()
        return .done
    }

    func l05Submit(_ review: L05SettleReview) {
        guard l05Rate != .busy, l05Rate != .thanks else { return }
        l05Rate = .busy
        Task { @MainActor in
            await L05LiveSample.late()
            l05Rate = .thanks
        }
    }

    func l05IssueShareLink() async -> String? {
        await L05LiveSample.late()
        return nil
    }
}
#endif
