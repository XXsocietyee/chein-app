#if DEBUG
import XCTest
@testable import Questify

final class StudioCrewTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let code = "X29B7QMTK4"

    private func state(team: Int = 52, conversation: Int = 91, leader: Bool = false, count: Int = 2,
                       code: String? = nil, seconds: Int64 = 3600) -> StudioCrewState {
        .init(teamId: team, conversationId: conversation, leader: leader, count: count, code: code,
              expiresAt: 1_800_000_000_000 + seconds * 1000)
    }

    func testOnlyCanonicalSignedInTestRoutesAndNoCodeInURL() throws {
        let id = UUID()
        let cases: [(StudioCrewRoute, String, Set<String>)] = [
            (.create(id), "create", ["requestId"]), (.join(code), "join", ["code"]),
            (.status(0), "status", []), (.status(52), "status", []), (.leave(52), "leave", ["teamId"])
        ]
        for (route, path, keys) in cases {
            var request = try route.request(baseURL: base, token: "unit")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            XCTAssertEqual(request.url?.lastPathComponent, path)
            XCTAssertFalse(try XCTUnwrap(request.url).absoluteString.contains(code))
            XCTAssertFalse(request.httpShouldHandleCookies)
            XCTAssertEqual(request.httpMethod, path == "status" ? "GET" : "POST")
            if let body = request.httpBody {
                let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(Set(json.keys), keys)
                request.httpBody = Data(body.dropLast()) + Data(#","memberId":52}"#.utf8)
            } else {
                request.url = URL(string: try XCTUnwrap(request.url).absoluteString + "&teamId=53")
            }
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        let first = try StudioCrewRoute.create(id).request(baseURL: base, token: "unit")
        XCTAssertEqual(first.httpBody, try StudioCrewRoute.create(id).request(baseURL: base, token: "unit").httpBody)
        XCTAssertThrowsError(try StudioCrewRoute.status(-1).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioCrewRoute.leave(0).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioCrewRoute.create(id).request(baseURL: base, token: ""))
    }

    func testInvitationIsAsciiAndCannotBeConfusedWithAReleaseOrPaidTeamCode() throws {
        XCTAssertEqual(StudioCrewRoute.normalized("  x29b7qmtk4 "), code)
        for invalid in ["", "234", "X29B7QMTK4A", "X29B7QMTK0", "X29B7QMTK1",
                        "X29B7QMTKI", "X29B7QMTKO", "X29B7QMTK4", "X29B7QMT\n4", UUID().uuidString] {
            XCTAssertNil(StudioCrewRoute.normalized(invalid))
            XCTAssertThrowsError(try StudioCrewRoute.join(invalid).request(baseURL: base, token: "unit"))
        }
        var request = try StudioCrewRoute.join(code).request(baseURL: base, token: "unit")
        request.httpBody = Data(#"{"code":"x29b7qmtk4"}"#.utf8)
        XCTAssertFalse(StudioCrewRoute.accepts(request, baseURL: base))
    }

    func testLeaderOnlyShortCodeExpiryAndSeatLimits() {
        XCTAssertTrue(state().valid(for: 0, now: now))
        XCTAssertTrue(state(leader: true, count: 4, code: code, seconds: 7200).valid(for: 52, now: now))
        XCTAssertFalse(state().valid(for: 53, now: now))
        for wrong in [state(team: 0), state(conversation: 0), state(leader: true), state(code: code),
                      state(leader: true, code: "bad"), state(count: 0), state(count: 5),
                      state(seconds: 0), state(seconds: 99_999)] {
            XCTAssertFalse(wrong.valid(for: 0, now: now))
        }
    }

    func testOnlyTheIndependentlyReadMatchingIMGroupCanOpenTheChannel() throws {
        func row(_ key: String, team: Int = 52, type: Int = 4) throws -> MessagingConversation {
            try JSONDecoder().decode(MessagingConversation.self, from: Data(
                #"{"conversationId":91,"type":\#(type),"counterparty":{"teamId":\#(team),"bizKey":"\#(key)"}}"#.utf8))
        }
        let initial = state(), exact = try row("team_52")
        XCTAssertEqual(state(count: 4).confirmed(in: [exact], expected: initial.binding, now: now)?.teamID, 52)
        XCTAssertNil(initial.confirmed(in: [], now: now))
        XCTAssertNil(initial.confirmed(in: [exact, exact], now: now))
        for invalid in try [row("team_52", team: 9), row("team_052"), row("club_52"), row("team_52", type: 1)] {
            XCTAssertNil(initial.confirmed(in: [invalid], now: now))
        }
        for mismatch in [state(team: 7), state(conversation: 83), state(leader: true, code: code), state(seconds: 15)] {
            XCTAssertNil(initial.confirmed(in: [exact], expected: mismatch.binding, now: now))
        }
    }

    func testPublicLaunchReadbackRequiresSameTeamRoomReleaseAndPublication() {
        let work = UUID(), room = UUID(), release = UUID()
        let launch = StudioDirectoryRoute.Launch(workId: work, revision: 3, teamId: 52, requestId: UUID(),
                                                 capabilities: StudioDirectoryRoute.supported)
        // This exercises identity matching only. Signature verification stays at the live transport.
        func state(_ id: UUID, revision: Int = 1, version: Int = 3) -> StudioChannelState {
            var view = StudioChannelState(roomId: id, revision: revision, scene: 1, game: "shake", prompt: "敲门",
                                          options: nil, clue: nil, waiting: false, finished: false, feedback: nil, field: nil)
            view.style = .paper
            view.releaseId = release
            view.stationPack = .init(envelope: Data(), theme: Data())
            view.publication = .init(workId: work, revision: version, topicId: 12, activityId: 9, nodeId: 22)
            return view
        }
        let receipt = state(room)
        XCTAssertTrue(state(room, revision: 2).confirmsPublicLaunch(launch, team: 52, receipt: receipt))
        XCTAssertFalse(state(room).confirmsPublicLaunch(launch, team: 53, receipt: receipt))
        XCTAssertFalse(state(UUID()).confirmsPublicLaunch(launch, team: 52, receipt: receipt))
        XCTAssertFalse(state(room, revision: 0).confirmsPublicLaunch(launch, team: 52, receipt: receipt))
        XCTAssertFalse(state(room, version: 4).confirmsPublicLaunch(launch, team: 52, receipt: receipt))
        var changed = state(room)
        changed.releaseId = UUID()
        XCTAssertFalse(changed.confirmsPublicLaunch(launch, team: 52, receipt: receipt))
    }
}
#endif
