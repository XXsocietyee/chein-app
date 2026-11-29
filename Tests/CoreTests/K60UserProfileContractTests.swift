import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the `api/user/*` profile and participant paths
/// (MP `pages/addressinfo`, `pages/address`, `pages/gerenziliao`; receipt `docs/release/receipts/k60-contracts-d-r3.md`).
@MainActor final class K60UserProfileContractTests: XCTestCase {
    private final class UserProfileRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    @MainActor private final class UserProfileNicknameWire: ProfileNicknameDispatching {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest, authorization: ProfileNicknameReadAuthorization) async throws -> (Data, Int) {
            try authorization.forward(request) { requests.append(request) }
            return (reply, 200)
        }
    }

    @MainActor private final class UserProfileReviewWire: ProfileCurrentReviewDispatching {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest, authorization: ProfileCurrentReviewAuthorization) async throws -> (Data, Int) {
            try authorization.forward(request) { requests.append(request) }
            return (reply, 200)
        }
    }

    private let userProfileBase = URL(string: "https://profile.test/")!

    private func userProfileContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: userProfileBase, role: "player",
              session: try .init(accountID: 2, epoch: 1, namespace: "k60-user-profile", token: "test-token", role: "player"))
    }

    private func userProfileBodyText(_ request: URLRequest) -> String {
        String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
    }

    private func userProfileFieldCount(_ body: String) -> Int {
        body.components(separatedBy: "Content-Disposition:").count - 1
    }

    private func userProfileParticipant(_ json: String) throws -> ProfileParticipant {
        try JSONDecoder().decode(ProfileParticipant.self, from: Data(json.utf8))
    }

    private static let userProfileInfoReply = #"{"code":200,"msg":"ok","data":{"id":2,"nickname":"阿青","introduction":"周末在西湖边走路线","avatar":"https://cdn.profile.test/a/2.png","wechat":"https://cdn.profile.test/qr/2.png","casePics":"https://cdn.profile.test/c/1.jpg;https://cdn.profile.test/c/2.jpg","caseIntroducton":null,"sysCategoryList":[{"id":3,"categoryName":"城市漫步"},{"id":5,"categoryName":"夜游"}],"phone":"13812345678"}}"#

    private func userProfileSnapshot() throws -> ProfileEditSnapshot {
        struct Detail: Decodable { let data: ProfileEditSnapshot }
        return try JSONDecoder().decode(Detail.self, from: Data(Self.userProfileInfoReply.utf8)).data
    }

    // MARK: ParticipantService (pages/addressinfo saveAddress, pages/address delete)

    func testAddressActionCreateIsMultipartPostWithFormFieldsRequestIDAndDecodesCreatedRow() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"id":31,"fullName":"林小青","mobilePhone":"13800000000","province":null,"detailAddress":null,"isDefault":0}}"#.utf8)
        let service = ParticipantService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        var draft = ParticipantFormDraft()
        draft.fullName = " 林小青 "
        draft.mobilePhone = "13800000000"
        let requestID = UUID()
        let created = try await service.performReturningParticipant(.save(draft), requestID: requestID, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/address/action")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let body = userProfileBodyText(request)
        XCTAssertEqual(userProfileFieldCount(body), 4)
        XCTAssertTrue(body.contains("name=\"fullName\"\r\n\r\n林小青\r\n"))
        XCTAssertTrue(body.contains("name=\"mobilePhone\"\r\n\r\n13800000000\r\n"))
        XCTAssertTrue(body.contains("name=\"isDefault\"\r\n\r\n0\r\n"))
        XCTAssertTrue(body.contains("name=\"requestId\"\r\n\r\n\(requestID.uuidString.lowercased())\r\n"))
        XCTAssertFalse(body.contains("name=\"id\""))
        let row = try XCTUnwrap(created)
        XCTAssertEqual(row.id, 31)
        XCTAssertEqual(row.fullName, "林小青")
        XCTAssertEqual(row.mobilePhone, "13800000000")
        XCTAssertFalse(row.isDefault)
    }

    func testAddressActionEditKeepsIDAndHiddenAddressMetadataWithoutRequestID() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok"}"#.utf8)
        let service = ParticipantService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        let detail = try userProfileParticipant(#"{"id":7,"fullName":"林小青","mobilePhone":"13800000000","province":"浙江省杭州市西湖区","detailAddress":"北山街 1 号","isDefault":1}"#)
        var draft = ParticipantFormDraft(detail: detail)
        draft.fullName = "林青"
        let created = try await service.performReturningParticipant(.save(draft), requestID: UUID(), token: "test-token")
        XCTAssertNil(created)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/address/action")
        let body = userProfileBodyText(request)
        XCTAssertEqual(userProfileFieldCount(body), 6)
        XCTAssertTrue(body.contains("name=\"id\"\r\n\r\n7\r\n"))
        XCTAssertTrue(body.contains("name=\"fullName\"\r\n\r\n林青\r\n"))
        XCTAssertTrue(body.contains("name=\"mobilePhone\"\r\n\r\n13800000000\r\n"))
        XCTAssertTrue(body.contains("name=\"province\"\r\n\r\n浙江省杭州市西湖区\r\n"))
        XCTAssertTrue(body.contains("name=\"detailAddress\"\r\n\r\n北山街 1 号\r\n"))
        XCTAssertTrue(body.contains("name=\"isDefault\"\r\n\r\n1\r\n"))
        XCTAssertFalse(body.contains("name=\"requestId\""))
    }

    func testAddressDeleteIsMultipartPostWithIDOnly() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok"}"#.utf8)
        let service = ParticipantService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        try await service.perform(.delete(id: 7), token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/address/delete")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let body = userProfileBodyText(request)
        XCTAssertEqual(userProfileFieldCount(body), 1)
        XCTAssertTrue(body.contains("name=\"id\"\r\n\r\n7\r\n"))
        let fields = try ParticipantMutation.delete(id: 7).fields()
        XCTAssertEqual(fields, ["id": "7"])
    }

    // MARK: ProfileService (pages/address list, pages/addressinfo info)

    func testAddressListIsBodylessPostAndDecodesRowsAndTotal() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"rows":[{"id":7,"fullName":"林小青","mobilePhone":"13800000000","province":"浙江省杭州市西湖区","detailAddress":"北山街 1 号","isDefault":1},{"id":8,"fullName":"River Walker","mobilePhone":"+14155550100","province":null,"detailAddress":null,"isDefault":"0"}],"total":2}}"#.utf8)
        let service = ProfileService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        let facts = try await service.participantListFacts(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/address/list")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(facts.total, 2)
        XCTAssertEqual(facts.rows.count, 2)
        XCTAssertEqual(facts.rows[0].id, 7)
        XCTAssertEqual(facts.rows[0].fullName, "林小青")
        XCTAssertEqual(facts.rows[0].mobilePhone, "13800000000")
        XCTAssertEqual(facts.rows[0].oneLineAddress, "浙江省杭州市西湖区 北山街 1 号")
        XCTAssertTrue(facts.rows[0].isDefault)
        XCTAssertEqual(facts.rows[1].fullName, "River Walker")
        XCTAssertEqual(facts.rows[1].mobilePhone, "+14155550100")
        XCTAssertEqual(facts.rows[1].oneLineAddress, "")
        XCTAssertFalse(facts.rows[1].isDefault)
    }

    func testAddressInfoIsMultipartPostWithIDAndDecodesParticipant() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok","data":{"id":7,"fullName":"林小青","mobilePhone":"13800000000","province":"浙江省杭州市西湖区","detailAddress":"北山街 1 号","isDefault":true}}"#.utf8)
        let service = ProfileService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        let participant = try await service.participant(id: 7, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/address/info")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        let body = userProfileBodyText(request)
        XCTAssertEqual(userProfileFieldCount(body), 1)
        XCTAssertTrue(body.contains("name=\"id\"\r\n\r\n7\r\n"))
        XCTAssertEqual(participant.id, 7)
        XCTAssertEqual(participant.fullName, "林小青")
        XCTAssertEqual(participant.mobilePhone, "13800000000")
        XCTAssertEqual(participant.province, "浙江省杭州市西湖区")
        XCTAssertEqual(participant.detailAddress, "北山街 1 号")
        XCTAssertTrue(participant.isDefault)
    }

    // MARK: ProfileEditService (pages/gerenziliao)

    func testUserInfoIsFormPostWithMemberIDAndDecodesEditableProfile() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(Self.userProfileInfoReply.utf8)
        let service = ProfileEditService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        let snapshot = try await service.read(token: "test-token", memberID: 2)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/info")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("application/x-www-form-urlencoded") == true)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(userProfileBodyText(request), "member_id=2")
        XCTAssertEqual(snapshot.id, 2)
        XCTAssertEqual(snapshot.nickname, "阿青")
        XCTAssertEqual(snapshot.introduction, "周末在西湖边走路线")
        XCTAssertEqual(snapshot.avatar, "https://cdn.profile.test/a/2.png")
        XCTAssertEqual(snapshot.wechat, "https://cdn.profile.test/qr/2.png")
        XCTAssertEqual(snapshot.casePics, "https://cdn.profile.test/c/1.jpg;https://cdn.profile.test/c/2.jpg")
        XCTAssertEqual(snapshot.caseIntroduction, "")
        XCTAssertEqual(snapshot.tagIds, "3,5")
        XCTAssertEqual(snapshot.preferenceNames, [3: "城市漫步", 5: "夜游"])
        XCTAssertEqual(snapshot.phoneDisplay, .masked("138****5678"))
    }

    func testUserUpdateIsJSONPostWithMPKeysAndKeepsPreservedFields() async throws {
        let t = UserProfileRecorder()
        t.reply = Data(#"{"code":200,"msg":"ok"}"#.utf8)
        let service = ProfileEditService(configuration: try APIConfiguration(baseURL: userProfileBase), transport: t)
        let snapshot = try userProfileSnapshot()
        var draft = snapshot.draft
        draft.name = " 阿青青 "
        draft.introduction = "夜游爱好者"
        draft.routePreferenceIDs = [5]
        let payload = try ProfileEditPayload(draft: draft, preserving: snapshot)
        try await service.save(payload, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/update")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let object = try JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody))
        let json = try XCTUnwrap(object as? [String: Any])
        XCTAssertEqual(Set(json.keys), ["name", "introduction", "avatar", "wechat", "casePics", "tagIds"])
        XCTAssertEqual(json["name"] as? String, "阿青青")
        XCTAssertEqual(json["introduction"] as? String, "夜游爱好者")
        XCTAssertEqual(json["avatar"] as? String, "https://cdn.profile.test/a/2.png")
        XCTAssertEqual(json["wechat"] as? String, "https://cdn.profile.test/qr/2.png")
        XCTAssertEqual(json["casePics"] as? String, "https://cdn.profile.test/c/1.jpg;https://cdn.profile.test/c/2.jpg")
        XCTAssertEqual(json["tagIds"] as? String, "5")
    }

    // MARK: ProfileNicknameAvailabilityReader (gerenziliao retryNicknameCheck / moreNicknameSuggestions)

    private func userProfileNicknameReader(_ wire: UserProfileNicknameWire) throws -> ProfileNicknameAvailabilityReader {
        let c = try userProfileContext()
        let session = try ProfileEditSession(accountID: 2, epoch: 1, token: "test-token", viewerRevision: 3)
        let approval = try ProfileNicknameReadApproval(context: c, viewerRevision: 3, expiresAt: Date().addingTimeInterval(600))
        return ProfileNicknameAvailabilityReader(approval: approval, currentContext: { c }, currentSession: { session },
                                                 selected: { approval }, transport: wire)
    }

    func testNicknameCheckIsMultipartPostWithNormalizedNicknameAndDecodesTaken() async throws {
        let wire = UserProfileNicknameWire()
        wire.reply = Data(#"{"code":200,"data":{"nickname":"城市玩家","available":false,"errorCode":"NICKNAME_TAKEN"}}"#.utf8)
        let reader = try userProfileNicknameReader(wire)
        let result = try await reader.check(" 城市玩家 ")
        XCTAssertEqual(result, .taken)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/nickname/check")
        XCTAssertNil(request.url?.query)
        XCTAssertFalse(request.httpShouldHandleCookies)
        let body = userProfileBodyText(request)
        XCTAssertEqual(userProfileFieldCount(body), 1)
        XCTAssertTrue(body.contains("name=\"nickname\"\r\n\r\n城市玩家\r\n"))
        wire.reply = Data(#"{"code":200,"data":{"nickname":"城市玩家","available":true,"errorCode":null}}"#.utf8)
        let second = try await reader.check("城市玩家")
        XCTAssertEqual(second, .available)
    }

    func testNicknameSuggestIsMultipartPostWithBaseNameCursorAndDecodesNextSuggestion() async throws {
        let wire = UserProfileNicknameWire()
        wire.reply = Data(#"{"code":200,"data":{"nickname":"城市玩家#0002","available":true,"cursor":2}}"#.utf8)
        let reader = try userProfileNicknameReader(wire)
        let suggestion = try await reader.suggest("城市玩家", cursor: 1)
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/nickname/suggest")
        XCTAssertNil(request.url?.query)
        let body = userProfileBodyText(request)
        XCTAssertEqual(userProfileFieldCount(body), 2)
        XCTAssertTrue(body.contains("name=\"baseName\"\r\n\r\n城市玩家\r\n"))
        XCTAssertTrue(body.contains("name=\"cursor\"\r\n\r\n1\r\n"))
        XCTAssertEqual(suggestion.nickname, "城市玩家#0002")
        XCTAssertEqual(suggestion.cursor, 2)
    }

    // MARK: ProfileCurrentReviewReader (gerenziliao avatarReviewText)

    func testProfileReviewIsBodylessGetWithoutQueryAndDecodesRejectedAvatar() async throws {
        let c = try userProfileContext()
        let session = try ProfileEditSession(accountID: 2, epoch: 1, token: "test-token", viewerRevision: 3)
        let approval = try ProfileCurrentReviewReadApproval(context: c, viewerRevision: 3, expiresAt: Date().addingTimeInterval(600))
        let wire = UserProfileReviewWire()
        wire.reply = Data(#"{"code":200,"msg":"ok","data":{"available":true,"currentVersion":4,"avatar":{"versionNo":4,"state":"REJECTED","live":false}}}"#.utf8)
        let reader = ProfileCurrentReviewReader(baseURL: c.baseURL, namespace: c.session.namespace,
                                                currentSession: { session }, currentApproval: { approval },
                                                currentContext: { c }, transport: wire)
        let snapshot = try userProfileSnapshot()
        let key = try XCTUnwrap(reader.key(snapshot: snapshot, editorID: UUID(), lifetimeID: UUID(), draftRevision: 0, readRevision: 1))
        let receipt = try await reader.read(snapshot: snapshot, key: key, isCurrent: { true })
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/user/profile/review")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertTrue(receipt.available)
        XCTAssertEqual(receipt.currentVersion, 4)
        XCTAssertEqual(receipt.avatar?.versionNo, 4)
        XCTAssertEqual(receipt.avatar?.state, .rejected)
        XCTAssertEqual(receipt.avatar?.live, false)
        XCTAssertEqual(receipt.rejectedFact?.versionNo, 4)
        XCTAssertEqual(receipt.rejectedFact?.liveWhenRead, false)
    }
}
