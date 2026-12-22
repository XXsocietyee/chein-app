import CheinRoute
import L04Passport
import L17Topics
import L19Games
import SwiftUI
import XCTest
@testable import Questify

/// r17 lane C: what the App hands to the L19 run page, the 探索目标 lesson card and the topic page.
@MainActor final class CheinRunLayerLiveTests: XCTestCase {
    private func snapshot(_ nodes: String, mode: Int = 1) throws -> PlaySnapshot {
        let json = "{\"topicId\":9,\"topicName\":\"Route\",\"mode\":\(mode),\"playable\":true,\"registered\":true,\"nodes\":\(nodes),\"chapters\":[]}"
        let wire = try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8))
        return try PlaySnapshot(scope: .topic(9), result: wire.decoded())
    }

    func testOnlyShopStopsOrScanStopsHaveCodes() throws {
        XCTAssertFalse(L19GamesLive.hasStationCodes(try snapshot(#"[{"nodeId":1,"merchantId":null},{"nodeId":2,"merchantId":0}]"#)))
        XCTAssertTrue(L19GamesLive.hasStationCodes(try snapshot(#"[{"nodeId":1,"merchantId":null},{"nodeId":2,"merchantId":81}]"#)))
        XCTAssertTrue(L19GamesLive.hasStationCodes(try snapshot(#"[{"nodeId":1,"merchantId":null,"needScan":true}]"#)))
        XCTAssertTrue(L19GamesLive.hasStationCodes(try snapshot(#"[{"nodeId":1}]"#)), "an older server does not say, so scanning stays")
    }

    func testTheTextCopyOpensReadOnly() throws {
        let snap = try snapshot(#"[{"nodeId":1,"name":"A","storyText":"Seen","done":true},{"nodeId":2,"name":"B","storyText":"Not yet","done":false}]"#)
        let owner = PlayRecoveryOwner(session: try .init(accountID: 7, epoch: 1, namespace: "fixture", token: "synthetic-token"))
        let archive = try XCTUnwrap(FreeExplorationStoryArchive(orientationSnapshot: snap, chapterStories: [:], owner: owner))
        let read = L19GamesLive.read(archive, scope: .topic(9))
        XCTAssertTrue(read.offline)
        XCTAssertFalse(read.canSubmit)
        XCTAssertEqual(read.stations.map(\.id), [1, 2])
        XCTAssertEqual(read.stations.first?.story, "Seen")
        XCTAssertEqual(read.stations.last?.story, "", "an unreached stop keeps only its name")
        XCTAssertEqual(read.stations.map(\.locked), [false, true])
    }

    func testFestivalLinesNeedACoveredRoute() {
        let window = FestivalWindow(key: "yuanxiao2027", name: "元宵", startAt: "", endAt: "")
        XCTAssertNil(L19GamesLive.festival(FestivalOverlay(active: nil, lines: [.enter: ["x"]])))
        XCTAssertEqual(L19GamesLive.festival(FestivalOverlay(active: window, lines: [.enter: ["x"], .checkinSuccess: ["y"]])),
                       L19Festival(enter: ["x"], checkin: ["y"], finish: []))
    }

    /// The usage wrapper is what the page talks to: every member must reach the live provider, not a protocol default.
    func testTheUsageWrapperPassesTheRunLayerThrough() async {
        final class Base: L19GamesData {
            var notes: [L19PlayNote] = []
            var l19SignedIn: Bool { true }
            func l19Play(scope: L19PlayScope) async -> CheinLoad<L19PlayRead> { .empty }
            func l19Arrive(scope: L19PlayScope, stationID: Int) async -> L19CommandOutcome { .pending(nil) }
            func l19Answer(scope: L19PlayScope, stationID: Int, answer: String) async -> L19CommandOutcome { .pending(nil) }
            func l19Scan(scope: L19PlayScope, stationID: Int, code: String) async -> L19CommandOutcome { .pending(nil) }
            func l19Scanner(onCode: @escaping (String) -> Void) -> AnyView? { nil }
            func l19Extras(scope: L19PlayScope) async -> L19PlayExtras? { L19PlayExtras(clocks: [L19PlayClock(id: "a", label: "b", value: 1, segments: 4)]) }
            func l19Speeds() -> AsyncStream<Double>? { AsyncStream { $0.finish() } }
            func l19CanReportIssue(scope: L19PlayScope) -> Bool { true }
            func l19ReportIssue(scope: L19PlayScope, stationID: Int?, choice: L19IssueChoice) async -> L19IssueOutcome { .unconfirmed }
            func l19Note(_ note: L19PlayNote, scope: L19PlayScope) { notes.append(note) }
        }
        let base = Base()
        let usage = L19GamesUsage(base, owner: { 7 }, record: { _ in })
        let scope = L19PlayScope.topic(12)
        let extras = await usage.l19Extras(scope: scope)
        XCTAssertEqual(extras?.clocks.map(\.id), ["a"])
        XCTAssertNotNil(usage.l19Speeds())
        XCTAssertTrue(usage.l19CanReportIssue(scope: scope))
        let outcome = await usage.l19ReportIssue(scope: scope, stationID: 1, choice: .stuck)
        XCTAssertEqual(outcome, .unconfirmed)
        usage.l19Note(.left, scope: scope)
        XCTAssertEqual(base.notes, [.left])
    }

    /// Owner 12-22: with no run id the usage event is the whole report. STUCK is held for older servers, so it is not
    /// 已收到; a queued choice is.
    func testStuckWithoutARunIsNotReceived() {
        final class Memory: AnalyticsQueueStoring {
            var queue: [AnalyticsQueuedEvent] = []
            func load(accountID: Int) -> [AnalyticsQueuedEvent]? { queue }
            func save(_ queue: [AnalyticsQueuedEvent], accountID: Int) -> Bool { self.queue = queue; return true }
        }
        let memory = Memory()
        let client = AnalyticsEventClient(accountID: 7, store: memory, isCurrent: { true }, post: { _ in false })
        let recorder = UsageMomentRecorder(consented: { true }, client: { client })
        let noRun = PlayFeedbackContext(topicID: "9", chapterID: "2", nodeID: "3", runID: nil, surface: .chapterEnd)
        XCTAssertEqual(L19GamesLive.reportWithoutRun(noRun, choice: .stuck) { recorder.record($0) }, .failed(""))
        XCTAssertTrue(memory.queue.isEmpty)
        XCTAssertEqual(L19GamesLive.reportWithoutRun(noRun, choice: .notFound) { recorder.record($0) }, .received)
        XCTAssertEqual(memory.queue.count, 1)
        XCTAssertEqual(L19GamesLive.reportWithoutRun(noRun, choice: .notFound) { _ in false }, .failed(""), "not queued is not received")
    }

    func testLessonMapping() {
        let grid = DailyGrid(text: "", cells: [.hit, .miss], streak: 2)
        let result = DailyAnswerResult(correct: true, correctOptionID: "b", teaseTopicID: 12, grid: grid)
        XCTAssertNil(L04PassportLive.result(result, number: 0).shareText, "no line is made up without the day's number")
        let question = L04PassportLive.question(DailyQuestion(date: "2026-12-22", no: 7, city: nil, prompt: "p",
            options: [.init(id: "a", text: "A"), .init(id: "b", text: "B")], answered: true, result: result))
        XCTAssertEqual(question.result?.shareText?.contains("#7"), true)
        XCTAssertEqual(question.result?.topicID, 12)
        let streak = L04PassportLive.streak(RetentionStreak(weekKey: "w", current: 1, best: 3, freezes: 1, freezeMax: 2, thisWeekDone: false,
                                                            weeks: [.init(weekKey: "w0", state: .frozen), .init(weekKey: "w", state: .open)]))
        XCTAssertEqual(streak.weeks.count, 8)
        XCTAssertEqual(Array(streak.weeks.suffix(2)), [.frozen, .open])
        XCTAssertEqual(streak.weeks.first, .unknown)
    }

    func testRatingsNeedThreeReviewsAndDifficultyIsOneOfThreeWords() throws {
        func topic(_ fields: String) throws -> L17LiveTopic {
            L17TopicsLiveFormat.topic(try JSONDecoder().decode(TopicDetail.self, from: Data("{\"id\":17,\"name\":\"Fixture\"\(fields)}".utf8)))
        }
        XCTAssertEqual(try topic(#","averageRating":4.8,"commentCount":2"#).rating, 0)
        XCTAssertEqual(try topic(#","averageRating":4.8,"commentCount":3"#).rating, 4.8)
        XCTAssertEqual(try topic(#","averageRating":4.8,"commentCount":3"#).reviews, 3)
        XCTAssertEqual(try topic(#","averageRating":4.8"#).rating, 4.8, "an older server sends no count")
        XCTAssertEqual(try topic(#","difficulty":"HARD""#).difficulty, "hard")
        XCTAssertEqual(try topic(#","difficulty":"brutal""#).difficulty, "")
        XCTAssertEqual(try topic("").difficulty, "")
    }
}
