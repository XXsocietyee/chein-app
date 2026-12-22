import XCTest
@testable import QuestifyCore

/// r17 L15 team social layer: routes, state decisions (same as the mini-program socialView), team progress, meeting point and
/// complementary clue pieces. One stub reply per route; method, path and body match the mini-program call.
@MainActor final class TeamSocialTests: XCTestCase {
    private final class Stub: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [String: (String, Int)] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let path = request.url!.path
            guard let reply = replies.first(where: { path.hasSuffix($0.key) })?.value else { throw URLError(.notConnectedToInternet) }
            return (Data(reply.0.utf8), reply.1)
        }
        var last: URLRequest { requests.last! }
        var lastJSON: [String: Any] { (try? JSONSerialization.jsonObject(with: last.httpBody ?? Data())) as? [String: Any] ?? [:] }
        var lastQuery: [String: String] {
            Dictionary(uniqueKeysWithValues: (URLComponents(url: last.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        }
    }
    private let base = URL(string: "https://example.test/native")!
    private func make(_ stub: Stub) -> PlayerGapService {
        PlayerGapService(baseURL: base, accountID: 7, token: { "synthetic-token" }, transport: stub)
    }
    private func wire(_ json: String) throws -> PlayWireValue { try JSONDecoder().decode(PlayWireValue.self, from: Data(json.utf8)) }

    func testEveryTeamSocialPathIsGrantedInChinaGate() {
        XCTAssertEqual(PlayerGapService.teamSocialPaths.count, 5)
        XCTAssertFalse(PlayerGapService.teamSocialPaths.contains("api/team/social/sync"))
        XCTAssertFalse(PlayerGapService.teamSocialPaths.contains("api/team/social/imposter"))
        for gone in ["/api/team/social/sync", "/api/team/social/imposter"] {
            XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall(gone), gone)
        }
        for path in PlayerGapService.teamSocialPaths {
            XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/" + path), path)
        }
    }

    func testRequestsMatchMiniProgramShapes() async throws {
        let stub = Stub(); stub.replies = ["/state": (#"{"code":200,"data":{"available":false}}"#, 200),
                                           "/vote/open": (#"{"code":200,"data":{"available":false}}"#, 200),
                                           "/vote/cast": (#"{"code":200,"data":{"available":false}}"#, 200),
                                           "/director": (#"{"code":200,"data":{"teams":[]}}"#, 200)]
        let service = make(stub)
        _ = await service.teamSocialState(activityID: 9)
        XCTAssertEqual(stub.last.httpMethod, "GET"); XCTAssertEqual(stub.last.url?.path, "/native/api/team/social/state")
        XCTAssertEqual(stub.lastQuery, ["activityId": "9"], "the 6 s poll never asks for progress")
        _ = await service.teamSocialState(activityID: 9, progress: true)
        XCTAssertEqual(stub.lastQuery, ["activityId": "9", "progress": "1"])
        _ = await service.teamSocialOpenVote(activityID: 9, kind: .accuse, nodeID: 102,
                                             options: [.init(id: "s1", label: "管家"), .init(id: "s2", label: "厨师")])
        XCTAssertEqual(stub.last.httpMethod, "POST"); XCTAssertEqual(stub.lastJSON["kind"] as? String, "ACCUSE")
        XCTAssertEqual((stub.lastJSON["options"] as? [[String: Any]])?.compactMap { $0["id"] as? String }, ["s1", "s2"])
        _ = await service.teamSocialCast(activityID: 9, voteID: "v1", choice: "s2")
        XCTAssertEqual(stub.lastJSON["voteId"] as? String, "v1"); XCTAssertEqual(stub.lastJSON["choice"] as? String, "s2")
        _ = await service.teamSocialDirectorAct(clubID: 5, activityID: 9, teamID: 660, action: .assign, memberID: 73)
        XCTAssertEqual(stub.lastJSON["action"] as? String, "ASSIGN"); XCTAssertEqual(stub.lastJSON["memberId"] as? Int, 73)
        // Locally invalid calls never reach the network.
        let count = stub.requests.count
        _ = await service.teamSocialOpenVote(activityID: 9, kind: .accuse, options: [.init(id: "s1", label: "管家")])
        XCTAssertEqual(stub.requests.count, count)
    }

    func testSecretsAndLeaderRules() throws {
        XCTAssertFalse(try XCTUnwrap(TeamSocialState(try wire(#"{"available":false}"#))).available)
        let imposter = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":false,"memberCount":3,"imposter":{"on":true,"managed":false,"role":"IMPOSTER","goal":"坚持到终点都不被指认","revealed":false},"recap":[]}"#)))
        XCTAssertEqual(imposter.imposterRole, .imposter); XCTAssertEqual(imposter.imposterGoal, "坚持到终点都不被指认")
        XCTAssertFalse(imposter.canOpenImposterVote, "only the leader holds the meeting")
        let leader = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":true,"memberCount":3,"imposter":{"on":true,"managed":false,"role":"CREW","revealed":false}}"#)))
        XCTAssertNil(leader.imposterGoal, "crew never receives the goal")
        XCTAssertTrue(leader.canOpenImposterVote)
        let off = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":true,"imposter":{"on":false,"role":"CREW","goal":"leak"}}"#)))
        XCTAssertFalse(off.imposterOn); XCTAssertNil(off.imposterRole); XCTAssertNil(off.imposterGoal); XCTAssertFalse(off.canOpenImposterVote)
        let managed = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":true,"imposter":{"on":true,"managed":true},"vote":{"id":"v1","kind":"IMPOSTER","closed":false,"options":[{"id":"s0","label":"甲"}],"voted":1,"total":3}}"#)))
        XCTAssertFalse(managed.canOpenImposterVote); XCTAssertFalse(managed.canCloseVote)
    }

    func testTeamVoteNeedsTheStationSettingAndTheLeader() throws {
        let leader = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":true,"imposter":{}}"#)))
        let member = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":false,"imposter":{}}"#)))
        XCTAssertTrue(leader.offersTeamVote(configured: true)); XCTAssertFalse(leader.offersTeamVote(configured: false))
        XCTAssertFalse(member.offersTeamVote(configured: true)); XCTAssertFalse(TeamSocialState.unavailable.offersTeamVote(configured: true))
        let qa = try wire(#"{"mode":"PICK","options":[{"id":"s1","label":"管家"},{"id":"s2","label":"厨师"}]}"#)
        XCTAssertTrue(PlayKitAccusationProjection(accusation: try wire(#"{"enabled":true,"teamVote":true,"suspects":[{"id":"s1"},{"id":"s2"}]}"#), qa: qa, clues: []).teamVote)
        XCTAssertFalse(PlayKitAccusationProjection(accusation: try wire(#"{"enabled":true,"suspects":[{"id":"s1"},{"id":"s2"}]}"#), qa: qa, clues: []).teamVote, "off unless the author turns it on")
    }

    func testVoteRevealAndTeamPick() throws {
        let open = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"isLeader":true,"sync":{},"imposter":{},"vote":{"id":"v1","kind":"ACCUSE","closed":false,"options":[{"id":"s1","label":"管家"},{"id":"s2","label":"厨师"}],"voted":2,"total":3,"myChoice":"s2"}}"#)))
        XCTAssertEqual(open.vote?.myChoice, "s2"); XCTAssertNil(open.vote?.result); XCTAssertTrue(open.canCloseVote)
        XCTAssertNil(open.teamAccusationPick)
        let closed = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"sync":{},"imposter":{},"vote":{"id":"v1","kind":"ACCUSE","closed":true,"voted":3,"total":3,"result":{"choice":"s1","label":"管家","tie":false,"tally":[{"id":"s1","label":"管家","count":2}],"ballots":[{"name":"乙","label":"管家"}]}}}"#)))
        XCTAssertEqual(closed.teamAccusationPick, "s1"); XCTAssertEqual(closed.vote?.result?.ballots.first?.name, "乙")
        let tie = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"sync":{},"imposter":{},"vote":{"id":"v2","kind":"ACCUSE","closed":true,"result":{"tie":true,"tally":[],"ballots":[]}}}"#)))
        XCTAssertNil(tie.teamAccusationPick)
        let reveal = try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"sync":{},"imposter":{"on":true,"role":"CREW","revealed":true},"vote":{"id":"v3","kind":"IMPOSTER","closed":true,"result":{"choice":"s0","label":"甲","tie":false,"tally":[],"ballots":[],"imposter":{"name":"甲","goal":"坚持到终点都不被指认","caught":true}}}}"#)))
        XCTAssertEqual(reveal.vote?.result?.imposter, .init(name: "甲", goal: "坚持到终点都不被指认", caught: true))
        XCTAssertNil(TeamSocialState(try wire(#"{"available":true,"vote":{"kind":"ACCUSE"}}"#)), "a vote without id is malformed")
    }

    func testRendezvousGatheringAndOpen() throws {
        let wait = try XCTUnwrap(JourneyRendezvous(encounter: try wire(#"{"nodeId":34,"rendezvous":{"open":false,"total":3,"arrived":2,"waiting":["丙"],"waitSeconds":301,"title":"leak"}}"#)))
        XCTAssertFalse(wait.open); XCTAssertEqual(wait.waiting, ["丙"]); XCTAssertEqual(wait.waitMinutes, 6)
        XCTAssertNil(wait.title, "text only after the meeting point opens"); XCTAssertTrue(wait.showsCard)
        let open = try XCTUnwrap(JourneyRendezvous(encounter: try wire(#"{"nodeId":34,"rendezvous":{"open":true,"timedOut":true,"total":3,"arrived":2,"title":"钟楼下","body":"全员到齐"}}"#)))
        XCTAssertEqual(open.body, "全员到齐"); XCTAssertTrue(open.timedOut)
        XCTAssertFalse(try XCTUnwrap(JourneyRendezvous(encounter: try wire(#"{"rendezvous":{"open":true}}"#))).showsCard)
        XCTAssertNil(JourneyRendezvous(encounter: try wire(#"{"nodeId":34}"#)))
    }

    func testComplementaryCluePiecesInOneHand() throws {
        let raw = try wire(#"{"nodeId":34,"runId":100,"stateVersion":1,"roleView":{"role":"A","roleLabel":"门牌前半","views":[{"roleId":"A","body":"甲"},{"roleId":"C","body":"丙"}],"otherRoleLabels":["门牌后半","楼层"],"requiredFragments":{"total":4,"held":2}}}"#)
        let projection = try XCTUnwrap(try JourneyRoleProjection(encounter: raw, expectedNodeID: 34))
        XCTAssertEqual(projection.views.map(\.roleID), ["A", "C"]); XCTAssertEqual(projection.fragments, .init(total: 4, held: 2))
        // Several views without requiredFragments, or own role not first, stay malformed.
        XCTAssertThrowsError(try JourneyRoleProjection(encounter: try wire(#"{"nodeId":34,"runId":100,"stateVersion":1,"roleView":{"role":"A","views":[{"roleId":"A","body":"甲"},{"roleId":"C","body":"丙"}]}}"#), expectedNodeID: 34))
        XCTAssertThrowsError(try JourneyRoleProjection(encounter: try wire(#"{"nodeId":34,"runId":100,"stateVersion":1,"roleView":{"role":"A","views":[{"roleId":"C","body":"丙"},{"roleId":"A","body":"甲"}],"requiredFragments":{"total":4,"held":2}}}"#), expectedNodeID: 34))
        XCTAssertThrowsError(try JourneyRoleProjection(encounter: try wire(#"{"nodeId":34,"runId":100,"stateVersion":1,"roleView":{"role":"A","views":[{"roleId":"A","body":"甲"}],"requiredFragments":{"total":9,"held":1}}}"#), expectedNodeID: 34))
    }

    func testEncounterDeclaresSocialAndCarriesRendezvous() async throws {
        let stub = Stub(); stub.replies = ["/api/play/encounter": (#"{"code":200,"data":{"nodeId":34,"runId":100,"stateVersion":1,"rendezvous":{"open":false,"total":2,"arrived":1,"waiting":["乙"],"waitSeconds":60}}}"#, 200)]
        let service = JourneyContentService(configuration: try APIConfiguration(baseURL: URL(string: "https://fixture.example")!), transport: stub, readsEnabled: true)
        let beat = try await service.teamBeat(scope: .activity(5), topicID: 12, nodeID: 34, token: "fixture-token")
        XCTAssertNil(beat.role); XCTAssertEqual(beat.rendezvous?.arrived, 1)
        XCTAssertEqual(stub.lastQuery, ["activityId": "5", "topicId": "12", "nodeId": "34", "social": "1"])
    }

    // MARK: owner 12-22 team progress (read-only)

    private static let progress = #"{"available":true,"isLeader":false,"memberCount":3,"imposter":{},"members":[{"me":false,"leader":true,"name":"甲","avatar":"https://cdn.example/a.png","status":"ARRIVED","chapter":"第二章","station":"钟楼","done":3},{"me":true,"leader":false,"name":"乙","avatar":"http://cdn.example/b.png","status":"MOVING","station":"鼓楼","done":2},{"me":false,"leader":false,"name":"","status":"SLEEPING","done":0}]}"#

    func testProgressRowsDecodeWithOptionalFields() throws {
        let state = try XCTUnwrap(TeamSocialState(try wire(Self.progress)))
        let rows = try XCTUnwrap(state.members)
        XCTAssertEqual(rows.map(\.status), [.arrived, .moving, .notStarted], "an unknown status reads as not started")
        XCTAssertEqual(rows[0].name, "甲"); XCTAssertTrue(rows[0].leader); XCTAssertEqual(rows[0].chapter, "第二章"); XCTAssertEqual(rows[0].done, 3)
        XCTAssertEqual(rows[0].avatar?.absoluteString, "https://cdn.example/a.png"); XCTAssertNil(rows[1].avatar, "https only")
        XCTAssertTrue(rows[1].me); XCTAssertNil(rows[1].chapter); XCTAssertEqual(rows[1].station, "鼓楼")
        XCTAssertNil(rows[2].name); XCTAssertNil(rows[2].station)
        XCTAssertNil(try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"imposter":{}}"#))).members, "no members without progress=1")
        XCTAssertEqual(try XCTUnwrap(TeamSocialState(try wire(#"{"available":true,"members":[{"status":"DONE"}]}"#))).members?.first?.done, 0)
    }

    func testProgressIsAskedOnlyWithTheSheetOpenAndKeptAcrossPolls() async throws {
        let stub = Stub(); stub.replies = ["/state": (#"{"code":200,"data":\#(Self.progress)}"#, 200)]
        let model = TeamSocialCoordinator(service: make(stub), activityID: 9)
        await model.refresh(progress: true)
        XCTAssertEqual(stub.lastQuery["progress"], "1"); XCTAssertEqual(model.state.members?.count, 3)
        stub.replies["/state"] = (#"{"code":200,"data":{"available":true,"isLeader":false,"memberCount":3,"imposter":{}}}"#, 200)
        await model.refresh()
        XCTAssertNil(stub.lastQuery["progress"]); XCTAssertEqual(model.state.members?.count, 3, "a poll without members keeps the last rows")
        XCTAssertTrue(stub.requests.allSatisfy { $0.httpMethod == "GET" }, "nothing is written")
    }

    func testLonePlayerStopsPollingButAFailedReadDoesNot() async throws {
        let stub = Stub()
        let model = TeamSocialCoordinator(service: make(stub), activityID: 9)
        await model.refresh(); XCTAssertFalse(model.alone, "offline is not alone")
        stub.replies["/state"] = (#"{"code":200,"data":{"available":false}}"#, 200)
        await model.refresh(); XCTAssertTrue(model.alone)
        stub.replies["/state"] = (#"{"code":200,"data":\#(Self.progress)}"#, 200)
        await model.refresh(); XCTAssertFalse(model.alone)
    }
}
