import Foundation
import Testing
import CheinDesign
import CheinRoute
@testable import L05Journey

// ui-1 live-report: link params, mapping of live values, the order of the line, the page states and the routing.

private func node(_ id: String, _ name: String?, photo: String? = nil, score: Int? = nil) -> JourneyReportLiveNode {
    JourneyReportLiveNode(id: id, name: name, assist: nil, score: score, photoURL: photo)
}

private func report(
    nodes: [JourneyReportLiveNode] = [], account: String = "7", inProgress: Bool = false, legacy: Bool = false,
    nodesText: String? = "2/3", elapsedText: String? = "1:42", score: Int? = 905,
    result: JourneyReportLive.Result?? = .none
) -> JourneyReportLive {
    JourneyReportLive(
        account: account, legacy: legacy, result: result ?? (inProgress ? .inProgress : .cleared), finished: !inProgress, inProgress: inProgress,
        dateText: "12月10日", nodesText: nodesText, elapsedText: elapsedText, score: score, rank: 3,
        penaltyText: "-30", backpackItems: 2, runID: "55", activityID: "9", topicID: "4", nodes: nodes, shareURL: nil
    )
}

private let a = (31.2290, 121.4995)
private let b = (31.2421, 121.4879)

private func play(_ stops: [JourneyReportLiveStop], choices: [JourneyReportLiveChoice] = [], track: [JourneyReportLiveTrackPoint] = []) -> JourneyReportLivePlay {
    JourneyReportLivePlay(topicName: "外滩夜行", stops: stops, choices: choices, track: track)
}

// MARK: Ask

@Test func liveReportAskReadsOnlyPlainIds() {
    #expect(JourneyReportAsk.from(["activityId": "9", "runId": "55"]) == JourneyReportAsk(activityID: "9", runID: "55"))
    #expect(JourneyReportAsk.from(["topicId": "4"]) == JourneyReportAsk(topicID: "4"))
    // No activity and no topic → missing-param.
    #expect(JourneyReportAsk.from(["runId": "55"]) == nil)
    #expect(JourneyReportAsk.from([:]) == nil)
    // An id that is not a plain id never reads another run.
    #expect(JourneyReportAsk.from(["activityId": "9", "runId": "55 OR 1"]) == nil)
    #expect(JourneyReportAsk.from(["activityId": "09"]) == nil)
    #expect(JourneyReportAsk.params(["activityId": "9", "city": "sh", "i": "2"]) == ["activityId": "9"])
}

// MARK: Mapping

@Test func liveReportRouteKeepsTheReportOrderAndMatchesCoordinatesById() {
    let head = report(nodes: [node("12", "外滩源", photo: "https://img.example/a.jpg"), node("11", nil, photo: "http://img.example/b.jpg")])
    let stops = [
        JourneyReportLiveStop(nodeID: 11, name: "老码头", latitude: a.0, longitude: a.1),
        JourneyReportLiveStop(nodeID: 12, name: "外滩源", latitude: b.0, longitude: b.1)
    ]
    let route = JourneyReportLiveMapping.route(report: head, play: play(stops), memory: nil)
    #expect(route?.stops.map(\.id) == ["12", "11"])
    #expect(route?.stops[0].point == JourneyReportPoint(b.0, b.1))
    #expect(route?.stops[1].name.zh == "老码头")
    // https only.
    #expect(route?.stops[0].photo == "https://img.example/a.jpg")
    #expect(route?.stops[1].photo == nil)
}

@Test func liveReportDropsUnusableCoordinates() {
    let head = report(nodes: [node("1", "甲"), node("2", "乙"), node("3", "丙")])
    let stops = [
        JourneyReportLiveStop(nodeID: 1, name: "甲", latitude: 0, longitude: 0),
        JourneyReportLiveStop(nodeID: 2, name: "乙", latitude: 91, longitude: 121),
        JourneyReportLiveStop(nodeID: 3, name: "丙", latitude: nil, longitude: 121)
    ]
    let route = JourneyReportLiveMapping.route(report: head, play: play(stops), memory: nil)
    #expect(route?.located.isEmpty == true)
    #expect(route?.hasMap == false)
    #expect(route.flatMap { JourneyReportPath.build($0) } == nil)
}

@Test func liveReportStopWithoutAnyNameShowsItsNumber() {
    let route = JourneyReportLiveMapping.route(report: report(nodes: [node("1", nil), node("2", "  ")]), play: nil, memory: nil)
    #expect(route?.stops.map(\.name.zh) == ["第 1 站", "第 2 站"])
    #expect(JourneyReportLiveMapping.route(report: report(nodes: []), play: nil, memory: nil) == nil)
}

