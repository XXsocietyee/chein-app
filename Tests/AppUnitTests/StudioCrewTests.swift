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

    func testHiddenCrewAllowsOnlyExitAfterTwoMatchingStatusesAndAnAbsentIMRow() throws {
        let player = state(), captain = state(leader: true, code: code)
        for initial in [player, captain] {
            XCTAssertTrue(initial.permitsExitOnly(after: initial, in: [], now: now))
            XCTAssertNil(initial.confirmed(in: [], expected: initial.binding, now: now))
            XCTAssertFalse(initial.permitsExitOnly(after: initial, in: [], now: initial.binding.expiry))
        }
        for changed in [state(team: 53), state(conversation: 92), state(count: 3), captain,
                        state(seconds: 14), state(code: code)] {
            XCTAssertFalse(changed.permitsExitOnly(after: player, in: [], now: now))
        }
        XCTAssertFalse(state(leader: true, code: "Y29B7QMTK4").permitsExitOnly(after: captain, in: [], now: now))
        func row(_ id: Int, _ team: Int, _ key: String) throws -> MessagingConversation {
            try JSONDecoder().decode(MessagingConversation.self, from: Data(
                #"{"conversationId":\#(id),"type":4,"counterparty":{"teamId":\#(team),"bizKey":"\#(key)"}}"#.utf8))
        }
        let unrelated = try row(99, 53, "team_53")
        XCTAssertTrue(player.permitsExitOnly(after: player, in: [unrelated], now: now))
        for conflict in try [row(91, 52, "team_52"), row(91, 53, "team_53"),
                             row(92, 52, "team_53"), row(92, 53, "team_52")] {
            XCTAssertFalse(player.permitsExitOnly(after: player, in: [unrelated, conflict], now: now))
            XCTAssertFalse(player.binding.absent(from: [conflict]))
        }
    }

    @MainActor
    func testChannelEntryRequiresStatusThenMatchingIMAndOnlyStatus404FallsBack() async throws {
        let exact = try JSONDecoder().decode(MessagingConversation.self, from: Data(
            #"{"conversationId":91,"type":4,"counterparty":{"teamId":52,"bizKey":"team_52"}}"#.utf8))
        let source = try XCTUnwrap(TeamChannelReference.lookup(91, in: [exact]))
        let leader = state(leader: true, code: code)
        let start = now
        var calls: [String] = []
        enum Read { case exact, duplicate, missing, expired, switched }

        @MainActor func resolve(_ response: Result<StudioCrewState, APIError>,
                                _ read: Read = .exact) async throws -> StudioCrewState.Binding? {
            calls.removeAll()
            return try await StudioCrewState.channelBinding(
                for: source,
                status: { team in
                    calls.append("status:\(team)")
                    return try response.get()
                },
                conversations: {
                    calls.append("im")
                    if read == .missing { throw APIError.businessCode(404) }
                    return read == .duplicate ? [exact, exact] : [exact]
                },
                isCurrent: { read != .switched || calls.last != "im" },
                now: { read == .expired && calls.last == "im" ? leader.binding.expiry : start }
            )
        }

        let recovered = try await resolve(.success(leader))
        XCTAssertEqual(recovered, leader.binding)
        XCTAssertEqual(calls, ["status:52", "im"])

        let ordinary = try await resolve(.failure(.businessCode(404)))
        XCTAssertNil(ordinary)
        XCTAssertEqual(calls, ["status:52"])

        let invalid: [Result<StudioCrewState, APIError>] = [
            .failure(.businessCode(500)), .success(state(team: 53)),
            .success(state(conversation: 92)), .success(state(seconds: 0))
        ]
        for response in invalid {
            do {
                _ = try await resolve(response)
                XCTFail("状态异常或队伍不匹配时不得进入频道")
            } catch {}
            XCTAssertEqual(calls, ["status:52"])
        }

        for read in [Read.duplicate, .missing, .expired, .switched] {
            do {
                _ = try await resolve(.success(leader), read)
                XCTFail("IM 核验失败、过期或切号时不得进入频道")
            } catch is CancellationError {
                XCTAssertEqual(read, .switched)
            } catch APIError.businessCode(404) {
                XCTAssertEqual(read, .missing)
            } catch APIError.malformedResponse {
                XCTAssertTrue(read == .duplicate || read == .expired)
            }
            XCTAssertEqual(calls, ["status:52", "im"])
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
