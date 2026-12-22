import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/team/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 9).
/// MP sources: `pages/team/detail`, `pages/team/join`, `subpackageRoam/my-teams`, `subpackageRoam/nearby`.
@MainActor final class K60TeamContractTests: XCTestCase {
    private final class TeamWire: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        var fallback = #"{"code":200,"msg":"ok"}"#
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let text = replies.isEmpty ? fallback : replies.removeFirst()
            return (Data(text.utf8), 200)
        }
    }

    @MainActor private final class TeamDispatchJournal: NearbyTeamDispatchJournal {
        var records: [String: NearbyTeamDispatchRecord] = [:]
        func read(owner: String, target: String) throws -> NearbyTeamDispatchRecord? { records[owner + "|" + target] }
        func write(_ record: NearbyTeamDispatchRecord) throws { records[record.ownerKey + "|" + record.targetKey] = record }
        func remove(_ record: NearbyTeamDispatchRecord) throws { records.removeValue(forKey: record.ownerKey + "|" + record.targetKey) }
    }

    private let teamBase = URL(string: "https://team.test")!
    private let teamToken = "synthetic-team-token"

    private func bodyText(_ request: URLRequest?) -> String {
        String(data: request?.httpBody ?? Data(), encoding: .utf8) ?? ""
    }

    private func bodyObject(_ request: URLRequest?) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: request?.httpBody ?? Data())) as? [String: Any] ?? [:]
    }

    private func queryMap(_ request: URLRequest?) -> [String: String] {
        guard let url = request?.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [:] }
        var values: [String: String] = [:]
        for item in parts.queryItems ?? [] { values[item.name] = item.value ?? "" }
        return values
    }

    private func reader(_ wire: TeamWire, session: TeamSession) throws -> TeamReadOnlyService {
        let configuration = try APIConfiguration(baseURL: teamBase)
        let read = try OperationEndpointApproval(baseURL: teamBase, namespace: session.storageNamespace, accountID: session.accountID,
                                                 paths: ["api/team/my", "api/team/info"])
        return TeamReadOnlyService(configuration: configuration, transport: wire, readApproval: read, currentSession: { session })
    }

    private func membershipCoordinator(_ wire: TeamWire, writes: Set<String>, session: TeamSession) throws -> TeamCoordinator {
        let configuration = try APIConfiguration(baseURL: teamBase)
        let read = try OperationEndpointApproval(baseURL: teamBase, namespace: session.storageNamespace, accountID: session.accountID,
                                                 paths: ["api/team/my", "api/team/info"])
        let write = try OperationEndpointApproval(baseURL: teamBase, namespace: session.storageNamespace, accountID: session.accountID,
                                                  paths: writes)
        let journal = TeamMemoryJournal()
        let service = TeamHTTPService(configuration: configuration, transport: wire, approval: write, journal: journal,
                                      currentSession: { session }, readApproval: read, requiresIDMembership: true)
        return TeamCoordinator(service: service, journal: journal, currentSession: { session })
    }

    private func infoReply(_ json: String = TeamSyntheticFixtures.detailJSON) -> String {
        "{\"code\":200,\"data\":" + json + "}"
    }

    private func gapService(_ wire: TeamWire) -> PlayerGapService {
        let token = teamToken
        return PlayerGapService(baseURL: teamBase, accountID: 901, token: { token }, transport: wire)
    }

    private func nearbyService(_ wire: TeamWire, paths: Set<String>) throws -> NearbyTeamService {
        let session = NearbyTeamSyntheticFixtures.session
        let configuration = try APIConfiguration(baseURL: teamBase)
        let approval = try OperationEndpointApproval(baseURL: teamBase, namespace: session.namespace, accountID: session.accountID, paths: paths)
        let token = teamToken
        let read = NearbyTeamHTTPReadTransport(configuration: configuration, transport: wire, approval: approval,
                                               currentSession: { session }, token: { _ in token })
        return NearbyTeamService(readTransport: read, liveReadGrant: true)
    }

    // MARK: TeamReadOnlyService (api/team/my, api/team/info)

    func testMyTeamsIsJSONPostWithEmptyObjectAndDecodesOwnedRows() async throws {
        let session = try TeamSyntheticFixtures.session()
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"msg":"ok","data":[{"id":4101,"title":"西湖夜跑小队","status":0,"joinedCount":2,"maxMembers":4,"ownerType":2,"ownerId":5101,"expireTime":"2026-11-30 21:00:00","joinMode":2,"inviteCode":" K7M2QP ","leaderMemberId":901},{"teamId":"4102","title":"Old street walkers","status":"1","joinedCount":4,"maxMembers":4,"ownerType":2,"ownerId":5102,"joinMode":1,"leaderMemberId":0}]}"#]
        let rows = try await reader(wire, session: session).myTeams(session: session)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/my")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), teamToken)
        XCTAssertEqual(bodyText(request), "{}")
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, 4101)
        XCTAssertEqual(rows[0].title, "西湖夜跑小队")
        XCTAssertEqual(rows[0].status, .recruiting)
        XCTAssertEqual(rows[0].joinedCount, 2)
        XCTAssertEqual(rows[0].maxMembers, 4)
        XCTAssertEqual(rows[0].ownerKey, TeamOwnerKey(type: 2, id: 5101))
        XCTAssertEqual(rows[0].expireTime, "2026-11-30 21:00:00")
        XCTAssertEqual(rows[0].joinMode, .publicApplication)
        XCTAssertEqual(rows[0].inviteCode, "K7M2QP")
        XCTAssertEqual(rows[0].leaderMemberID, 901)
        XCTAssertEqual(rows[1].id, 4102)
        XCTAssertEqual(rows[1].status, .full)
        XCTAssertEqual(rows[1].joinMode, .invitation)
        XCTAssertNil(rows[1].expireTime)
        XCTAssertNil(rows[1].leaderMemberID)
    }

    func testInfoIsJSONPostWithTeamIDOnlyAndDecodesTeamMembersAndViewerFacts() async throws {
        let session = try TeamSyntheticFixtures.session()
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":{"team":{"id":4101,"title":"西湖夜跑小队","status":0,"joinedCount":2,"maxMembers":4,"ownerType":2,"ownerId":5101,"expireTime":"2026-11-30 21:00:00","joinMode":2,"inviteCode":"K7M2QP"},"joined":true,"leader":false,"members":[{"memberId":901,"memberName":"阿青","role":1,"avatar":"https://cdn.team.test/a/901.png"},{"memberId":902,"memberName":"River Walker","role":0}]}}"#]
        let detail = try await reader(wire, session: session).detail(.id(4101), session: session)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/info")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(bodyText(request), #"{"teamId":4101}"#)
        XCTAssertEqual(detail.team.id, 4101)
        XCTAssertEqual(detail.team.title, "西湖夜跑小队")
        XCTAssertEqual(detail.team.inviteCode, "K7M2QP")
        XCTAssertEqual(detail.joined, true)
        XCTAssertEqual(detail.leader, false)
        XCTAssertEqual(detail.members.map(\.id), [901, 902])
        XCTAssertEqual(detail.members[0].name, "阿青")
        XCTAssertTrue(detail.members[0].isCaptain)
        XCTAssertEqual(detail.members[0].memberAvatar, "https://cdn.team.test/a/901.png")
        XCTAssertNil(detail.members[1].memberAvatar)
        XCTAssertFalse(detail.members[1].isCaptain)
    }

    func testInfoByInviteCodeSendsTrimmedCodeOnly() async throws {
        let session = try TeamSyntheticFixtures.session()
        let wire = TeamWire()
        let preview = TeamSyntheticFixtures.detailJSON.replacingOccurrences(of: "\"joined\":true,\"leader\":true", with: "\"joined\":false,\"leader\":false")
        wire.replies = [infoReply(preview)]
        let detail = try await reader(wire, session: session).detail(.invitation(" SYNTHETIC-TEAM "), session: session)
        XCTAssertEqual(wire.requests.first?.url?.path, "/api/team/info")
        XCTAssertEqual(bodyText(wire.requests.first), #"{"inviteCode":"SYNTHETIC-TEAM"}"#)
        XCTAssertEqual(detail.joined, false)
        XCTAssertEqual(detail.team.id, 4101)
    }

    // MARK: TeamHTTPService membership writes (lease path, read-back first)

    func testKickIsJSONPostWithMemberAndTeamID() async throws {
        let session = try TeamSyntheticFixtures.session()
        let wire = TeamWire()
        wire.replies = [infoReply(), infoReply(), infoReply(), #"{"code":200,"msg":"成员已移出"}"#]
        let c = try membershipCoordinator(wire, writes: ["api/team/kick"], session: session)
        await c.loadDetail(.id(4101))
        c.prepare(.remove(teamID: 4101, memberID: 902))
        await c.confirm(try XCTUnwrap(c.review))
        let kick = try XCTUnwrap(wire.requests.first { $0.url?.path == "/api/team/kick" })
        XCTAssertEqual(kick.httpMethod, "POST")
        XCTAssertEqual(kick.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(bodyText(kick), #"{"memberId":902,"teamId":4101}"#)
        XCTAssertEqual(c.messageKey, "team.done.remove")
    }

    func testQuitIsJSONPostWithTeamIDOnly() async throws {
        let session = try TeamSyntheticFixtures.session()
        let member = TeamSyntheticFixtures.detailJSON.replacingOccurrences(of: "\"leader\":true", with: "\"leader\":false")
        let wire = TeamWire()
        wire.replies = [infoReply(member), infoReply(member), infoReply(member), #"{"code":200,"msg":"已退出队伍"}"#]
        let c = try membershipCoordinator(wire, writes: ["api/team/quit"], session: session)
        await c.loadDetail(.id(4101))
        c.prepare(.leave(teamID: 4101))
        await c.confirm(try XCTUnwrap(c.review))
        let quit = try XCTUnwrap(wire.requests.first { $0.url?.path == "/api/team/quit" })
        XCTAssertEqual(quit.httpMethod, "POST")
        XCTAssertEqual(bodyText(quit), #"{"teamId":4101}"#)
        XCTAssertEqual(c.messageKey, "team.done.leave")
    }

    func testDisbandIsJSONPostWithTeamIDOnly() async throws {
        let session = try TeamSyntheticFixtures.session()
        let wire = TeamWire()
        wire.replies = [infoReply(), infoReply(), infoReply(), #"{"code":200,"msg":"队伍已解散"}"#]
        let c = try membershipCoordinator(wire, writes: ["api/team/disband"], session: session)
        await c.loadDetail(.id(4101))
        c.prepare(.disband(teamID: 4101))
        await c.confirm(try XCTUnwrap(c.review))
        let disband = try XCTUnwrap(wire.requests.first { $0.url?.path == "/api/team/disband" })
        XCTAssertEqual(disband.httpMethod, "POST")
        XCTAssertEqual(bodyText(disband), #"{"teamId":4101}"#)
        XCTAssertEqual(c.messageKey, "team.done.disband")
    }

    func testJoinIsJSONPostWithTrimmedInviteCodeOnly() async throws {
        let session = try TeamSyntheticFixtures.session()
        let preview = TeamSyntheticFixtures.detailJSON.replacingOccurrences(of: "\"joined\":true,\"leader\":true", with: "\"joined\":false,\"leader\":false")
        let wire = TeamWire()
        wire.replies = [infoReply(preview), infoReply(preview), infoReply(preview), #"{"code":200,"msg":"已加入队伍","data":{"id":4101}}"#]
        let c = try membershipCoordinator(wire, writes: ["api/team/join"], session: session)
        await c.loadDetail(.invitation(" SYNTHETIC-TEAM "))
        c.prepare(.join(teamID: 4101, inviteCode: "SYNTHETIC-TEAM"))
        await c.confirm(try XCTUnwrap(c.review))
        let join = try XCTUnwrap(wire.requests.first { $0.url?.path == "/api/team/join" })
        XCTAssertEqual(join.httpMethod, "POST")
        XCTAssertEqual(bodyText(join), #"{"inviteCode":"SYNTHETIC-TEAM"}"#)
        XCTAssertEqual(c.messageKey, "team.done.join")
        XCTAssertEqual(c.postJoinDetailID, 4101)
    }

    func testJoinModeIsJSONPostWithJoinModeAndTeamIDAndKeepsServerMode() async throws {
        let session = try TeamSyntheticFixtures.session()
        let wire = TeamWire()
        wire.replies = [infoReply(), infoReply(), infoReply(), #"{"code":200,"msg":"组队方式已更新","data":{"joinMode":1}}"#]
        let c = try membershipCoordinator(wire, writes: ["api/team/join-mode"], session: session)
        await c.loadDetail(.id(4101))
        c.prepare(.changeJoinMode(teamID: 4101, mode: .invitation))
        await c.confirm(try XCTUnwrap(c.review))
        let mode = try XCTUnwrap(wire.requests.first { $0.url?.path == "/api/team/join-mode" })
        XCTAssertEqual(mode.httpMethod, "POST")
        XCTAssertEqual(bodyText(mode), #"{"joinMode":1,"teamId":4101}"#)
        XCTAssertEqual(c.confirmedJoinMode, .invitation)
    }

    func testCreateContractCarriesOwnerTypeOwnerIDSizeAndOptionalJoinMode() throws {
        let open = try TeamWriteContract(.create(context: TeamSyntheticFixtures.creation, size: 3, inviteOnly: false))
        XCTAssertEqual(open.path, "/api/team/create")
        XCTAssertEqual(open.fields, ["ownerType": .integer(2), "ownerId": .integer(5101), "maxMembers": .integer(3)])
        let invite = try TeamWriteContract(.create(context: TeamSyntheticFixtures.creation, size: 2, inviteOnly: true))
        XCTAssertEqual(invite.fields, ["ownerType": .integer(2), "ownerId": .integer(5101), "maxMembers": .integer(2), "joinMode": .integer(1)])
        XCTAssertThrowsError(try TeamWriteContract(.create(context: TeamSyntheticFixtures.creation, size: 5, inviteOnly: false)))
    }

    // MARK: TeamCommandWriter (api/team/command, /query, /cancel)

    private func commandWriter(_ wire: TeamWire) throws -> TeamCommandWriter {
        let approval = try OperationEndpointApproval(baseURL: teamBase, namespace: "k60-team", accountID: 901, paths: TeamCommandWriter.paths)
        let token = teamToken
        return try TeamCommandWriter(approval: approval, configuration: try APIConfiguration(baseURL: teamBase), transport: wire, token: { token })
    }

    func testCommandIsJSONPostInMPFieldOrderAndDecodesRejectedReceiptMessage() async throws {
        let wire = TeamWire()
        let seed = "0123456789abcdef0123456789abcdef"
        wire.replies = [#"{"code":200,"data":{"requestId":"0123456789abcdef0123456789abcdef","state":"REJECTED","errorCode":"TEAM_FULL","message":"队伍已满"}}"#]
        let writer = try commandWriter(wire)
        let receipt = await writer.submitReceipt(key: "team-4101", path: "api/team/command",
                                                 fields: ["action": "join", "targetId": "4101", "inviteCode": "K7M2QP"],
                                                 requestID: seed, token: teamToken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/command")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), teamToken)
        XCTAssertEqual(bodyText(request), #"{"inviteCode":"K7M2QP","targetId":"4101","action":"join","requestId":"0123456789abcdef0123456789abcdef"}"#)
        XCTAssertEqual(receipt.terminal, .rejected(200))
        XCTAssertEqual(receipt.errorCode, "TEAM_FULL")
        XCTAssertEqual(receipt.message, "队伍已满")
        let saved = writer.savedRequestID(for: "team-4101")
        XCTAssertNil(saved)
    }

    func testCommandQueryIsJSONPostWithSavedRequestIDOnly() async throws {
        let wire = TeamWire()
        let seed = "fedcba9876543210fedcba9876543210"
        wire.replies = [#"{"code":200,"data":{"requestId":"fedcba9876543210fedcba9876543210","state":"UNKNOWN"}}"#,
                        #"{"code":200,"data":{"requestId":"fedcba9876543210fedcba9876543210","state":"APPLIED"}}"#]
        let writer = try commandWriter(wire)
        let first = await writer.submitReceipt(key: "team-4101", path: "api/team/command",
                                               fields: ["action": "quit", "targetId": "4101"], requestID: seed, token: teamToken)
        XCTAssertEqual(first.terminal, .unknown)
        XCTAssertEqual(bodyText(wire.requests.first), #"{"targetId":"4101","action":"quit","requestId":"fedcba9876543210fedcba9876543210"}"#)
        let settled = await writer.query(key: "team-4101")
        let query = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(query.httpMethod, "POST")
        XCTAssertEqual(query.url?.path, "/api/team/command/query")
        XCTAssertEqual(bodyText(query), #"{"requestId":"fedcba9876543210fedcba9876543210"}"#)
        XCTAssertEqual(settled, .applied(200))
        let saved = writer.savedRequestID(for: "team-4101")
        XCTAssertNil(saved)
    }

    func testCommandCancelIsJSONPostWithOriginalFieldsPlusRequestID() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":{"requestId":"00112233445566778899aabbccddeeff","state":"UNKNOWN"}}"#,
                        #"{"code":200,"data":{"requestId":"00112233445566778899aabbccddeeff","state":"CANCELLED"}}"#]
        let writer = try commandWriter(wire)
        let fields = ["action": "kick", "targetId": "4101", "memberId": "902"]
        _ = await writer.submitReceipt(key: "team-4101", path: "api/team/command", fields: fields,
                                       requestID: "00112233445566778899aabbccddeeff", token: teamToken)
        let result = await writer.cancel(key: "team-4101", fields: fields)
        let cancel = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(cancel.httpMethod, "POST")
        XCTAssertEqual(cancel.url?.path, "/api/team/command/cancel")
        XCTAssertEqual(bodyText(cancel), #"{"action":"kick","memberId":"902","requestId":"00112233445566778899aabbccddeeff","targetId":"4101"}"#)
        XCTAssertEqual(result, .cancelled(200))
    }

    // MARK: applicants (api/team/applications, api/team/handle)

    func testApplicationsGapClientIsJSONPostWithTeamIDAndDecodesServerApplicantRow() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"msg":"ok","data":[{"memberId":903,"memberName":"小舟","memberAvatar":"https://cdn.team.test/a/903.png","applyMessage":"周六有空，一起走","appliedAt":1764392400000,"applyExpireTime":1764478800000},{"memberId":"904","memberName":"Lin","memberAvatar":"","applyMessage":""}]}"#]
        let client = AccountPublishGapClient(configuration: try APIConfiguration(baseURL: teamBase), transport: wire)
        let rows = try await client.teamApplications(teamID: 4101, token: teamToken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/applications")
        XCTAssertEqual(bodyText(request), #"{"teamId":4101}"#)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, 903)
        XCTAssertEqual(rows[0].userID, 903)
        XCTAssertEqual(rows[0].nickname, "小舟")
        XCTAssertEqual(rows[0].avatarURL, "https://cdn.team.test/a/903.png")
        XCTAssertEqual(rows[0].message, "周六有空，一起走")
        XCTAssertEqual(rows[1].id, 904)
        XCTAssertEqual(rows[1].nickname, "Lin")
    }

    func testApplicationsGapClientStillDecodesLegacyApplicantKeys() throws {
        let data = Data(#"[{"id":7,"userID":70,"nickname":"Legacy","avatarURL":"https://cdn.team.test/a/7.png","message":"hi"}]"#.utf8)
        let rows = try JSONDecoder().decode([TeamApplicantItem].self, from: data)
        XCTAssertEqual(rows, [TeamApplicantItem(id: 7, userID: 70, nickname: "Legacy", avatarURL: "https://cdn.team.test/a/7.png", message: "hi")])
    }

    func testApplicationsNearbyReaderIsJSONPostWithTeamIDAndDecodesApplicant() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":[{"memberId":903,"memberName":"小舟","memberAvatar":"https://cdn.team.test/a/903.png","applyMessage":"周六有空","appliedAt":1764392400000,"applyExpireTime":"1764478800000"}]}"#]
        let service = try nearbyService(wire, paths: ["api/team/applications"])
        let rows = try await service.applications(NearbyTeamID(4101), session: NearbyTeamSyntheticFixtures.session)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/applications")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(bodyText(request), #"{"teamId":4101}"#)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].memberID, NearbyApplicantID(903))
        XCTAssertEqual(rows[0].name, "小舟")
        XCTAssertEqual(rows[0].avatar, "https://cdn.team.test/a/903.png")
        XCTAssertEqual(rows[0].message, "周六有空")
        XCTAssertEqual(rows[0].appliedAt, .number(1764392400000))
        XCTAssertEqual(rows[0].applyExpireTime, .text("1764478800000"))
    }

    func testHandleIsJSONPostWithApprovedMemberAndTeamID() async throws {
        let wire = TeamWire()
        let client = AccountPublishRound4Client(configuration: try APIConfiguration(baseURL: teamBase), transport: wire)
        try await client.handleApplicant(teamID: 4101, memberID: 903, approved: false, token: teamToken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/handle")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(bodyText(request), #"{"approved":false,"memberId":903,"teamId":4101}"#)
        let built = try NearbyTeamRequest.action(.handle(team: NearbyTeamID(4101), applicant: NearbyApplicantID(903), approved: true))
        XCTAssertEqual(built.path, "/api/team/handle")
        XCTAssertEqual(built.method, "POST")
        let fields = (try? JSONSerialization.jsonObject(with: built.body ?? Data())) as? [String: Any] ?? [:]
        XCTAssertEqual(Set(fields.keys), ["approved", "memberId", "teamId"])
    }

    // MARK: nearby (api/team/nearby, api/team/my-applications, api/team/apply, api/team/withdraw)

    func testNearbyIsGetWithLatLngRadiusAndDecodesTeamCard() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":[{"teamId":501,"activityId":88,"topicId":12,"title":"Harbor dusk walk","activityName":"Harbor night route","leaderName":"阿青","leaderAvatar":"https://cdn.team.test/a/901.png","addressName":"Pier 39","coordSource":"ACTIVITY","productType":1,"distance":420.5,"latitude":37.808,"longitude":-122.409,"memberAvatars":["https://cdn.team.test/a/1.png","","https://cdn.team.test/a/2.png"],"joinedCount":2,"maxMembers":4,"pendingCount":1,"viewerStatus":"NONE","viewerHasTicket":true,"applyExpireTime":null}]}"#]
        let service = try nearbyService(wire, paths: ["api/team/nearby"])
        let rows = try await service.nearby(NearbyTeamSyntheticFixtures.context, session: NearbyTeamSyntheticFixtures.session)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/team/nearby")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(queryMap(request), ["lat": "37.78", "lng": "-122.42", "radius": "3000"])
        XCTAssertEqual(rows.count, 1)
        let team = rows[0]
        XCTAssertEqual(team.teamID, NearbyTeamID(501))
        XCTAssertEqual(team.activityID, 88)
        XCTAssertEqual(team.topicID, 12)
        XCTAssertEqual(team.title, "Harbor dusk walk")
        XCTAssertEqual(team.activityName, "Harbor night route")
        XCTAssertEqual(team.leaderName, "阿青")
        XCTAssertEqual(team.leaderAvatar, "https://cdn.team.test/a/901.png")
        XCTAssertEqual(team.addressName, "Pier 39")
        XCTAssertEqual(team.productLabelKey, "nearby.urbanExplore")
        XCTAssertEqual(team.distance, 420.5)
        XCTAssertEqual(team.memberAvatars, ["https://cdn.team.test/a/1.png", "https://cdn.team.test/a/2.png"])
        XCTAssertEqual(team.reportedJoinedCount, 2)
        XCTAssertEqual(team.reportedMaxMembers, 4)
        XCTAssertEqual(team.reportedPendingCount, 1)
        XCTAssertEqual(team.viewerStatus, NearbyViewerStatus.none)
        XCTAssertTrue(team.viewerHasTicket)
        XCTAssertEqual(team.mode, "apply")
        XCTAssertNil(team.applyExpireTime)
    }

    func testMyApplicationsIsBodylessPostAndDecodesStatusRows() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":[{"teamId":501,"title":"Harbor dusk walk","leaderName":"阿青","applyStatus":"PENDING","applyExpireTime":1764478800000,"activityName":"Harbor night route","leaderAvatar":"https://cdn.team.test/a/901.png","joinedCount":2,"maxMembers":4},{"teamId":"502","title":"Old street","leaderName":"Lin","applyStatus":"REJECTED"}]}"#]
        let service = try nearbyService(wire, paths: ["api/team/my-applications"])
        let rows = try await service.myApplications(session: NearbyTeamSyntheticFixtures.session)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/my-applications")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].id, NearbyTeamID(501))
        XCTAssertEqual(rows[0].title, "Harbor dusk walk")
        XCTAssertEqual(rows[0].leaderName, "阿青")
        XCTAssertEqual(rows[0].status, .pending)
        XCTAssertEqual(rows[0].applyExpireTime, .number(1764478800000))
        XCTAssertEqual(rows[0].activityName, "Harbor night route")
        XCTAssertEqual(rows[0].leaderAvatar, "https://cdn.team.test/a/901.png")
        XCTAssertEqual(rows[0].joinedCount, 2)
        XCTAssertEqual(rows[0].maxMembers, 4)
        XCTAssertEqual(rows[1].id, NearbyTeamID(502))
        XCTAssertEqual(rows[1].status, .rejected)
        XCTAssertNil(rows[1].joinedCount)
    }

    func testApplyIsJSONPostWithTeamIDAndDecodesServerExpiry() async throws {
        let session = NearbyTeamSyntheticFixtures.session
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":{"applyExpireTime":1764478800000}}"#]
        let configuration = try APIConfiguration(baseURL: teamBase)
        let approval = try OperationEndpointApproval(baseURL: teamBase, namespace: session.namespace, accountID: session.accountID,
                                                     paths: ["api/team/apply", "api/team/withdraw", "api/team/handle"])
        let token = teamToken
        let adapter = NearbyTeamHTTPWriteAdapter(configuration: configuration, transport: wire, approval: approval,
                                                 journal: TeamDispatchJournal(), currentSession: { session }, token: { _ in token },
                                                 freshEvidence: { review in
                                                     NearbyTeamWriteEvidence(session: review.session, team: review.team,
                                                                             applicant: review.applicant, application: review.application)
                                                 })
        let model = NearbyTeamSyntheticFixtures.coordinator()
        await model.loadNearby(NearbyTeamSyntheticFixtures.context)
        model.prepare(.apply(NearbyTeamID(501)))
        let review = try XCTUnwrap(model.review)
        let outcome = await adapter.submit(review)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/apply")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(bodyObject(request)["teamId"] as? Int, 501)
        XCTAssertTrue(Set(bodyObject(request).keys).isSubset(of: ["teamId", "message"]))
        XCTAssertEqual(outcome, .acknowledged(expiry: .number(1764478800000)))
        let withMessage = try NearbyTeamRequest.action(.apply(NearbyTeamID(501)), message: "  周六见  ")
        let fields = (try? JSONSerialization.jsonObject(with: withMessage.body ?? Data())) as? [String: Any] ?? [:]
        XCTAssertEqual(fields["message"] as? String, "周六见")
        XCTAssertEqual(fields["teamId"] as? Int, 501)
    }

    func testWithdrawIsJSONPostWithTeamIDOnly() throws {
        let built = try NearbyTeamRequest.action(.withdraw(NearbyTeamID(501)))
        XCTAssertEqual(built.method, "POST")
        XCTAssertEqual(built.path, "/api/team/withdraw")
        XCTAssertTrue(built.query.isEmpty)
        XCTAssertTrue(built.mutation)
        XCTAssertEqual(String(data: built.body ?? Data(), encoding: .utf8), #"{"teamId":501}"#)
    }

    // MARK: PlayerGapService (invite QR, trail)

    func testInviteQRCodeIsJSONPostWithTeamIDAndDecodesReadyImageAndCode() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"msg":"ok","data":{"teamId":4101,"inviteCode":" K7M2QP ","qrState":"READY","qrcodeUrl":"https://cdn.team.test/qr/4101.png"}}"#,
                        #"{"code":200,"data":{"teamId":4101,"inviteCode":"K7M2QP","qrState":"PENDING"}}"#]
        let service = gapService(wire)
        let ready = await service.teamInviteQRCode(teamID: 4101)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/invite-qrcode")
        XCTAssertEqual(bodyText(request), #"{"teamId":4101}"#)
        XCTAssertEqual(ready, .ready(qr: URL(string: "https://cdn.team.test/qr/4101.png")!, code: "K7M2QP"))
        let codeOnly = await service.teamInviteQRCode(teamID: 4101)
        XCTAssertEqual(codeOnly, .code("K7M2QP"))
    }

    func testTrailStateIsGetWithActivityIDAndDecodesConsentFlags() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":{"available":true,"share":true,"decided":false}}"#]
        let trail = TeamTrailModel(service: gapService(wire), activityID: 88)
        await trail.load()
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/team/area/state")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(queryMap(request), ["activityId": "88"])
        // O9: a server-side share=true with no local session is shown off and asked again; the server is told to stop.
        XCTAssertEqual(trail.state, TeamTrailState(available: true, share: false, decided: false))
        XCTAssertTrue(trail.needsConsent)
    }

    func testTrailConsentIsJSONPostWithStringActivityIDAndShare() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":{"available":true,"share":false}}"#]
        let trail = TeamTrailModel(service: gapService(wire), activityID: 88)
        let confirmed = await trail.consent(false)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/area/consent")
        XCTAssertEqual(bodyText(request), #"{"activityId":"88","share":false}"#)
        XCTAssertTrue(confirmed)
        XCTAssertEqual(trail.state, TeamTrailState(available: true, share: false, decided: true))
    }

    func testTrailSyncIsJSONPostWithPointsDoneAndDecodesTeams() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"data":{"available":true,"share":true,"mutual":true}}"#,
                        #"{"code":200,"data":{"available":true,"share":true,"mutual":true,"teams":[{"key":"t1","name":"Fox","avatar":"https://cdn.team.test/a/t1.png","done":2,"pts":[[30.25,120.15]],"ago":15},{"key":"t2","name":"Owl","avatar":"","done":"1","pts":[["30.3","120.2"]],"ago":40}]}}"#]
        let trail = TeamTrailModel(service: gapService(wire), activityID: 88)
        _ = await trail.consent(true)
        let points = [TeamTrailPoint(latitude: 30.25, longitude: 120.15), TeamTrailPoint(latitude: 30.26, longitude: 120.16)]
        let synced = await trail.tick(points: points, done: 3)
        let request = try XCTUnwrap(wire.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/area/sync")
        let body = bodyObject(request)
        XCTAssertEqual(Set(body.keys), ["activityId", "pts", "done"])
        XCTAssertEqual(body["activityId"] as? String, "88")
        XCTAssertEqual(body["done"] as? Int, 3)
        XCTAssertEqual((body["pts"] as? [[Double]])?.count, 1, "O9: one coarse area, not the route")
        XCTAssertTrue(synced)
        XCTAssertEqual(trail.teams.map(\.id), ["t1", "t2"])
        XCTAssertEqual(trail.teams[0].name, "Fox")
        XCTAssertEqual(trail.teams[0].avatar, "https://cdn.team.test/a/t1.png")
        XCTAssertEqual(trail.teams[0].done, 2)
        XCTAssertEqual(trail.teams[0].points.count, 1, "one coarse point per teammate")
        XCTAssertEqual(trail.teams[1].done, 1)
        XCTAssertEqual(trail.teams[1].initial, "O")
    }

    // MARK: TeamOrientBoardHTTPAccess (api/team/report)

    func testReportIsJSONPostWithTeamIDAndTrimmedReason() async throws {
        let wire = TeamWire()
        wire.replies = [#"{"code":200,"msg":"ok","data":{"taskId":9}}"#]
        let token = teamToken
        let access = TeamOrientBoardHTTPAccess(configuration: try APIConfiguration(baseURL: teamBase), transport: wire,
                                               session: { (901, token) })
        try await access.reportTeam(teamID: 4101, reason: "  队名含广告  ")
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/team/report")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(bodyText(request), #"{"reason":"队名含广告","teamId":4101}"#)
    }
}