@Test func liveReportTimesComeFromTheMemoryTimeline() {
    let head = report(nodes: [node("1", "老码头"), node("2", "外滩源")])
    let memory = JourneyReportLiveMemory(participants: 3, moments: [
        JourneyReportLiveMoment(id: "m1", dayText: nil, place: "老码头", timeText: "19:32", text: nil, pictureURL: nil),
        JourneyReportLiveMoment(id: "m2", dayText: nil, place: "别处", timeText: "20:00", text: nil, pictureURL: nil)
    ])
    let route = JourneyReportLiveMapping.route(report: head, play: nil, memory: memory)
    #expect(route?.stops[0].time == "19:32")
    #expect(route?.stops[1].time == nil)
}

// MARK: Order of the line

@Test func liveReportLineOrderTrackThenWalkingThenStops() {
    let head = report(nodes: [node("1", "甲"), node("2", "乙")])
    let stops = [
        JourneyReportLiveStop(nodeID: 1, name: "甲", latitude: a.0, longitude: a.1),
        JourneyReportLiveStop(nodeID: 2, name: "乙", latitude: b.0, longitude: b.1)
    ]
    let track = [JourneyReportLiveTrackPoint(latitude: a.0, longitude: a.1), JourneyReportLiveTrackPoint(latitude: 31.235, longitude: 121.49),
                 JourneyReportLiveTrackPoint(latitude: b.0, longitude: b.1)]
    let leg = [JourneyReportPoint(a.0, a.1), JourneyReportPoint(31.236, 121.494), JourneyReportPoint(b.0, b.1)]

    let tracked = JourneyReportLiveMapping.route(report: head, play: play(stops, track: track), memory: nil)!
    #expect(JourneyReportPath.build(tracked, walkingLegs: [leg])?.source == .track)

    let untracked = JourneyReportLiveMapping.route(report: head, play: play(stops), memory: nil)!
    #expect(JourneyReportPath.build(untracked, walkingLegs: [leg])?.source == .walking)
    #expect(JourneyReportPath.build(untracked, walkingLegs: nil)?.source == .stopsOnly)

    // No play read at all: the stops have no coordinate → no map.
    let bare = JourneyReportLiveMapping.route(report: head, play: nil, memory: nil)!
    #expect(JourneyReportPath.build(bare) == nil)
}

// MARK: Extras

@Test func liveReportExtrasUseOwnChoicesAndStopNames() {
    let stops = [JourneyReportLiveStop(nodeID: 1, name: "甲", latitude: nil, longitude: nil),
                 JourneyReportLiveStop(nodeID: 2, name: "乙", latitude: nil, longitude: nil)]
    let choices = [JourneyReportLiveChoice(fromNodeID: 1, toNodeID: 2, at: "2026-12-10 14:02:00"),
                   JourneyReportLiveChoice(fromNodeID: 2, toNodeID: 99, at: nil)]
    let extras = JourneyReportLiveMapping.extras(play: play(stops, choices: choices), nearby: nil, zone: TimeZone(identifier: "Asia/Shanghai")!)
    #expect(extras?.choices.map(\.name.zh) == ["乙"])
    #expect(extras?.choices.first?.time == "14:02")
    // A phone in New York: the same Beijing 14:02 is 01:02 there.
    let away = JourneyReportLiveMapping.extras(play: play(stops, choices: choices), nearby: nil, zone: TimeZone(identifier: "America/New_York")!)
    #expect(away?.choices.first?.time == "01:02")
    #expect(extras?.nearby == nil)
    #expect(JourneyReportLiveMapping.extras(play: nil, nearby: nil) == nil)

    let nearby = JourneyReportLiveMapping.extras(play: nil, nearby: JourneyReportLiveNearby(activityID: 8, title: " ", coverURL: "ftp://x", distanceMeters: 600))
    #expect(nearby?.nearby?.activityID == 8)
    #expect(nearby?.nearby?.title == nil)
    #expect(nearby?.nearby?.cover == nil)
    #expect(JourneyReportLiveMapping.extras(play: nil, nearby: JourneyReportLiveNearby(activityID: 0, title: nil, coverURL: nil, distanceMeters: nil)) == nil)
}

// MARK: Missing fields

