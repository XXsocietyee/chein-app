import XCTest
import L09ClubOffice
@testable import Questify

/// `club-director` live (`L09DirectorLive` around `PlayDirectorCoordinator`): the CLUB projection in the page's value
/// types (each stage, controls only where `availableActions` and `allows` permit), a lost answer that locks the console
/// until a read settles it, and a revision conflict that reads again.
@MainActor final class L09DirectorLiveTests: XCTestCase {
    private static func projection(_ status: String, actions: [String], revision: Int = 2, extra: String = "") throws -> PlayDirectorProjection {
        let club = #"{"topicName":"外滩夜行 · 霓虹拾光","topicId":3021,"readiness":{"requiredStations":2,"readyStations":2,"teamsReady":true,"blockers":[]},"stations":[{"nodeId":701,"nodeName":"外白渡桥","status":"PAUSED","pauseReason":"商家临时排队"},{"nodeId":702,"nodeName":"礼查饭店","status":"ACTIVE","pendingVerificationCount":2}],"teams":[{"teamId":61,"name":"一队 · 梧桐","status":"RUNNING","completedNodes":2,"totalNodes":5,"memberCount":2},{"teamId":62,"status":"COMPLETED","completedNodes":5,"totalNodes":5,"memberCount":1}],"roles":[{"teamId":61,"memberId":9101,"memberName":"林夏","roleCode":"GUIDE","roleName":"向导","confirmationStatus":"CONFIRMED"},{"teamId":61,"memberId":9102,"memberName":"Kiki Zhang","roleCode":"","confirmationStatus":"JOINED"}],"roleOptions":[{"roleCode":"GUIDE","roleName":"向导"}],"chapterOptions":[{"chapterId":82,"title":"第二章 · 霓虹拾光","waitingTeams":2}],"leaderboardVisible":false,"submissions":[{"submissionId":91,"teamId":61,"nodeName":"礼查饭店","status":"PENDING"}],"broadcasts":[]\#(extra)}"#
        let list = actions.map { "\"\($0)\"" }.joined(separator: ",")
        let raw = try PlayExperienceSyntheticFixtures.wire(#"{"perspective":"CLUB","activityId":41,"sessionId":501,"revision":\#(revision),"status":"\#(status)","availableActions":[\#(list)],"club":\#(club)}"#)
        return try PlayDirectorProjection(raw, activityID: 41)
    }

    private static let all: Set<PlayDirectorAction> = Set(PlayDirectorAction.allCases)
    private static let everything = ["PREPARE", "START", "FINISH", "ASSIGN_ROLES", "TAKEOVER_ROLE", "BROADCAST", "UNLOCK_CHAPTER",
                                     "SET_LEADERBOARD_VISIBILITY", "CLUB_STATION_PAUSE", "CLUB_STATION_RESUME", "CLUB_REJECT_SUBMISSION"]

    // MARK: Mapping

    func testStatusesMapToTheDesignStages() {
        XCTAssertEqual(L09DirectorMap.stage("NOT_PREPARED"), .notStarted)
        XCTAssertEqual(L09DirectorMap.stage("DRAFT"), .notStarted)
        XCTAssertEqual(L09DirectorMap.stage("PREPARING"), .preparing)
        XCTAssertEqual(L09DirectorMap.stage("READY"), .preparing)
        XCTAssertEqual(L09DirectorMap.stage("RUNNING"), .running)
        XCTAssertEqual(L09DirectorMap.stage("PAUSED"), .paused)
        XCTAssertEqual(L09DirectorMap.stage("FINISHED"), .ended)
        XCTAssertEqual(L09DirectorMap.stage("CANCELLED"), .ended)
    }

    func testRunningDeskOffersWhatTheServerAllows() throws {
        let desk = L09DirectorMap.desk(try Self.projection("RUNNING", actions: Self.everything), admitted: Self.all, recapReady: true)
        XCTAssertEqual(desk.stage, .running)
        XCTAssertEqual(desk.title, "外滩夜行 · 霓虹拾光")
        XCTAssertEqual(desk.topicID, 3021)
        // PREPARE is listed but `allows` refuses it while running; START needs READY.
        XCTAssertFalse(desk.controls.contains(.prepare))
        XCTAssertFalse(desk.controls.contains(.start))
        for control in [L09DirControl.finish, .unlock, .assign, .takeover, .broadcast, .leaderboard, .pause, .resume, .reject] {
            XCTAssertTrue(desk.controls.contains(control), control.rawValue)
        }
        XCTAssertEqual(desk.incidents.map(\.kind), [.paused, .backlog, .pendingSubmit])
        XCTAssertEqual(desk.incidents.map(\.modes), [[.resume], [.pause], [.reject]])
        XCTAssertEqual(desk.stations.map(\.state), [.paused, .active])
        XCTAssertEqual(desk.teams.map(\.state), [.running, .completed])
        XCTAssertNil(desk.teams[1].name)
        XCTAssertEqual(desk.chapters.map(\.id), [82])
    }

    func testControlsHideWhenTheActionIsNotAvailableOrTheBuildCannotSend() throws {
        let only = L09DirectorMap.desk(try Self.projection("RUNNING", actions: ["FINISH"]), admitted: Self.all, recapReady: true)
        XCTAssertEqual(only.controls, [.finish])
        XCTAssertTrue(only.chapters.isEmpty)
        XCTAssertTrue(only.incidents.allSatisfy { $0.modes.isEmpty })
        let closed = L09DirectorMap.desk(try Self.projection("RUNNING", actions: Self.everything), admitted: [], recapReady: true)
        XCTAssertTrue(closed.controls.isEmpty)
        XCTAssertTrue(closed.incidents.allSatisfy { $0.modes.isEmpty })
    }

    func testControlsAreTheServerListThatAllowsAndTheGateAdmits() throws {
        let projection = try Self.projection("RUNNING", actions: Self.everything)
        // Build's first list: no TAKEOVER_ROLE, no CLUB_STATION_RESUME.
        let gate: Set<PlayDirectorAction> = [.prepare, .start, .finish, .unlock, .assign, .broadcast, .visibility, .pause, .reject]
        let desk = L09DirectorMap.desk(projection, admitted: gate, recapReady: true)
        XCTAssertFalse(desk.controls.contains(.takeover))
        XCTAssertFalse(desk.controls.contains(.resume))
        // The pair: without RESUME no stop can be paused (neither 暂停本站 nor 兜底完成).
        XCTAssertFalse(desk.controls.contains(.pause))
        XCTAssertEqual(desk.incidents.map(\.modes), [[], [], [.reject]])
        XCTAssertTrue(desk.controls.isSuperset(of: [.finish, .unlock, .assign, .broadcast, .leaderboard, .reject]))
        XCTAssertTrue(L09DirectorMap.desk(projection, admitted: [], recapReady: true).controls.isEmpty)
    }

    func testFallbackCompletionNeedsTheStopsOnePlan() throws {
        let plan = #","stations":[{"nodeId":703,"nodeName":"上海大厦","status":"ACTIVE","pendingVerificationCount":1,"fallbackPlanOptions":[{"planCode":"INDOOR","version":2}]}]"#
        let raw = try PlayExperienceSyntheticFixtures.wire(#"{"perspective":"CLUB","activityId":41,"sessionId":501,"revision":2,"status":"RUNNING","availableActions":["CLUB_STATION_PAUSE","CLUB_STATION_RESUME"],"club":{"teams":[]\#(plan)}}"#)
        let projection = try PlayDirectorProjection(raw, activityID: 41)
        let desk = L09DirectorMap.desk(projection, admitted: Self.all, recapReady: true)
        XCTAssertEqual(desk.incidents.map(\.modes), [[.pause, .fallback]])
        let pause = L09DirectorMap.command(.pauseStation(nodeID: 703, reason: "排队过长", fallbackPlan: false), projection: projection)
        XCTAssertNil(pause?.payload["fallbackPlanCode"])
        let fallback = L09DirectorMap.command(.pauseStation(nodeID: 703, reason: "排队过长", fallbackPlan: true), projection: projection)
        XCTAssertEqual(fallback?.payload["fallbackPlanCode"]?.text, "INDOOR")
        XCTAssertEqual(fallback?.payload["fallbackPlanVersion"]?.integer, 2)
        XCTAssertEqual(fallback.map(projection.allows), true)
    }

    func testNoReadIsSentWhenTheGateRefusesTheClubView() async {
        let script = Script()
        let (_, model) = live(script)
        let closed = L09DirectorLive(director: { _ in model }, signedIn: { true }, admitted: [], readsClubView: false)
        let state = await closed.l09Director(activityID: 41)
        XCTAssertEqual(state.failure, .error)
        XCTAssertEqual(script.views, 0)
        XCTAssertFalse(closed.canReadDirector)
        XCTAssertFalse(closed.l09CanRead)
    }

    func testANonAdmittedActionIsNeverSent() async {
        let script = Script()
        let session = try! PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-play-extension", token: "synthetic-token")
        let service = PlayExperienceService(configuration: try! APIConfiguration(baseURL: URL(string: "https://example.com/fixture/")!),
                                            transport: script, enabled: [.reads, .directorCommands])
        let model = PlayDirectorCoordinator(activityID: 41, service: service, currentSession: { session })
        let live = L09DirectorLive(director: { _ in model }, signedIn: { true }, admitted: [.broadcast], readsClubView: true)
        let first = await live.l09Director(activityID: 41)
        XCTAssertEqual(first.desk?.controls, [.broadcast])
        _ = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(script.commands, 0)
    }

    func testStartShowsOnlyWhenEveryStationAndTeamIsReady() throws {
        let ready = L09DirectorMap.desk(try Self.projection("READY", actions: ["START"]), admitted: Self.all, recapReady: true)
        XCTAssertEqual(ready.stage, .preparing)
        XCTAssertTrue(ready.controls.contains(.start))
        let raw = try PlayExperienceSyntheticFixtures.wire(#"{"perspective":"CLUB","activityId":41,"sessionId":501,"revision":2,"status":"READY","availableActions":["START"],"club":{"readiness":{"requiredStations":2,"readyStations":1,"teamsReady":true,"blockers":["第 2 站 礼查饭店 未准备"]},"stations":[],"teams":[]}}"#)
        let waiting = L09DirectorMap.desk(try PlayDirectorProjection(raw, activityID: 41), admitted: Self.all, recapReady: true)
        XCTAssertFalse(waiting.controls.contains(.start))
        XCTAssertEqual(waiting.blockers, ["第 2 站 礼查饭店 未准备"])
    }

    func testNotPreparedOffersPrepare() throws {
        let raw = try PlayExperienceSyntheticFixtures.wire(#"{"perspective":"CLUB","activityId":41,"sessionId":null,"revision":0,"status":"NOT_PREPARED","availableActions":["PREPARE"]}"#)
        let desk = L09DirectorMap.desk(try PlayDirectorProjection(raw, activityID: 41), admitted: Self.all, recapReady: true)
        XCTAssertEqual(desk.stage, .notStarted)
        XCTAssertEqual(desk.controls, [.prepare])
    }

    func testEndedDeskCarriesTheSafeRecapAndTheLeaderboardSwitch() throws {
        let recap = #","recap":{"schemaVersion":"GAME_RECAP_V1","generatedAt":"2026-12-23 21:10:00","exportAvailable":true,"metrics":[],"stations":[],"funnel":{"paidPlayers":24,"arrivedPlayers":18,"taskSubmitters":16,"normalCompleters":14,"fallbackCompleters":3,"finishedTeams":3},"hints":{"level1Uses":2,"level2Uses":1,"answerReveals":0},"incidents":{"merchantPauseEvents":1,"merchantFallbackCompletions":1,"playerRejectedSubmissions":1},"collaboration":{"eligibleTeams":4,"completedTeams":3,"ratePercent":75},"takeovers":{"count":0}}"#
        let desk = L09DirectorMap.desk(try Self.projection("FINISHED", actions: ["SET_LEADERBOARD_VISIBILITY"], extra: recap), admitted: Self.all, recapReady: true)
        XCTAssertEqual(desk.stage, .ended)
        XCTAssertEqual(desk.recap, L09DirRecapLive(paid: 24, arrived: 18, submitted: 16, completedTeams: 3, eligibleTeams: 4, normalCompleters: 14, fallbackCompleters: 3))
        XCTAssertEqual(desk.leaderboardVisible, false)
        XCTAssertTrue(desk.controls.contains(.leaderboard))
        XCTAssertTrue(desk.controls.contains(.recapExport))
        XCTAssertFalse(L09DirectorMap.desk(try Self.projection("FINISHED", actions: [], extra: recap), admitted: Self.all, recapReady: false)
            .controls.contains(.recapExport))
    }

    func testOnlyWhatTheConsoleCapabilitySendsHasAControl() throws {
        // The App Store build's service: `.clubDirectorConsole` only, never `.directorCommands`.
        let console = L09DirectorLive.admitted(enabled: [.reads, .clubDirectorConsole])
        XCTAssertEqual(console, PlayDirectorGate.admittedActions)
        XCTAssertTrue(L09DirectorLive.admitted(enabled: [.reads]).isEmpty)
        let projection = try Self.projection("RUNNING", actions: Self.everything)
        let desk = L09DirectorMap.desk(projection, admitted: console, recapReady: true)
        for control in [L09DirControl.finish, .unlock, .assign, .broadcast, .leaderboard, .pause, .resume, .reject] {
            XCTAssertEqual(desk.controls.contains(control), true, control.rawValue)
        }
        XCTAssertEqual(desk.controls.contains(.takeover), PlayDirectorGate.admittedActions.contains(.takeover))
        // An action the list lacks has no control.
        let withoutBroadcast = L09DirectorMap.desk(projection, admitted: console.subtracting([.broadcast]), recapReady: true)
        XCTAssertFalse(withoutBroadcast.controls.contains(.broadcast))
    }

    func testATapAfterAFailedReadReadsOnceThenSends() async {
        let script = Script()
        let (live, model) = live(script)
        script.failViews = 1
        _ = await live.l09Director(activityID: 41)
        XCTAssertNotEqual(model.phase, "ready")
        let sent = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(sent.write, .applied, "no 活动已更新 when nothing changed")
        XCTAssertEqual(script.commands, 1)
    }

    func testIntentsBecomeTheExistingCommands() throws {
        let projection = try Self.projection("RUNNING", actions: Self.everything)
        XCTAssertEqual(L09DirectorMap.command(.finish, projection: projection)?.action, .finish)
        let team = L09DirectorMap.command(.broadcast(.team(61), content: " 先去第 4 站 "), projection: projection)
        XCTAssertEqual(team?.payload["targetType"]?.text, "TEAM"); XCTAssertEqual(team?.payload["targetId"]?.integer, 61)
        XCTAssertEqual(team?.payload["content"]?.text, "先去第 4 站")
        XCTAssertNil(L09DirectorMap.command(.broadcast(.all, content: String(repeating: "长", count: 51)), projection: projection))
        let assign = L09DirectorMap.command(.assign(teamID: 61, memberID: 9102, roleCode: "GUIDE"), projection: projection)
        XCTAssertEqual(assign.map(projection.allows), true)
        let takeover = L09DirectorMap.command(.takeover(teamID: 61, sourceMemberID: 9101, targetMemberID: 9102, reason: "电量不足"), projection: projection)
        XCTAssertEqual(takeover?.action, .takeover); XCTAssertEqual(takeover.map(projection.allows), true)
        XCTAssertEqual(L09DirectorMap.command(.resumeStation(nodeID: 701), projection: projection)?.nodeID, 701)
        XCTAssertNil(L09DirectorMap.command(.resumeStation(nodeID: 702), projection: projection))
        XCTAssertEqual(L09DirectorMap.command(.reject(submissionID: 91, reason: "照片不符"), projection: projection)?.payload["submissionId"]?.integer, 91)
        XCTAssertNil(L09DirectorMap.command(.reject(submissionID: 91, reason: "x"), projection: projection))
    }

    // MARK: Writes through the coordinator

    private final class Script: HTTPTransport {
        var revision = 2
        var views = 0
        var commands = 0
        var receipts = 0
        var command: (Script, PlayWireValue) throws -> (Data, Int) = { script, body in try script.applied(body) }
        var receipt: (Script, URLRequest) throws -> (Data, Int) = { _, _ in throw URLError(.timedOut) }
        var lastRequestID: String?
        var failViews = 0
        /// A scripted view reply (the exact envelope); nil reads the projection.
        var viewReply: Data?

        func send(_ request: URLRequest) async throws -> (Data, Int) {
            let path = request.url?.path ?? ""
            if path.hasSuffix("/game/session/view") {
                views += 1
                if failViews > 0 { failViews -= 1; throw URLError(.timedOut) }
                if let viewReply { return (viewReply, 200) }
                let body = try PlayExperienceSyntheticFixtures.wire(#"{"perspective":"CLUB","activityId":41,"sessionId":501,"revision":\#(revision),"status":"RUNNING","availableActions":["FINISH","BROADCAST"],"club":{"teams":[{"teamId":61,"name":"一队 · 梧桐","memberCount":2}],"stations":[]}}"#)
                return try envelope(body)
            }
            if path.hasSuffix("/game/session/command"), let data = request.httpBody {
                commands += 1
                let body = try JSONDecoder().decode(PlayWireValue.self, from: data)
                lastRequestID = body["requestId"].text
                return try command(self, body)
            }
            if path.hasSuffix("/game/session/receipt") {
                receipts += 1
                return try receipt(self, request)
            }
            throw PlayExperienceError.unsupported
        }

        func envelope(_ raw: PlayWireValue) throws -> (Data, Int) {
            (try JSONEncoder().encode(PlayWireValue.object(["code": .int(200), "data": raw])), 200)
        }

        func applied(_ body: PlayWireValue) throws -> (Data, Int) {
            revision += 1
            return try envelope(.object(["activityId": .int(41), "requestId": body["requestId"], "action": body["action"],
                                         "outcome": .string("APPLIED"), "receiptId": .int(301), "revision": .int(revision)]))
        }
    }

    private func live(_ script: Script) -> (L09DirectorLive, PlayDirectorCoordinator) {
        let session = try! PlayExperienceSession(accountID: 9001, epoch: 1, namespace: "synthetic-play-extension", token: "synthetic-token")
        let service = PlayExperienceService(configuration: try! APIConfiguration(baseURL: URL(string: "https://example.com/fixture/")!),
                                            transport: script, enabled: [.reads, .directorCommands])
        let model = PlayDirectorCoordinator(activityID: 41, service: service, currentSession: { session })
        return (L09DirectorLive(director: { $0 == 41 ? model : nil }, signedIn: { true }), model)
    }

    func testAppliedReadsAgainBeforeTheSuccess() async {
        let script = Script()
        let (live, _) = live(script)
        let first = await live.l09Director(activityID: 41)
        XCTAssertEqual(first.desk?.controls, [.finish, .broadcast])
        let views = script.views
        let sent = await live.l09DirectorSend(activityID: 41, .broadcast(.all, content: "19:30 外白渡桥集合"))
        XCTAssertEqual(sent.write, .applied)
        XCTAssertEqual(script.views, views + 1, "the projection is read again after APPLIED")
    }

    func testALostAnswerLocksTheConsoleUntilTheReceiptSettlesIt() async {
        let script = Script()
        script.command = { _, _ in throw URLError(.networkConnectionLost) }
        let (live, model) = live(script)
        _ = await live.l09Director(activityID: 41)
        let lost = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(lost.write, .unknown(resend: false))
        XCTAssertNotNil(lost.desk)
        // Locked: a second command is not sent, a read keeps the unknown line.
        let again = await live.l09DirectorSend(activityID: 41, .broadcast(.all, content: "集合"))
        XCTAssertEqual(again.write, .unknown(resend: false))
        XCTAssertEqual(script.commands, 1)
        let polled = await live.l09Director(activityID: 41)
        XCTAssertEqual(polled.write, .unknown(resend: false))
        // 查看结果: the receipt says APPLIED, the projection is read, the console is free again.
        let requestID = script.lastRequestID
        script.receipt = { script, _ in
            script.revision += 1
            return try script.envelope(.object(["activityId": .int(41), "requestId": .string(requestID ?? ""), "action": .string("FINISH"),
                                                "outcome": .string("APPLIED"), "receiptId": .int(302), "revision": .int(script.revision)]))
        }
        let settled = await live.l09DirectorSettle(activityID: 41)
        XCTAssertEqual(settled.write, .applied)
        XCTAssertEqual(model.phase, "ready")
        XCTAssertNil(model.pending)
    }

    func testAReceiptThatCannotBeReadOffersTheExactSameRequestAgain() async {
        let script = Script()
        script.command = { _, _ in throw URLError(.networkConnectionLost) }
        let (live, _) = live(script)
        _ = await live.l09Director(activityID: 41)
        _ = await live.l09DirectorSend(activityID: 41, .finish)
        let first = script.lastRequestID
        let unread = await live.l09DirectorSettle(activityID: 41)
        XCTAssertEqual(unread.write, .unknown(resend: true))
        script.command = { script, body in try script.applied(body) }
        let resent = await live.l09DirectorSettle(activityID: 41)
        XCTAssertEqual(resent.write, .applied)
        XCTAssertEqual(script.lastRequestID, first, "the same request id goes again")
    }

    func testARevisionConflictReadsAgain() async {
        let script = Script()
        script.command = { _, _ in (L09DirectorLiveTests.stale, 200) }
        let (live, model) = live(script)
        _ = await live.l09Director(activityID: 41)
        let views = script.views
        let conflict = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(conflict.write, .conflict)
        XCTAssertEqual(script.views, views + 1, "the console reads again after the conflict")
        XCTAssertEqual(model.phase, "ready")
    }

    // MARK: The server's refusals (HTTP 200, `code` 500, `data.reasonCode`)

    // The server's replies (chengyin `GameSessionRuntimeServiceImpl` + `ApiGameSessionController.gameError`, fd13c067).
    private static let forbidden = Data(#"{"code":500,"msg":"仅该场俱乐部主理人可操作","data":{"reasonCode":"GAME_FORBIDDEN_SCOPE"}}"#.utf8)
    private static let stale = Data(#"{"code":500,"msg":"客户端版本已过期，请刷新后重试","data":{"reasonCode":"GAME_STATE_CONFLICT"}}"#.utf8)
    private static let busy = Data(#"{"code":500,"msg":"缺少实际活动","data":{"reasonCode":"GAME_BAD_REQUEST"}}"#.utf8)
    private static let notPrepared = Data(#"{"code":601,"msg":"本场游戏尚未准备","data":{"reasonCode":"GAME_SESSION_NOT_PREPARED"}}"#.utf8)

    func testANonLeadersViewIsNoPermission() async {
        let script = Script()
        script.viewReply = Self.forbidden
        let (live, _) = live(script)
        let state = await live.l09Director(activityID: 41)
        XCTAssertEqual(state.failure, .noPermission)
        XCTAssertNil(state.desk)
    }

    func testTheRightLostMidEventIsNoPermission() async {
        let script = Script()
        let (live, _) = live(script)
        let first = await live.l09Director(activityID: 41)
        XCTAssertNotNil(first.desk)
        script.viewReply = Self.forbidden
        let second = await live.l09Director(activityID: 41)
        XCTAssertEqual(second.failure, .noPermission)
        XCTAssertEqual(L09DirLivePlan.keepLastDesk(shown: first.desk, next: second).failure, .noPermission)
    }

    func testAnotherRefusedViewStaysLoadFailed() async {
        let script = Script()
        script.viewReply = Self.busy
        let (live, _) = live(script)
        let state = await live.l09Director(activityID: 41)
        XCTAssertEqual(state.failure, .error)
    }

    // The code decides, not the sentence: the same three codes with edited sentences.
    func testAnEditedSentenceWithTheForbiddenCodeIsStillNoPermission() async {
        let script = Script()
        script.viewReply = Data(#"{"code":500,"msg":"你不是这场活动的负责人","data":{"reasonCode":"GAME_FORBIDDEN_SCOPE"}}"#.utf8)
        let (live, _) = live(script)
        let state = await live.l09Director(activityID: 41)
        XCTAssertEqual(state.failure, .noPermission)
    }

    func testAnEditedSentenceWithTheStaleCodeIsStillAConflict() async {
        let script = Script()
        script.command = { _, _ in (Data(#"{"code":500,"msg":"版本不一致","data":{"reasonCode":"GAME_STATE_CONFLICT"}}"#.utf8), 200) }
        let (live, _) = live(script)
        _ = await live.l09Director(activityID: 41)
        let sent = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(sent.write, .conflict)
    }

    func testAnEditedSentenceWithTheNotPreparedCodeIsStillNotPrepared() async {
        let script = Script()
        script.viewReply = Data(#"{"code":601,"msg":"活动还没开始准备","data":{"reasonCode":"GAME_SESSION_NOT_PREPARED"}}"#.utf8)
        let (live, _) = live(script)
        let state = await live.l09Director(activityID: 41)
        XCTAssertEqual(state.failure, .notPrepared)
    }

    func testAnUnpreparedEventForSomeoneWhoMayNotPrepareIsNotALoadError() async {
        let script = Script()
        script.viewReply = Self.notPrepared
        let (live, _) = live(script)
        let state = await live.l09Director(activityID: 41)
        XCTAssertEqual(state.failure, .notPrepared, "601 has its own state, not a loading error")
        XCTAssertNil(state.desk)
    }

    func testAFailedReReadIsAFailureWithTheLastDesk() async {
        let script = Script()
        let (live, _) = live(script)
        let first = await live.l09Director(activityID: 41)
        XCTAssertNotNil(first.desk)
        script.failViews = 1
        let second = await live.l09Director(activityID: 41)
        XCTAssertEqual(second.failure, .error, "a failed pull to refresh says 加载失败")
        XCTAssertNotNil(second.desk, "the last console stays")
        // Signed out meanwhile: no console, no buttons.
        let gone = L09DirectorLive(director: { _ in nil }, signedIn: { false })
        let out = await gone.l09Director(activityID: 41)
        XCTAssertEqual(out.failure, .signedOut)
        XCTAssertNil(out.desk)
    }

    func testARefusedCommandForANonLeaderIsNoPermissionNotUpdated() async {
        let script = Script()
        script.command = { _, _ in (L09DirectorLiveTests.forbidden, 200) }
        let (live, _) = live(script)
        _ = await live.l09Director(activityID: 41)
        let sent = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(sent.failure, .noPermission)
        XCTAssertNil(sent.desk)
        XCTAssertNotEqual(sent.write, .conflict)
    }

    func testAStaleRevisionReasonIsAConflictThatReadsAgain() async {
        let script = Script()
        script.command = { _, _ in (L09DirectorLiveTests.stale, 200) }
        let (live, _) = live(script)
        _ = await live.l09Director(activityID: 41)
        let views = script.views
        let sent = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(sent.write, .conflict)
        XCTAssertEqual(script.views, views + 1)
    }

    func testAnotherRefusedCommandIsNotApplied() async {
        let script = Script()
        script.command = { _, _ in (L09DirectorLiveTests.busy, 200) }
        let (live, _) = live(script)
        _ = await live.l09Director(activityID: 41)
        let sent = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(sent.write, .rejected)
        XCTAssertNotNil(sent.desk)
    }

    func testRefusalsAreReadByTheReasonCode() {
        XCTAssertEqual(L09DirectorLive.refusal(reason: "GAME_FORBIDDEN_SCOPE"), .forbidden)
        XCTAssertEqual(L09DirectorLive.refusal(reason: "GAME_STATE_CONFLICT"), .conflict)
        XCTAssertEqual(L09DirectorLive.refusal(reason: "GAME_BAD_REQUEST"), .other)
        XCTAssertEqual(L09DirectorLive.refusal(reason: nil), .other)
    }

    func testTheCoordinatorKeepsTheReasonBesideTheUnchangedIssue() async {
        let script = Script()
        script.viewReply = Self.forbidden
        let (_, model) = live(script)
        await model.load()
        XCTAssertEqual(model.issue, .rejected(500, "仅该场俱乐部主理人可操作"))
        XCTAssertEqual(model.refusalReason, "GAME_FORBIDDEN_SCOPE")
        XCTAssertEqual(model.phase, "rejected")
        script.viewReply = nil
        await model.load()
        XCTAssertNil(model.refusalReason, "cleared at the start of every read")
    }

    func testAFailedReceiptNamingAStaleRevisionIsAConflict() async {
        let script = Script()
        script.command = { script, body in
            try script.envelope(.object(["activityId": .int(41), "requestId": body["requestId"], "action": body["action"],
                                         "outcome": .string("FAILED"), "receiptId": .int(303), "revision": .int(script.revision),
                                         "reasonCode": .string("GAME_STATE_CONFLICT"),
                                         "result": .object(["reason": .string("客户端版本已过期，请刷新后重试")])]))
        }
        let (live, _) = live(script)
        _ = await live.l09Director(activityID: 41)
        let sent = await live.l09DirectorSend(activityID: 41, .finish)
        XCTAssertEqual(sent.write, .conflict)
    }

    func testFailuresBecomeTheirStates() {
        XCTAssertEqual(L09DirectorLive.failure(.unauthorized, offline: false), .signedOut)
        XCTAssertEqual(L09DirectorLive.failure(.rejected(500, "仅该场俱乐部主理人可操作"), reason: "GAME_FORBIDDEN_SCOPE", offline: false), .noPermission)
        XCTAssertEqual(L09DirectorLive.failure(.rejected(601, "本场游戏尚未准备"), reason: "GAME_SESSION_NOT_PREPARED", offline: false), .notPrepared)
        XCTAssertEqual(L09DirectorLive.failure(.rejected(403, nil), offline: false), .noPermission)
        XCTAssertEqual(L09DirectorLive.failure(.rejected(500, "缺少实际活动"), reason: "GAME_BAD_REQUEST", offline: false), .error)
        // The sentence alone decides nothing: no reason code, an ordinary failure.
        XCTAssertEqual(L09DirectorLive.failure(.rejected(500, "仅该场俱乐部主理人可操作"), offline: false), .error)
        XCTAssertEqual(L09DirectorLive.failure(.unknownResult, offline: true), .offline)
        XCTAssertEqual(L09DirectorLive.failure(.unknownResult, offline: false), .error)
    }

    func testSignedOutAndMissingLink() async {
        let signedOut = L09DirectorLive(director: { _ in nil }, signedIn: { false })
        let out = await signedOut.l09Director(activityID: 41)
        XCTAssertEqual(out.failure, .signedOut)
        let missing = await signedOut.l09Director(activityID: 0)
        XCTAssertEqual(missing.failure, .missingParam)
    }

    // MARK: Hero days at the place (fixed zones and dates)

    private static func summary(_ extra: String) throws -> ActivitySummary {
        try JSONDecoder().decode(ActivitySummary.self, from: Data(#"{"id":41,"name":"Night walk","startDate":"2026-12-12 08:40:00","endDate":"2026-12-13 08:40:00"\#(extra)}"#.utf8))
    }

    func testHeroDaysStayTheServersWithoutAZone() throws {
        for extra in ["", #","timezone":null"#, #","timezone":"+08:00""#, #","timezone":"Mars/Base""#] {
            let hero = L09DirectorHero.hero(try Self.summary(extra))
            XCTAssertEqual(hero.dates, "12月12日 – 12月13日")
            XCTAssertEqual(hero.datesEn, "Dec 12 – Dec 13")
        }
    }

    func testHeroDaysAreThePlacesDaysInLosAngeles() throws {
        let hero = L09DirectorHero.hero(try Self.summary(#","timezone":"America/Los_Angeles","startAtUtc":"2026-12-12T00:40:00Z","endAtUtc":"2026-12-13T00:40:00Z""#))
        XCTAssertEqual(hero.dates, "12月11日 – 12月12日")
        XCTAssertEqual(hero.datesEn, "Dec 11 – Dec 12")
        // A China event read on any phone: the same days as without a zone.
        let china = L09DirectorHero.hero(try Self.summary(#","timezone":"Asia/Shanghai""#))
        XCTAssertEqual(china.dates, "12月12日 – 12月13日")
    }
}
