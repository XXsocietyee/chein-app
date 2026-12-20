#if DEBUG
import XCTest
@testable import Questify

final class StudioRemotePreviewTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let story = StudioStory(title: "电台", style: .paper, scenes: [
        .init(game: .shake, prompt: "请摇动", payoff: "接通")
    ])

    func testExactPreviewRequiresTestDispatchAndCanonicalFileOnly() throws {
        let request = try StudioRemoteRoute.preview(story).request(baseURL: base, token: "unit")
        XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/preview"))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/vnd.chein.studio+json")
        XCTAssertEqual(request.httpBody, try story.encodedFile())
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        // A correctly shaped request alone must never pass the ordinary production gate.
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        var extra = request
        extra.httpBody = Data(#"{"format":"chein.studio/1","story":{},"run":1}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
        extra = request
        extra.setValue("application/json", forHTTPHeaderField: "Content-Type")
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
        extra = request
        extra.setValue(nil, forHTTPHeaderField: "Authorization")
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
        extra = request
        extra.httpShouldHandleCookies = true
        XCTAssertFalse(StudioRemoteRoute.accepts(extra, baseURL: base))
    }

    func testStartAndStateRequireExactTeamAndIdempotencyQuery() throws {
        let id = UUID()
        let start = try StudioRemoteRoute.start(7, id, story).request(baseURL: base, token: "unit")
        XCTAssertEqual(start.httpBody, try story.encodedFile())
        XCTAssertTrue(StudioRemoteRoute.accepts(start, baseURL: base))
        let prefix = base.absoluteString + "api/studio/channel/"
        XCTAssertEqual(start.url?.absoluteString, prefix + "start?teamId=7&requestId=\(id.uuidString)")
        var state = try StudioRemoteRoute.state(7).request(baseURL: base, token: "unit")
        XCTAssertEqual(state.httpMethod, "GET")
        XCTAssertNil(state.httpBody)
        XCTAssertTrue(StudioRemoteRoute.accepts(state, baseURL: base))
        for path in ["state?teamId=07", "state?teamId=-7", "state?teamId=7&teamId=7", "state?teamId=7#",
                     "state?other=7", "wrong?teamId=7"] {
            state.url = URL(string: prefix + path)
            XCTAssertFalse(StudioRemoteRoute.accepts(state, baseURL: base), path)
        }
        var invalid = start
        invalid.url = URL(string: prefix + "start?requestId=\(id.uuidString)&teamId=7")
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
        invalid = start
        invalid.httpMethod = "GET"
        XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
    }

    func testSignalsUseFixedCommandsAndRejectForeignReceipts() throws {
        let room = UUID()
        let event = StudioRemoteRoute.Signal(teamId: 7, roomId: room, revision: 3,
                                             requestId: UUID(), toSlot: 2, kind: "thanks")
        let route = StudioRemoteRoute.signal(event)
        var request = try route.request(baseURL: base, token: "unit")
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertEqual(request.httpBody, try route.request(baseURL: base, token: "unit").httpBody)
        let data = try XCTUnwrap(request.httpBody)
        request.httpBody = Data(data.dropLast()) + Data(#","fromSlot":9}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertThrowsError(try StudioRemoteRoute.signal(.init(teamId: 7, roomId: room, revision: 3,
                              requestId: UUID(), toSlot: 2, kind: "cash")).request(baseURL: base, token: "unit"))
        var state = StudioChannelState(roomId: room, revision: 3, scene: 1, game: "shake",
            prompt: "试一试", options: [], clue: nil, waiting: false, finished: false,
            feedback: nil, field: nil)
        XCTAssertTrue(state.valid)
        state.mySlot = 1
        state.peers = [.init(slot: 2, role: "B"), .init(slot: 3, role: "B")]
        state.signals = [.init(id: UUID(), fromSlot: 1, toSlot: 2, kind: "thanks", scene: 1)]
        XCTAssertTrue(state.follows(nil, for: route))
        state.signals = [.init(id: UUID(), fromSlot: 3, toSlot: 2, kind: "help", scene: 1)]
        XCTAssertFalse(state.valid)
    }

    func testOrderAnswerPreservesExactLinesAndRejectsInjectedFields() throws {
        let answer = StudioRemoteRoute.Answer(teamId: 7, roomId: UUID(), revision: 3, requestId: UUID(), answer: "甲\n乙")
        let route = StudioRemoteRoute.answer(answer)
        var request = try route.request(baseURL: base, token: "unit")
        XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
        XCTAssertEqual(request.httpBody, try route.request(baseURL: base, token: "unit").httpBody)
        let data = try XCTUnwrap(request.httpBody)
        let wire = try JSONDecoder().decode(StudioRemoteRoute.Answer.self, from: data)
        XCTAssertEqual(wire.answer, "甲\n乙")
        XCTAssertEqual(wire.requestId, answer.requestId)
        request.httpBody = Data(data.dropLast()) + Data(#","completed":true}"#.utf8)
        XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
    }

    func testPathsMatchFrozenSceneNumbersIncludingBranches() {
        let path = StudioRemoteReport.Path(route: .both, scenes: [1])
        XCTAssertTrue(StudioRemoteReport(playable: true, issues: [], paths: [path]).matches(story))
        var fork = story
        fork.scenes = [
            .init(game: .fork, prompt: "选路线", items: "东\n西", payoff: "走"),
            .init(game: .shake, prompt: "东", payoff: "到了", route: .first),
            .init(game: .shake, prompt: "西", payoff: "到了", route: .second)
        ]
        let first = StudioRemoteReport.Path(route: .first, scenes: [1, 2])
        let second = StudioRemoteReport.Path(route: .second, scenes: [1, 3])
        XCTAssertTrue(StudioRemoteReport(playable: true, issues: [], paths: [first, second]).matches(fork))
        XCTAssertFalse(StudioRemoteReport(playable: true, issues: [], paths: [first, first]).matches(fork))
        XCTAssertFalse(StudioRemoteReport(playable: true, issues: [], paths: [path]).matches(fork))
        XCTAssertTrue(StudioRemoteReport(playable: false, issues: [
            .init(scene: 0, code: "FILE", message: "请检查文件")
        ], paths: []).matches(story))
        XCTAssertFalse(StudioRemoteReport(playable: false, issues: [
            .init(scene: 2, code: "INVALID", message: "场次错误")
        ], paths: []).matches(story))
    }

    func testWaitingAndStaleOrCrossRoomReceipts() {
        let room = UUID()
        func snapshot(_ id: UUID, _ revision: Int, game: String = "partners") -> StudioChannelState {
            .init(roomId: id, revision: revision, scene: 1, game: game, prompt: "问", options: ["甲", "乙"],
                  clue: "只有本方的线索", waiting: true, finished: false, feedback: "", field: "")
        }
        let answer = StudioRemoteRoute.answer(.init(teamId: 7, roomId: room, revision: 2, requestId: UUID(), answer: "甲"))
        XCTAssertTrue(snapshot(room, 3).follows(nil, for: answer))
        XCTAssertFalse(snapshot(room, 2).follows(nil, for: answer))
        XCTAssertFalse(snapshot(UUID(), 3).follows(nil, for: answer))
        XCTAssertFalse(snapshot(room, 3, game: "quiz").valid)
        XCTAssertFalse(snapshot(room, 2).follows(snapshot(room, 3), for: .state(7)))
        XCTAssertTrue(snapshot(UUID(), 0).follows(snapshot(room, 3), for: .state(7)))
        let done = StudioChannelState(roomId: room, revision: 4, scene: 0, game: "", prompt: "", options: [],
                                      clue: "", waiting: false, finished: true, feedback: "结束", field: "")
        XCTAssertTrue(done.valid)
    }

    func testAdviceIsOptionalBoundedAndNeverChangesVerdict() throws {
        let decoder = JSONDecoder()
        let old = Data(#"{"playable":true,"issues":[],"paths":[{"route":"both","scenes":[1]}]}"#.utf8)
        let older = try decoder.decode(StudioRemoteReport.self, from: old)
        XCTAssertTrue(older.matches(story))
        XCTAssertTrue(older.advice(for: story).isEmpty)
        let bytes = Data(#"""
        {"playable":true,"issues":[],"paths":[{"route":"both","scenes":[1]}],"suggestions":[
            {"scene":0,"code":"FLOW","message":"全篇建议"},
            {"scene":1,"code":"CLUE","message":"提示建议"},
            {"scene":2,"code":"X","message":"无此场次"}
        ]}
        """#.utf8)
        let current = try decoder.decode(StudioRemoteReport.self, from: bytes)
        XCTAssertTrue(current.matches(story))
        XCTAssertEqual(current.advice(for: story).map(\.scene), [0, 1])
        let blocked = StudioRemoteReport(playable: false, issues: [.init(scene: 0, code: "FILE", message: "检查剧本")],
                                         paths: [], suggestions: current.suggestions)
        XCTAssertTrue(blocked.matches(story))
        XCTAssertTrue(blocked.advice(for: story).isEmpty)
        let malformed = Data(old.dropLast()) + Data(#","suggestions":"wrong"}"#.utf8)
        XCTAssertTrue(try decoder.decode(StudioRemoteReport.self, from: malformed).matches(story))
    }

    @MainActor func testHTTPAndBusiness401CannotSurfaceStalePrivateData() {
        for response in [(Data(), 401), (Data(#"{"code":401,"data":{"unexpected":true}}"#.utf8), 200),
                         (Data(#"{"code":"401"}"#.utf8), 200)] {
            XCTAssertThrowsError(try StudioRemoteAPI.decode(response) as StudioVaultIndex) {
                XCTAssertEqual($0 as? APIError, .unauthorized)
            }
        }
        let denied = Data(#"{"code":403}"#.utf8)
        XCTAssertThrowsError(try StudioRemoteAPI.decode((denied, 200)) as StudioVaultIndex) {
            XCTAssertEqual($0 as? APIError, .businessCode(403))
        }
    }
}
#endif