@Test func liveReportLeavesOutWhatTheServerDidNotSend() {
    #expect(JourneyReportLiveMapping.numbers(report(nodesText: nil, elapsedText: nil, score: nil)).isEmpty)
    let full = JourneyReportLiveMapping.numbers(report())
    #expect(full.map(\.value) == ["2 / 3", "1:42", "905"])
    // In progress: no 用时.
    #expect(JourneyReportLiveMapping.numbers(report(inProgress: true)).map(\.label.zh) == ["完成节点", "解谜分"])
    #expect(JourneyReportLiveMapping.rank(nil) == nil)
    #expect(JourneyReportLiveMapping.rank(0) == nil)
    #expect(JourneyReportLiveMapping.penalty("-30")?.zh == "−30 分")
    #expect(JourneyReportLiveMapping.penalty(nil) == nil)
    #expect(JourneyReportLiveMapping.backpack(nil) == nil)
    #expect(JourneyReportLiveMapping.backpack(2)?.zh == "2 件")
}

// MARK: States

@Test func liveReportStates() {
    #expect(JourneyReportLiveMapping.state(report()) == "normal")
    #expect(JourneyReportLiveMapping.state(report(inProgress: true)) == "in-progress")
    #expect(JourneyReportLiveMapping.state(report(legacy: true)) == "legacy")
    #expect(JourneyReportLiveMapping.pill(report(legacy: true))?.zh == "主题记录")
    #expect(JourneyReportLiveMapping.pill(report())?.zh == "通关")
    for failure in JourneyReportFailure.allCases {
        #expect(JourneyReportFailure.state(failure.rawValue) == failure.rawValue)
    }
    #expect(JourneyReportFailure.state("network") == "error")
    // Every failure is a state the page draws.
    let pageStates = L05Journey.pages.first { $0.id == "journey-report" }?.states ?? []
    for failure in JourneyReportFailure.allCases {
        #expect(pageStates.contains(failure.rawValue))
    }
}

/// The viewer holds every https stop photo in the report's order, each under its own stop.
@Test func liveReportViewerHoldsEveryStopPhoto() {
    let same = "https://img.example/a.jpg"
    let nodes = [node("1", "外滩源", photo: same), node("2", "圆明园路"), node("3", nil, photo: same),
                 node("4", "北苏州路", photo: "http://img.example/b.jpg")]
    let photos = JourneyReportLiveMapping.photos(report(nodes: nodes))
    #expect(photos.map(\.id) == [0, 2])
    #expect(photos.map(\.name.zh) == ["外滩源", "第 3 站"])
    #expect(JourneyReportLiveMapping.photos(nil).isEmpty)
}

/// A refused run keeps the server's reason on the Chinese page; English and a bare code get the page's own line.
@MainActor @Test func liveReportRefusalSaysTheServersReason() {
    let refused = JourneyReportFailure.refused(" 该局内容已不可查看 ")
    #expect(JourneyReportFailure.state(refused) == "no-permission")
    #expect(JourneyReportFailure.refusal(refused) == "该局内容已不可查看")
    let copy = JourneyReportPage.refusalCopy(JourneyReportFailure.refusal(refused))
    #expect(copy == CheinCopy(zh: "该局内容已不可查看", en: "Can't view right now"))
    for message in [nil, "", "RUN_REFUSED", "403"] as [String?] {
        let plain = JourneyReportFailure.refused(message)
        #expect(plain == JourneyReportFailure.noPermission.rawValue)
        #expect(JourneyReportFailure.refusal(plain) == nil)
    }
    #expect(JourneyReportPage.refusalCopy(nil) == CheinCopy(zh: "暂时不能查看", en: "Can't view right now"))
}

