import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the `api/user/*` social and ledger reads plus `api/ugc/block`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`). Every read goes through the real Core service
/// and a recording transport. The ledgers are reads only; no money write is built or sent here.
@MainActor final class K60UserSocialLedgerContractTests: XCTestCase {
    private final class LedgerRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data("{\"code\":200}".utf8) : replies.removeFirst(), 200)
        }
    }

    private let ledgerBase = URL(string: "https://ledger.test/")!
    private let ledgerToken = "ledger-token"

    private func ledgerConfig() throws -> APIConfiguration { try APIConfiguration(baseURL: ledgerBase) }

    private func ledgerBody(_ request: URLRequest) -> String {
        String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
    }

    private func ledgerFieldCount(_ request: URLRequest) -> Int {
        ledgerBody(request).components(separatedBy: "Content-Disposition:").count - 1
    }

    private func ledgerHasField(_ request: URLRequest, _ key: String, _ value: String) -> Bool {
        ledgerBody(request).contains("name=\"\(key)\"\r\n\r\n\(value)\r\n")
    }

    private func ledgerIsMultipart(_ request: URLRequest) -> Bool {
        request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true
    }

    // MARK: api/user/follow/action (MemberRound2Service, club owner follow)

    func testFollowActionIsFormPostWithFollowMemberIDAndFollowFlag() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"关注成功","data":{"follow":1}}"#.utf8)]
        let service = MemberRound2Service(baseURL: ledgerBase, token: { "ledger-token" }, transport: t)
        let reply = await service.followClubOwner(memberID: 4, follow: true)
        guard case .ok(let data, let message) = reply else { return XCTFail("follow reply") }
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/follow/action")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertEqual(ledgerBody(request), "follow=1&follow_member_id=4")
        XCTAssertEqual(message, "关注成功")
        XCTAssertEqual(data["follow"].integer, 1)

        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"follow":0}}"#.utf8)]
        _ = await service.followClubOwner(memberID: 4, follow: false)
        XCTAssertEqual(t.requests.count, 2)
        XCTAssertEqual(ledgerBody(t.requests[1]), "follow=0&follow_member_id=4")
    }

    // MARK: api/user/public-info (SocialAccountService.profile)

    func testPublicInfoIsMultipartPostWithMemberIDAndDecodesProfileHeader() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"id":82,"nickname":"阿青","avatar":"https://cdn.ledger.test/a/82.png","introduction":"周末城市漫步","levelId":3,"followNum":12,"fansNum":40,"friendNum":5,"likeNum":210,"topicNum":2,"activityNum":4,"isFollow":1,"sysCategoryList":[{"id":6,"categoryName":"城市漫步"}],"casePics":"https://cdn.ledger.test/w/1.png;https://cdn.ledger.test/w/2.png","createTime":"2025-03-14 10:00:00","role":"club","balance":100000}}"#.utf8)]
        let service = SocialAccountService(configuration: try ledgerConfig(), transport: t)
        let profile = try await service.profile(memberID: 82, token: nil)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/public-info")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertTrue(ledgerIsMultipart(request))
        XCTAssertEqual(ledgerFieldCount(request), 1)
        XCTAssertTrue(ledgerHasField(request, "member_id", "82"))
        XCTAssertEqual(profile.id, 82)
        XCTAssertEqual(profile.nickname, "阿青")
        XCTAssertEqual(profile.avatar, "https://cdn.ledger.test/a/82.png")
        XCTAssertEqual(profile.introduction, "周末城市漫步")
        XCTAssertEqual(profile.level, 3)
        XCTAssertEqual(profile.following, 12)
        XCTAssertEqual(profile.followers, 40)
        XCTAssertEqual(profile.friends, 5)
        XCTAssertEqual(profile.likes, 210)
        XCTAssertEqual(profile.published, 6)
        XCTAssertEqual(profile.isFollowed, true)
        XCTAssertEqual(profile.interests.map(\.name), ["城市漫步"])
        XCTAssertEqual(profile.workImages.count, 2)
        XCTAssertEqual(profile.joinDate, "2025.03.14")
        XCTAssertEqual(profile.role, "club")
    }

    // MARK: api/user/invite_list + reward scan on api/user/points/list (SocialAccountService.invitationHistory)

    func testInviteListIsMultipartPostWithPageAndDecodesMembersAndRewardScan() async throws {
        let t = LedgerRecorder()
        t.replies = [
            Data(#"{"code":200,"msg":"ok","data":{"rows":[{"id":7,"nickname":"小林","avatar":"https://cdn.ledger.test/a/7.png","createTime":"2026-11-02 09:12:00"},{"id":8,"nickname":"River Walker","avatar":null,"createTime":"2026-11-20 18:40:00"}],"total":2}}"#.utf8),
            Data(#"{"code":200,"msg":"ok","data":{"rows":[{"id":301,"eventType":5,"eventId":"7","changePoints":"20","createTime":"2026-11-03 10:00:00"},{"id":302,"eventType":1,"eventId":"8","changePoints":"5","createTime":"2026-11-21 10:00:00"}],"total":2}}"#.utf8)
        ]
        let service = SocialAccountService(configuration: try ledgerConfig(), transport: t)
        let history = try await service.invitationHistory(page: 1, token: ledgerToken)
        XCTAssertEqual(t.requests.count, 2)
        let invites = t.requests[0]
        XCTAssertEqual(invites.httpMethod, "POST")
        XCTAssertEqual(invites.url?.path, "/api/user/invite_list")
        XCTAssertEqual(invites.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertTrue(ledgerIsMultipart(invites))
        XCTAssertEqual(ledgerFieldCount(invites), 2)
        XCTAssertTrue(ledgerHasField(invites, "pageNum", "1"))
        XCTAssertTrue(ledgerHasField(invites, "pageSize", "100"))
        let scan = t.requests[1]
        XCTAssertEqual(scan.url?.path, "/api/user/points/list")
        XCTAssertEqual(ledgerFieldCount(scan), 2)
        XCTAssertTrue(ledgerHasField(scan, "pageNum", "1"))
        XCTAssertTrue(ledgerHasField(scan, "pageSize", "200"))
        XCTAssertEqual(history.page.members.map(\.id), [7, 8])
        XCTAssertEqual(history.page.members[0].nickname, "小林")
        XCTAssertEqual(history.page.members[0].avatar, "https://cdn.ledger.test/a/7.png")
        XCTAssertEqual(history.page.members[0].createdAt, "2026-11-02 09:12:00")
        XCTAssertNil(history.page.members[1].avatar)
        XCTAssertEqual(history.page.total, 2)
        XCTAssertTrue(history.rewardsReady)
        XCTAssertEqual(history.status(for: history.page.members[0]), .earned(SocialInviteReward(points: 20, createdAt: "2026-11-03 10:00:00")))
        XCTAssertEqual(history.status(for: history.page.members[1]), .pendingFirstPurchase)
    }

    /// MP wave2 f13cebaa: the invite reward scan reads every ledger page (200 each, up to 8).
    private func pointsPage(_ start: Int, count: Int, total: Int, inviteEvery: Int = 50) -> Data {
        let rows = (start..<(start + count)).map { id -> String in
            id % inviteEvery == 0 ? #"{"id":\#(id),"eventType":5,"eventId":"\#(id)","changePoints":"10","createTime":"t"}"#
                                  : #"{"id":\#(id),"eventType":1,"eventId":"x","changePoints":"1","createTime":"t"}"#
        }
        return Data(#"{"code":200,"data":{"rows":[\#(rows.joined(separator: ","))],"total":\#(total)}}"#.utf8)
    }

    func testRewardScanReadsAllLedgerPagesUntilTotalIsCovered() async throws {
        let t = LedgerRecorder()
        t.replies = [pointsPage(1, count: 200, total: 450), pointsPage(201, count: 200, total: 450), pointsPage(401, count: 50, total: 450)]
        let scan = try await SocialAccountService(configuration: try ledgerConfig(), transport: t).rewards(token: ledgerToken)
        XCTAssertEqual(t.requests.count, 3)
        XCTAssertTrue(ledgerHasField(t.requests[2], "pageNum", "3"))
        XCTAssertEqual(scan.fetchedCount, 450); XCTAssertEqual(scan.total, 450); XCTAssertTrue(scan.isComplete)
        XCTAssertEqual(scan.rewards["400"]?.points, 10)
        XCTAssertEqual(scan.rewards["450"]?.points, 10)
    }

    func testRewardScanWithChangedTotalOrRepeatedPageIsUnfinished() async throws {
        let changed = LedgerRecorder()
        changed.replies = [pointsPage(1, count: 200, total: 450), pointsPage(201, count: 200, total: 451)]
        let a = try await SocialAccountService(configuration: try ledgerConfig(), transport: changed).rewards(token: ledgerToken)
        XCTAssertNil(a.total); XCTAssertFalse(a.isComplete); XCTAssertEqual(a.fetchedCount, 200)
        let repeated = LedgerRecorder()
        repeated.replies = [pointsPage(1, count: 200, total: 450), pointsPage(1, count: 200, total: 450)]
        let b = try await SocialAccountService(configuration: try ledgerConfig(), transport: repeated).rewards(token: ledgerToken)
        XCTAssertNil(b.total); XCTAssertEqual(repeated.requests.count, 2)
    }

    // MARK: api/user/points/list (WalletCommerceService.ledger(.points), points detail)

    func testPointsListIsMultipartPostWithPageAndDecodesLedgerRows() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"rows":[{"id":501,"currentPoints":"100","changePoints":"20","afterPoints":"120","changeType":1,"eventType":5,"eventId":7,"changeReason":"邀请好友首单奖励","createTime":"2026-11-03 10:00:00"},{"id":502,"currentPoints":120,"changePoints":-30,"afterPoints":90,"changeType":2,"eventType":14,"changeReason":"兑换城市徽章","createTime":"2026-11-10 12:30:00"}],"total":2}}"#.utf8)]
        let service = WalletCommerceService(configuration: try ledgerConfig(), transport: t)
        let page = try await service.ledger(.points, page: 1, pageSize: 20, token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/points/list")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(ledgerIsMultipart(request))
        XCTAssertEqual(ledgerFieldCount(request), 2)
        XCTAssertTrue(ledgerHasField(request, "pageNum", "1"))
        XCTAssertTrue(ledgerHasField(request, "pageSize", "20"))
        XCTAssertEqual(page.total, 2)
        XCTAssertEqual(page.page, 1)
        XCTAssertEqual(page.rows.count, 2)
        let first = page.rows[0]
        XCTAssertEqual(first.id, 501)
        XCTAssertEqual(first.currentPoints?.value, Decimal(100))
        XCTAssertEqual(first.changePoints?.value, Decimal(20))
        XCTAssertEqual(first.afterPoints?.value, Decimal(120))
        XCTAssertEqual(first.changeType, 1)
        XCTAssertEqual(first.eventType, 5)
        XCTAssertEqual(first.eventId, 7)
        XCTAssertEqual(first.changeReason, "邀请好友首单奖励")
        XCTAssertEqual(first.createTime, "2026-11-03 10:00:00")
        XCTAssertEqual(first.signedText(points: true, income: false), "+20")
        XCTAssertEqual(page.rows[1].changePoints?.value, Decimal(-30))
        XCTAssertEqual(page.rows[1].signedText(points: true, income: false), "−30")
        XCTAssertFalse(page.hasMore(loadedCount: 2))
    }

    // MARK: api/user/points/statistics (ProfileWeeklyPointsService)

    func testPointsStatisticsIsBodylessPostAndDecodesWeekRank() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"weekPoints":35,"rankPercentage":"TOP12%","totalUsers":240,"userRank":28}}"#.utf8)]
        let service = ProfileWeeklyPointsService(configuration: try ledgerConfig(), transport: t)
        let stats = try await service.read(token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/points/statistics")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertEqual(stats.weekPoints, 35)
        XCTAssertEqual(stats.rankPercentage, "TOP12%")
        XCTAssertEqual(stats.totalUsers, 240)
        XCTAssertEqual(stats.userRank, 28)
    }

    // MARK: api/user/balance/list (WalletCommerceService.ledger(.income), earnings / analysis)

    func testBalanceListIsMultipartPostWithPageAndEventTypeAndDecodesIncomeRows() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"rows":[{"id":901,"changeBalance":"12.50","afterBalance":"88.00","changeType":1,"eventType":1,"eventId":44,"changeReason":"西湖夜游分成","createTime":"2026-11-18 21:05:00","currency":"CNY"}],"total":"1"}}"#.utf8)]
        let service = WalletCommerceService(configuration: try ledgerConfig(), transport: t)
        let page = try await service.ledger(.income(.create), page: 1, pageSize: 20, token: ledgerToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/balance/list")
        XCTAssertTrue(ledgerIsMultipart(request))
        XCTAssertEqual(ledgerFieldCount(request), 3)
        XCTAssertTrue(ledgerHasField(request, "pageNum", "1"))
        XCTAssertTrue(ledgerHasField(request, "pageSize", "20"))
        XCTAssertTrue(ledgerHasField(request, "eventType", "1"))
        XCTAssertEqual(page.total, 1)
        let row = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(row.id, 901)
        XCTAssertEqual(row.changeBalance?.value, Decimal(string: "12.50"))
        XCTAssertEqual(row.afterBalance?.value, Decimal(88))
        XCTAssertEqual(row.incomeDirection, .income)
        XCTAssertEqual(row.incomeEventKey, "wallet.event.topicShare")
        XCTAssertEqual(row.eventId, 44)
        XCTAssertEqual(row.changeReason, "西湖夜游分成")
        XCTAssertEqual(row.createTime, "2026-11-18 21:05:00")
        XCTAssertEqual(row.currency, "CNY")

        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"rows":[],"total":0}}"#.utf8)]
        _ = try await service.ledger(.income(.all), page: 2, pageSize: 20, token: ledgerToken)
        let all = t.requests[1]
        XCTAssertEqual(ledgerFieldCount(all), 2)
        XCTAssertTrue(ledgerHasField(all, "pageNum", "2"))
        XCTAssertFalse(ledgerBody(all).contains("name=\"eventType\""))
    }

    // MARK: api/user/player-code (PlayerGapService.playerCode)

    func testPlayerCodeIsEmptyJSONPostAndDecodesHTTPSQRCodeOnly() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"qr":" https://cdn.ledger.test/qr/2.png "}}"#.utf8)]
        let service = PlayerGapService(baseURL: ledgerBase, accountID: 2, token: { "ledger-token" }, transport: t)
        let qr = await service.playerCode()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/player-code")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        let json = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
        let object = try XCTUnwrap(json)
        XCTAssertEqual(object.count, 0)
        XCTAssertEqual(qr, URL(string: "https://cdn.ledger.test/qr/2.png"))

        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"qr":"data:image/png;base64,AAAA"}}"#.utf8)]
        let inline = await service.playerCode()
        XCTAssertNil(inline)
    }

    // MARK: api/user/list (PublishingService.read(.collaborators))

    func testUserListIsMultipartPostWithUserTypeAndTrimmedKeywordAndDecodesCollaborators() async throws {
        let t = LedgerRecorder()
        t.replies = [Data(#"{"code":200,"msg":"ok","data":{"rows":[{"id":21,"nickname":"阿青","avatar":"https://cdn.ledger.test/a/21.png","followNum":12},{"id":22,"nickname":"River Walker","avatar":null}],"total":2}}"#.utf8)]
        let session = PublishingSession(namespace: "k60-ledger", accountID: 2, epoch: UUID(), role: "club", region: .china)
        let configuration = try ledgerConfig()
        let credential = try PublishingCredentials(session: session, token: ledgerToken)
        let grant = try OperationEndpointApproval(baseURL: configuration.baseURL, namespace: session.namespace,
                                                  accountID: session.accountID, paths: ["api/user/list"])
        let guarded = PublishingApprovedReadTransport(configuration: configuration, approval: grant, transport: t,
                                                      currentCredentials: { credential })
        let service = PublishingService(configuration: configuration, transport: guarded, credentials: { credential })
        let query = PublishingRead.collaborators(keyword: "  阿青 ")
        let value = try await service.read(query, session: session)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/user/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertTrue(ledgerIsMultipart(request))
        XCTAssertEqual(ledgerFieldCount(request), 2)
        XCTAssertTrue(ledgerHasField(request, "user_type", "0"))
        XCTAssertTrue(ledgerHasField(request, "keyword", "阿青"))
        let options = try PublishingContracts.options(value, kind: query)
        XCTAssertEqual(options.map(\.id), [21, 22])
        XCTAssertEqual(options[0].name, "阿青")
        XCTAssertEqual(options[0].detail, "12")
        XCTAssertEqual(options[1].name, "River Walker")
        XCTAssertEqual(options[1].detail, "—")
        XCTAssertEqual(PublishingRead.collaborators(keyword: " ").request.fields.count, 1)
    }

    // MARK: api/ugc/block (catalog only: RePoint10Routes re-points it to api/im/block)

    func testUgcBlockIsRepointedToImBlockFormPostWithTargetMemberID() throws {
        let mapping = try XCTUnwrap(RePoint10Routes.mapping(for: "api/ugc/block"))
        XCTAssertEqual(mapping.iosPath, "/api/ugc/block")
        XCTAssertEqual(mapping.status, .repointed)
        XCTAssertEqual(mapping.productionMethod, "POST")
        XCTAssertEqual(mapping.productionPath, "/api/im/block")
        XCTAssertEqual(mapping.encoding, "form")
        let request = try XCTUnwrap(RePoint10Routes.formRequest(baseURL: ledgerBase, iosPath: "/api/ugc/block",
                                                                fields: ["target_member_id": "7"], token: ledgerToken))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/im/block")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertEqual(ledgerBody(request), "target_member_id=7")
        XCTAssertNil(RePoint10Routes.formRequest(baseURL: ledgerBase, iosPath: "/api/ugc/block",
                                                 fields: ["target_member_id": "0"], token: ledgerToken))
        XCTAssertNil(RePoint10Routes.formRequest(baseURL: ledgerBase, iosPath: "/api/ugc/block",
                                                 fields: ["memberId": "7"], token: ledgerToken))
    }
}