@MainActor private final class JourneyReportStub: JourneyReportData {
    var journeyReportAccount: String? = "7"
    func journeyReport(_ ask: JourneyReportAsk) async -> CheinLoad<JourneyReportLive> { .empty }
    func journeyReportMemory(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLiveMemory> { .empty }
    func journeyReportPlay(_ ask: JourneyReportAsk, runID: String?) async -> CheinLoad<JourneyReportLivePlay> { .empty }
    func journeyReportNearby(_ ask: JourneyReportAsk, report: JourneyReportLive, play: JourneyReportLivePlay?) async -> JourneyReportLiveNearby? { nil }
}

/// With the report provider, a hosted `journey-report` opens the new page (which reads its own params);
/// without it, it stays on missing-param as before.
@MainActor @Test func liveReportRoutesToTheNewPage() {
    CheinData.reset()
    #expect(L05Entry.resolve("journey-report", hosted: true) == .missing("missing-param"))
    CheinData.register(JourneyReportData.self, JourneyReportStub())
    #expect(L05Entry.resolve("journey-report", hosted: true) == .local)
    // The other report-family pages are unchanged.
    #expect(L05Entry.resolve("journey-settle", hosted: true) == .missing("missing-param"))
    #expect(L05Entry.resolve("journey-seats", hosted: true) == .missing("missing-param"))
    CheinData.reset()
}

// MARK: Review 12-22

@Test func liveReportPillForNotStartedAndForNoResult() {
    #expect(JourneyReportLiveMapping.pill(report(result: .some(.notStarted)))?.zh == "未开始")
    #expect(JourneyReportLiveMapping.pill(report(result: .some(.notStarted)))?.en == "Not started")
    #expect(JourneyReportLiveMapping.pill(report(result: .some(.ended)))?.zh == "已结束")
    // No result from the server → no pill.
    #expect(JourneyReportLiveMapping.pill(report(result: .some(nil))) == nil)
}

/// `runId` and `sessionId` are both `topic_route_session.id`: choices only when both are there and equal.
@Test func liveReportOwnRunNeedsBothIds() {
    #expect(JourneyReportOwnRun.matches(sessionID: 55, runID: "55"))
    #expect(!JourneyReportOwnRun.matches(sessionID: 55, runID: "56"))
    #expect(!JourneyReportOwnRun.matches(sessionID: 55, runID: nil))
    #expect(!JourneyReportOwnRun.matches(sessionID: 55, runID: " "))
    #expect(!JourneyReportOwnRun.matches(sessionID: nil, runID: "55"))
    #expect(!JourneyReportOwnRun.matches(sessionID: nil, runID: nil))
}

@Test func liveReportFailedRefreshKeepsTheReport() {
    let shown = report(nodes: [node("1", "甲")])
    var state = JourneyReportLiveState()
    state.report = shown
    state.route = JourneyReportLiveMapping.route(report: shown, play: nil, memory: nil)
    let before = state

    #expect(state.applyRefresh(.failed(message: "error"), account: "7") == false)
    #expect(state == before)
    #expect(state.applyRefresh(.empty, account: "7") == false)
    #expect(state == before)
    // Another account's answer never replaces it.
    #expect(state.applyRefresh(.loaded(report(nodes: [node("2", "乙")], account: "8")), account: "7") == false)
    #expect(state == before)

    let next = report(nodes: [node("1", "甲"), node("2", "乙")], nodesText: "3/3")
    #expect(state.applyRefresh(.loaded(next), account: "7") == true)
    #expect(state.report == next)
    #expect(state.route?.stops.count == 2)
}

@Test func liveReportRefreshNeedsAShownReport() {
    var empty = JourneyReportLiveState()
    #expect(empty.applyRefresh(.loaded(report()), account: "7") == false)
    #expect(empty.report == nil)
}

// MARK: Date line (review 12-22, follow-up)

@Test func liveReportDateUsesTheFinishTimeInBothLanguages() {
    var head = report()
    // 2026-12-10 12:00 UTC.
    head.finishedAt = Date(timeIntervalSince1970: 1_796_904_000)
    let utc = TimeZone(identifier: "UTC")!
    let date = JourneyReportLiveMapping.date(head, timeZone: utc)
    #expect(date?.zh == "12月10日")
    #expect(date?.en == "Dec 10")
    // The server's Chinese text is not used when a real time is there.
    #expect(date?.en.contains("月") == false)
}

@Test func liveReportDateFallsBackToTheServerText() {
    let head = report()
    #expect(head.finishedAt == nil)
    // Shown as sent, never parsed.
    #expect(JourneyReportLiveMapping.date(head) == CheinCopy(zh: "12月10日", en: "12月10日"))
    var bare = report()
    bare.dateText = nil
    #expect(JourneyReportLiveMapping.date(bare) == nil)
}

// MARK: Opened before the play is finished (12-26)

@Test func liveReportOpenedBeforeThePlayOffersRefreshNotShare() {
    var head = report(result: .some(.notStarted))
    head.finished = false
    #expect(JourneyReportLiveMapping.state(head) == "in-progress")
    #expect(JourneyReportLiveMapping.pill(head)?.zh == "未开始")
    head.result = .inProgress
    #expect(JourneyReportLiveMapping.state(head) == "in-progress")
    // A result the app does not know is not called unfinished; a finished run and a theme record stay as they were.
    head.result = nil
    #expect(JourneyReportLiveMapping.state(head) == "normal")
    head.result = .notStarted
    head.legacy = true
    #expect(JourneyReportLiveMapping.state(head) == "legacy")
    #expect(!JourneyReportLiveMapping.unfinished(report()))
}

@MainActor @Test func aProviderWithoutAccountChangesCountsNone() {
    #expect(JourneyReportStub().journeyReportAccountEpoch == 0)
}
