import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the registration domain (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// `api/registration/explore-completion` through the real `ExploreCompletionSessionReader` and a recording transport.
@MainActor final class K60RegistrationContractTests: XCTestCase {
    private final class RegistrationRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private let registrationBase = URL(string: "https://registration.test/")!

    private func registrationContext() throws -> RuntimeDependencyContext {
        .init(market: .china, baseURL: registrationBase, role: "player",
              session: try .init(accountID: 7, epoch: 1, namespace: "k60-registration", token: "test-token"))
    }

    private func exploreTarget() throws -> ExploreCompletionTarget {
        let row: [String: Any] = ["id": 41, "memberId": 7, "purchaseKind": 3, "paymentStatus": 2, "registrationStatus": 2]
        let order = try JSONDecoder().decode(ProfileOrder.self, from: JSONSerialization.data(withJSONObject: row))
        return try XCTUnwrap(ExploreCompletionTarget(order: order, requestedID: 41, accountID: 7))
    }

    func testExploreCompletionIsMultipartPostWithIDOnlyAndDecodesStampsAwardsAndRevisit() async throws {
        let c = try registrationContext(), t = RegistrationRecorder()
        let approval = try ExploreCompletionReadApproval(context: c, expiresAt: Date().addingTimeInterval(600))
        let reader = ExploreCompletionSessionReader(configuration: try APIConfiguration(baseURL: registrationBase), http: t,
                                                    approval: approval, current: { c })
        let body: [String: Any] = [
            "registrationId": 41, "topicId": 990014, "completed": true, "requiredChapterCount": 3, "redeemedChapterCount": 3,
            "stamps": [["chapterId": 10, "title": "外白渡桥", "collected": true, "obtainedAt": "2026-11-20 10:00:00"],
                       ["chapterId": 11, "title": "和平饭店", "collected": true, "obtainedAt": "2026-11-20 10:40:00"],
                       ["chapterId": 12, "title": "外滩源", "collected": true, "obtainedAt": "2026-11-20 11:15:00"]],
            "awards": ["credited": true, "points": 30, "earnedXp": 120, "couponGranted": false,
                       "items": [["kind": "BADGE", "title": "外滩夜行者", "iconUrl": "https://cdn.registration.test/b.png"]]],
            "revisit": ["clubId": 501, "clubName": "城市漫步社", "clubLogo": "https://cdn.registration.test/club.png",
                        "clubLeaderMemberId": 88, "followed": true, "joined": false,
                        "nextEdition": ["topicId": 990015, "name": "外滩夜行 · 冬季版", "imgUrl": "https://cdn.registration.test/n.jpg"]]]
        t.reply = try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": body])
        let snapshot = try await reader.read(try exploreTarget())
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/explore-completion")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue((request.value(forHTTPHeaderField: "Content-Type") ?? "").hasPrefix("multipart/form-data; boundary="))
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let route = try XCTUnwrap(ExploreCompletionReadRoute(request: request, baseURL: registrationBase))
        XCTAssertEqual(route.registrationID, 41)
        XCTAssertEqual(snapshot.registrationID, 41)
        XCTAssertEqual(snapshot.topicID, 990014)
        XCTAssertTrue(snapshot.completed)
        XCTAssertEqual(snapshot.requiredChapterCount, 3)
        XCTAssertEqual(snapshot.redeemedChapterCount, 3)
        XCTAssertEqual(snapshot.stamps.map(\.chapterID), [10, 11, 12])
        XCTAssertEqual(snapshot.stamps.first?.title, "外白渡桥")
        XCTAssertTrue(snapshot.stamps.allSatisfy(\.collected))
        XCTAssertNotNil(snapshot.stamps.first?.obtainedAt)
        XCTAssertTrue(snapshot.awards.credited)
        XCTAssertEqual(snapshot.awards.points, 30)
        XCTAssertEqual(snapshot.awards.earnedXP, 120)
        XCTAssertEqual(snapshot.awards.couponGranted, false)
        XCTAssertEqual(snapshot.awards.items.map(\.kind), ["BADGE"])
        XCTAssertEqual(snapshot.awards.items.first?.title, "外滩夜行者")
        XCTAssertEqual(snapshot.revisit?.clubID, 501)
        XCTAssertEqual(snapshot.revisit?.clubName, "城市漫步社")
        XCTAssertEqual(snapshot.revisit?.clubLeaderMemberID, 88)
        XCTAssertEqual(snapshot.revisit?.followed, true)
        XCTAssertEqual(snapshot.revisit?.joined, false)
        XCTAssertEqual(snapshot.revisit?.nextEdition?.topicID, 990015)
        XCTAssertEqual(snapshot.revisit?.nextEdition?.name, "外滩夜行 · 冬季版")
    }

    // MARK: slice 16, registration quote / create / reads / lifecycle request shapes

    private final class RegistrationRouteRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String: Data] = [:]
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies[request.url?.path ?? ""] ?? Data(), 200)
        }
    }

    private func registrationEnvelope(_ data: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "ok", "data": data])
    }

    private func registrationJSON(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        let object = try JSONSerialization.jsonObject(with: data)
        return try XCTUnwrap(object as? [String: Any])
    }

    private func registrationFormNames(_ request: URLRequest) -> [String] {
        let text = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return text.components(separatedBy: "form-data; name=\"").dropFirst().compactMap { part in
            part.split(separator: "\"").first.map(String.init)
        }
    }

    private func registrationFormValue(_ request: URLRequest, _ key: String) -> String? {
        let text = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        guard let start = text.range(of: "form-data; name=\"" + key + "\"\r\n\r\n") else { return nil }
        let rest = text[start.upperBound...]
        guard let end = rest.range(of: "\r\n") else { return nil }
        return String(rest[..<end.lowerBound])
    }

    private func registrationURLEncoded(_ request: URLRequest) -> [String: String] {
        let text = request.httpBody.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        var components = URLComponents()
        components.percentEncodedQuery = text
        var fields: [String: String] = [:]
        for item in components.queryItems ?? [] { fields[item.name] = item.value ?? "" }
        return fields
    }

    /// MP baoming `quote` reply: price lines, delivery (包含内容), marketing adjustments, 完局奖励 and channels.
    private func registrationQuoteFixture() -> [String: Any] {
        [
            "payAmount": 25, "pointsUsed": 100, "pointsDeductYuan": 1, "pointsUsable": true, "pointsBalance": 320,
            "memberDiscountYuan": 0, "couponDeductYuan": 5, "clubMember": true, "quoteSign": "qs-k60-3201-77",
            "prioritySignupEnabled": true, "refundDeadline": "2026-12-05 18:00:00", "refundableNow": true, "coveredByPass": false,
            "delivery": ["purchaseKind": 1, "ticketName": "成人票", "minPeople": 1, "maxPeople": 1, "needAudit": 1,
                         "serviceStartAt": "2026-12-06T09:00:00+08:00", "serviceEndAt": "2026-12-06T12:00:00+08:00",
                         "beneficiaryKind": "PAYER_SELF", "refundRule": "活动开始前 24 小时可退"],
            "marketingSign": "mk-k60-1", "listAmount": 31.5, "marketingDiscountAmount": 6.5,
            "marketingAdjustments": [["kind": "COUPON", "code": "C1", "label": "新人券", "amount": -5],
                                     ["kind": "MEMBER", "code": "M1", "label": "会员价", "amount": -1.5],
                                     ["kind": "NOOP", "code": "Z", "label": "不显示", "amount": 0]],
            "completeRewardCoupon": ["couponName": "外滩咖啡券"], "paymentChannels": ["APP", "JSAPI"], "currency": "CNY"
        ]
    }

    private func registrationLifecycleDetail(registrationStatus: Int, paymentStatus: Int, refundable: Bool) throws -> OrderLifecycleDetail {
        let row: [String: Any] = [
            "id": 9001, "memberId": 7, "ownerType": 2, "ownerId": 3201, "registrationNo": "R20261129000901",
            "registrationStatus": registrationStatus, "paymentStatus": paymentStatus, "verificationStatus": 0,
            "payableAmount": 25, "refundInfo": ["refundable": refundable]
        ]
        return try JSONDecoder().decode(OrderLifecycleDetail.self, from: JSONSerialization.data(withJSONObject: row))
    }

    func testQuoteIsJSONPostWithOwnerTicketPointsChildAgeAndDecodesPriceDeliveryAndMarketing() async throws {
        let t = RegistrationRecorder()
        let service = RegistrationService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t)
        t.reply = try registrationEnvelope(registrationQuoteFixture())
        let selection = try RegistrationQuoteRequest(ownerID: 3201, ticketID: 77, usePoints: true, childAge: 8)
        let quote = try await service.quote(selection, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/quote")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "test-token")
        let body = try registrationJSON(request)
        XCTAssertEqual(Set(body.keys), ["ownerType", "ownerId", "ticketId", "isUsePoint", "childAge"])
        XCTAssertEqual(body["ownerType"] as? Int, 2)
        XCTAssertEqual(body["ownerId"] as? Int, 3201)
        XCTAssertEqual(body["ticketId"] as? Int, 77)
        XCTAssertEqual(body["isUsePoint"] as? Int, 1)
        XCTAssertEqual(body["childAge"] as? Int, 8)
        XCTAssertEqual(quote.payAmount, Decimal(25))
        XCTAssertEqual(quote.pointsUsed, 100)
        XCTAssertEqual(quote.pointsDeductYuan, Decimal(1))
        XCTAssertEqual(quote.availablePoints, 320)
        XCTAssertEqual(quote.couponDeductYuan, Decimal(5))
        XCTAssertTrue(quote.clubMember)
        XCTAssertEqual(quote.quoteSign, "qs-k60-3201-77")
        XCTAssertTrue(quote.prioritySignupEnabled)
        XCTAssertEqual(quote.refundDeadline, "2026-12-05 18:00:00")
        XCTAssertEqual(quote.refundableNow, true)
        XCTAssertFalse(quote.coveredByPass)
        XCTAssertEqual(quote.delivery?.ticketName, "成人票")
        XCTAssertEqual(quote.delivery?.purchaseKind, 1)
        XCTAssertEqual(quote.delivery?.needAudit, true)
        XCTAssertEqual(quote.delivery?.beneficiaryKind, "PAYER_SELF")
        XCTAssertEqual(quote.delivery?.refundRule, "活动开始前 24 小时可退")
        XCTAssertNotNil(quote.delivery?.serviceStartAt)
        XCTAssertNotNil(quote.delivery?.serviceEndAt)
        XCTAssertEqual(quote.marketingSign, "mk-k60-1")
        XCTAssertEqual(quote.listAmount, Decimal(string: "31.5"))
        XCTAssertEqual(quote.marketingDiscountAmount, Decimal(string: "6.5"))
        XCTAssertEqual(quote.marketingAdjustments.map(\.label), ["新人券", "会员价"])
        XCTAssertEqual(quote.marketingAdjustments.map(\.amount), [Decimal(5), Decimal(string: "1.5")!])
        XCTAssertEqual(quote.completeRewardCouponName, "外滩咖啡券")
        XCTAssertEqual(quote.paymentChannels ?? [], ["APP", "JSAPI"])
        XCTAssertEqual(quote.currency, "CNY")
        XCTAssertTrue(quote.isUsableForCreate)
        XCTAssertTrue(quote.showsMarketingAdjustments)
        XCTAssertFalse(quote.paymentChannelUnavailable)
        XCTAssertFalse(quote.requiresNonRefundableConfirmation)
    }

    func testCreateIsJSONPostEchoingQuoteSignMarketingSignAndRequestIDAndDecodesRegistration() async throws {
        let t = RegistrationRecorder()
        let service = RegistrationService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t)
        let selection = try RegistrationQuoteRequest(ownerID: 3201, ticketID: 77, usePoints: true, childAge: 8)
        let quote = try JSONDecoder().decode(RegistrationQuote.self, from: JSONSerialization.data(withJSONObject: registrationQuoteFixture()))
        let intent = try RegistrationCreateIntent(selection: selection, quote: quote, realName: "林夏", phone: "13800000000",
                                                  participateDate: "2026-12-06", requestID: "app-k60-create-1")
        let reply: [String: Any] = [
            "registrationId": 9001, "registrationNo": "R20261129000901", "payableAmount": "25.00",
            "payParams": ["appId": "wxSynthetic01", "prepayId": "wx-prepay-k60", "packageValue": "Sign=WXPay"]
        ]
        t.reply = try registrationEnvelope(reply)
        let result = try await service.create(intent, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/create")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try registrationJSON(request)
        XCTAssertEqual(Set(body.keys), ["ownerType", "ownerId", "ticketId", "realName", "phone", "participateDate", "isUsePoint",
                                        "childAge", "quoteSign", "marketingSign", "payChannel", "requestId"])
        XCTAssertEqual(body["ownerType"] as? Int, 2)
        XCTAssertEqual(body["ownerId"] as? Int, 3201)
        XCTAssertEqual(body["ticketId"] as? Int, 77)
        XCTAssertEqual(body["realName"] as? String, "林夏")
        XCTAssertEqual(body["participateDate"] as? String, "2026-12-06")
        XCTAssertEqual(body["quoteSign"] as? String, "qs-k60-3201-77")
        XCTAssertEqual(body["marketingSign"] as? String, "mk-k60-1")
        XCTAssertEqual(body["payChannel"] as? String, "APP")
        XCTAssertEqual(body["requestId"] as? String, "app-k60-create-1")
        XCTAssertNil(body["waitlistOfferId"])
        XCTAssertEqual(result.registrationID, 9001)
        XCTAssertEqual(result.registrationNo, "R20261129000901")
        XCTAssertEqual(result.payableAmount, Decimal(25))
        XCTAssertTrue(result.hasPaymentParameters)
        XCTAssertEqual(result.payParams?["prepayId"], "wx-prepay-k60")
    }

    func testInfoIsMultipartPostWithIDOnlyAndDecodesLifecycleDetail() async throws {
        let t = RegistrationRecorder()
        let service = OrderLifecycleService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t)
        let row: [String: Any] = [
            "id": 9001, "memberId": 7, "ownerType": 2, "ownerId": 3201, "registrationNo": "R20261129000901",
            "registrationStatus": 2, "paymentStatus": 2, "verificationStatus": 0, "payableAmount": 25,
            "ticketName": "成人票", "purchaseKind": 1, "createTime": "2026-11-29 10:00:00", "paymentTime": "2026-11-29 10:01:30",
            "payExpireTime": "2026-11-29 10:15:00",
            "cmsActivity": ["name": "外滩夜行", "memberId": 88, "teamMode": 1, "teamMaxMembers": 4,
                            "startDate": "2026-12-06 09:00:00", "endDate": "2026-12-06 12:00:00"],
            "refundInfo": ["refundable": true, "reason": "活动开始前 24 小时可退", "deadline": "2026-12-05 18:00:00"],
            "paymentChannels": ["APP"], "currency": "cny"
        ]
        t.reply = try registrationEnvelope(row)
        let detail = try await service.detail(id: 9001, token: "test-token", expectedAccountID: 7)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/info")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
        XCTAssertEqual(detail.id, 9001)
        XCTAssertEqual(detail.memberID, 7)
        XCTAssertEqual(detail.registrationNumber, "R20261129000901")
        XCTAssertEqual(detail.registrationStatus, 2)
        XCTAssertEqual(detail.paymentStatus, 2)
        XCTAssertEqual(detail.verificationStatus, 0)
        XCTAssertEqual(detail.payableAmount, Decimal(25))
        XCTAssertEqual(detail.ticketName, "成人票")
        XCTAssertEqual(detail.purchaseKind, "GUIDED_TICKET")
        XCTAssertEqual(detail.paymentTime, "2026-11-29 10:01:30")
        XCTAssertEqual(detail.title, "外滩夜行")
        XCTAssertEqual(detail.ownerMemberID, 88)
        XCTAssertEqual(detail.teamMode, 1)
        XCTAssertEqual(detail.teamMaxMembers, 4)
        XCTAssertEqual(detail.ownerStartDate, "2026-12-06 09:00:00")
        XCTAssertEqual(detail.refundable, true)
        XCTAssertEqual(detail.refundReason, "活动开始前 24 小时可退")
        XCTAssertEqual(detail.refundDeadline, "2026-12-05 18:00:00")
        XCTAssertNil(detail.refundApplication)
        XCTAssertEqual(detail.paymentChannels ?? [], ["APP"])
        XCTAssertEqual(detail.currency, "CNY")
    }

    func testListIsMultipartPostWithPagingOwnerTypeStatusAndDecodesHistoryRows() async throws {
        let t = RegistrationRecorder()
        let service = ProfileService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t)
        let activityRow: [String: Any] = [
            "id": 9001, "memberId": 7, "ownerType": 2, "ownerId": 3201, "registrationNo": "R20261129000901",
            "registrationStatus": 2, "paymentStatus": 2, "verificationStatus": 0, "payableAmount": 25,
            "wechatPaymentAmount": 24, "pointUsed": 100, "pointDeductAmount": 1, "ticketName": "成人票",
            "createTime": "2026-11-29 10:00:00",
            "cmsActivity": ["name": "外滩夜行", "startDate": "2026-12-06 09:00:00", "addressName": "外白渡桥",
                            "imgUrl": "https://cdn.registration.test/a.jpg", "clubId": 501, "clubName": "城市漫步社",
                            "clubLeaderMemberId": 88]
        ]
        let topicRow: [String: Any] = [
            "id": 9002, "memberId": 7, "ownerType": 1, "ownerId": 990014, "registrationStatus": 1, "paymentStatus": 1,
            "verificationStatus": 0, "payableAmount": 19,
            "cmsTopic": ["name": "武康路自由探索", "productType": 2, "imgArr": ["https://cdn.registration.test/t.jpg"], "memberId": 66]
        ]
        t.reply = try registrationEnvelope(["rows": [activityRow, topicRow], "total": 12])
        let page = try await service.orderHistory(token: "test-token", pageNum: 2, pageSize: 10, expectedAccountID: 7)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["owner_type", "pageNum", "pageSize", "status"])
        XCTAssertEqual(registrationFormValue(request, "owner_type"), "3")
        XCTAssertEqual(registrationFormValue(request, "pageNum"), "2")
        XCTAssertEqual(registrationFormValue(request, "pageSize"), "10")
        XCTAssertEqual(registrationFormValue(request, "status"), "0")
        XCTAssertEqual(page.total, 12)
        XCTAssertFalse(page.hasMore)
        XCTAssertEqual(page.rows.map(\.id), [9001, 9002])
        let first = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(first.title, "外滩夜行")
        XCTAssertEqual(first.sourceMode, .cityOrienteering)
        XCTAssertEqual(first.startDate, "2026-12-06 09:00:00")
        XCTAssertEqual(first.addressName, "外白渡桥")
        XCTAssertEqual(first.coverURL, "https://cdn.registration.test/a.jpg")
        XCTAssertEqual(first.club?.id, 501)
        XCTAssertEqual(first.club?.name, "城市漫步社")
        XCTAssertEqual(first.ticketName, "成人票")
        XCTAssertEqual(first.pointUsed, 100)
        XCTAssertEqual(first.actualPaidAmount, Decimal(24))
        XCTAssertNil(first.pendingPayAmount)
        let second = try XCTUnwrap(page.rows.last)
        XCTAssertEqual(second.title, "武康路自由探索")
        XCTAssertEqual(second.sourceMode, .freeExplore)
        XCTAssertEqual(second.coverURL, "https://cdn.registration.test/t.jpg")
        XCTAssertEqual(second.merchantOwnerMemberID, 66)
        XCTAssertEqual(second.pendingPayAmount, Decimal(19))
    }

    func testOriginalEventIsMultipartPostWithIDOnlyAfterInfoAndMapsTheOrderAuditRow() async throws {
        let t = RegistrationRouteRecorder()
        let service = ProfileService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t)
        t.replies["/api/registration/info"] = try registrationEnvelope(["id": 9001, "memberId": 7])
        let row: [String: Any] = ["requestId": "req-k60-9001", "targetType": "ORDER", "targetId": 9001, "action": "CREATE",
                                  "afterJson": "UNKNOWN"]
        t.replies["/api/registration/original-event"] = try registrationEnvelope(row)
        var host = ProfileOrderEventHost()
        let opened = await host.open(9001, service: service, token: "test-token")
        XCTAssertEqual(opened, 9001)
        XCTAssertEqual(host.calls.map(\.path), ["api/registration/info", "api/registration/original-event"])
        XCTAssertEqual(t.requests.count, 2)
        let request = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/original-event")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
    }

    func testMyJoinedIsBodylessPostAndDecodesParticipationRows() async throws {
        let t = RegistrationRecorder()
        let service = PlayerJourneyService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t, readsEnabled: true)
        let rows: [[String: Any]] = [
            ["id": 9001, "memberId": 7, "ownerType": 2, "ownerId": 3201, "registrationStatus": 2, "paymentStatus": 2,
             "verificationStatus": 1, "purchaseKind": 1,
             "cmsActivity": ["id": 3201, "name": "外滩夜行", "addressName": "外白渡桥", "imgUrl": "https://cdn.registration.test/a.jpg",
                             "startDate": "2026-12-06 09:00:00"]],
            ["id": 9002, "memberId": 7, "ownerType": 1, "ownerId": 990014, "registrationStatus": 2, "paymentStatus": 2,
             "verificationStatus": 0, "purchaseKind": 3,
             "cmsTopic": ["id": 990014, "name": "武康路自由探索", "address": "武康路", "imgUrl": "https://cdn.registration.test/t.jpg",
                          "productType": 2]]
        ]
        t.reply = try registrationEnvelope(rows)
        let records = try await service.participations(token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/my-joined")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(records.map(\.id), [9001, 9002])
        let activity = try XCTUnwrap(records.first)
        XCTAssertEqual(activity.name, "外滩夜行")
        XCTAssertEqual(activity.address, "外白渡桥")
        XCTAssertEqual(activity.cover, "https://cdn.registration.test/a.jpg")
        XCTAssertFalse(activity.isTopic)
        XCTAssertEqual(activity.sourceID, 3201)
        XCTAssertEqual(activity.order.verificationStatus, 1)
        let topic = try XCTUnwrap(records.last)
        XCTAssertEqual(topic.name, "武康路自由探索")
        XCTAssertEqual(topic.address, "武康路")
        XCTAssertTrue(topic.isTopic)
        XCTAssertTrue(topic.isFreeExplore)
        XCTAssertEqual(topic.sourceID, 990014)
        XCTAssertEqual(topic.order.purchaseKind, "EXPLORE_PASS")
        XCTAssertEqual(topic.playEntry?.registrationID, 9002)
    }

    func testJoinInfoIsURLEncodedPostWithMemberIDAndDecodesTheJoin() async throws {
        let t = RegistrationRecorder()
        let service = PlayerGapService(baseURL: registrationBase, accountID: 7, token: { "test-token" }, transport: t)
        t.reply = try registrationEnvelope(["id": 9001, "title": "外滩夜行"])
        let info = await service.joinInfo(memberID: 7)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/join_info")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(registrationURLEncoded(request), ["member_id": "7"])
        XCTAssertEqual(info?.id, 9001)
        XCTAssertEqual(info?.hasJoin, true)
        XCTAssertEqual(info?.title, "外滩夜行")
        t.reply = Data(#"{"code":200,"msg":"ok","data":null}"#.utf8)
        let none = await service.joinInfo(memberID: 7)
        XCTAssertEqual(none?.id, 0)
        XCTAssertEqual(none?.hasJoin, false)
    }

    func testCountByDateIsMultipartPostWithOwnerTypeAndOwnerIDAndDecodesDailyCounts() async throws {
        let t = RegistrationRecorder()
        let path = "api/registration/count_by_date"
        let approval = try OperationEndpointApproval(baseURL: registrationBase, namespace: "k60-registration", accountID: 7, paths: [path])
        let service = ClubGovernanceService(configuration: try APIConfiguration(baseURL: registrationBase), transport: t,
                                            participationTrendApproval: { _, _ in approval })
        let session = try ClubGovernanceSession(accountID: 7, epoch: 1, token: "test-token", storageNamespace: "k60-registration")
        let rows: [[String: Any]] = [["participateDate": "2026-11-27", "totalCount": 3],
                                     ["participateDate": "2026-11-28", "totalCount": "5"]]
        t.reply = try registrationEnvelope(rows)
        let trend = try await service.readParticipationTrend(topicID: 990014, session: session, check: {})
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/count_by_date")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["owner_id", "owner_type"])
        XCTAssertEqual(registrationFormValue(request, "owner_type"), "1")
        XCTAssertEqual(registrationFormValue(request, "owner_id"), "990014")
        XCTAssertEqual(trend.topicID, 990014)
        XCTAssertEqual(trend.rows.map(\.date), ["2026-11-27", "2026-11-28"])
        XCTAssertEqual(trend.rows.map(\.count), [3, 5])
    }

    func testCancelIsMultipartPostWithIDOnlyForAPendingOrderRequestShape() throws {
        let detail = try registrationLifecycleDetail(registrationStatus: 1, paymentStatus: 1, refundable: false)
        let review = OrderLifecycleReview(id: UUID(), accountID: 7, scope: UUID(), detail: detail, action: .cancel,
                                          expiresAt: Date().addingTimeInterval(600), localAttemptID: UUID())
        let request = try OrderLifecycleRequestContract.cancellation(review: review, baseURL: registrationBase, token: "test-token")
        XCTAssertEqual(OrderLifecycleAction.cancel.sourcePath, "api/registration/cancel")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/cancel")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
        let paid = try registrationLifecycleDetail(registrationStatus: 2, paymentStatus: 2, refundable: true)
        let wrong = OrderLifecycleReview(id: UUID(), accountID: 7, scope: UUID(), detail: paid, action: .cancel,
                                         expiresAt: Date().addingTimeInterval(600), localAttemptID: UUID())
        XCTAssertThrowsError(try OrderLifecycleRequestContract.cancellation(review: wrong, baseURL: registrationBase, token: "test-token"))
    }

    func testCancelRefundIsMultipartPostWithIDOnlyForAPaidRefundableOrderRequestShape() throws {
        let detail = try registrationLifecycleDetail(registrationStatus: 2, paymentStatus: 2, refundable: true)
        let review = OrderLifecycleReview(id: UUID(), accountID: 7, scope: UUID(), detail: detail, action: .refund,
                                          expiresAt: Date().addingTimeInterval(600), localAttemptID: UUID())
        let request = try OrderLifecycleRequestContract.cancellation(review: review, baseURL: registrationBase, token: "test-token")
        XCTAssertEqual(OrderLifecycleAction.refund.sourcePath, "api/registration/cancel-refund")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/cancel-refund")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
        let closed = try registrationLifecycleDetail(registrationStatus: 2, paymentStatus: 2, refundable: false)
        let wrong = OrderLifecycleReview(id: UUID(), accountID: 7, scope: UUID(), detail: closed, action: .refund,
                                         expiresAt: Date().addingTimeInterval(600), localAttemptID: UUID())
        XCTAssertThrowsError(try OrderLifecycleRequestContract.cancellation(review: wrong, baseURL: registrationBase, token: "test-token"))
    }

    func testPayAppParametersIsMultipartPostWithIDOnlyRequestShape() throws {
        let request = try OrderLifecycleRequestContract.paymentParameters(registrationID: 9001, baseURL: registrationBase, token: "test-token")
        XCTAssertEqual(OrderLifecycleAction.payment.sourcePath, "api/registration/pay/app")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/pay/app")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
        XCTAssertThrowsError(try OrderLifecycleRequestContract.paymentParameters(registrationID: 0, baseURL: registrationBase, token: "test-token"))
    }

    func testStandardPayIsMultipartPostWithIDOnlyAndRefusedWhilePaymentIsOffRequestShape() throws {
        let configuration = try APIConfiguration(baseURL: registrationBase)
        let previous = ReleaseMoneyWriteSwitch.testDerivation
        defer { ReleaseMoneyWriteSwitch.testDerivation = previous }
        ReleaseMoneyWriteSwitch.testDerivation = { _ in false }
        XCTAssertThrowsError(try RegistrationPayService.makeRequest(configuration: configuration, token: "test-token",
                                                                    registrationID: 9001, channel: .standard))
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let request = try RegistrationPayService.makeRequest(configuration: configuration, token: "test-token",
                                                             registrationID: 9001, channel: .standard)
        XCTAssertEqual(RegistrationPayChannel.standard.routePath, "/api/registration/pay")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/pay")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
        let reply = Data(#"{"code":200,"msg":"ok","data":{"registrationId":9001,"registrationNo":"R20261129000901","paymentStatus":1,"registrationStatus":1,"payableAmount":"25.00"}}"#.utf8)
        guard case .paidOrParametersReceived(let response) = RegistrationPayService.decode(reply, status: 200, registrationID: 9001) else {
            return XCTFail("expected a decoded pay reply")
        }
        XCTAssertEqual(response.registrationID, 9001)
        XCTAssertEqual(response.registrationNo, "R20261129000901")
        XCTAssertEqual(response.paymentStatus, 1)
        XCTAssertEqual(response.registrationStatus, 1)
        XCTAssertEqual(response.payableAmount, Decimal(25))
        XCTAssertFalse(response.hasPaymentParameters)
    }

    func testPaymentReadinessIsJSONPostWithEmptyObjectAndDecodesReadyAndSentence() async throws {
        let t = RegistrationRecorder()
        t.reply = try registrationEnvelope(["ready": true, "message": "支付服务可用"])
        let readiness = try await RegistrationPaymentReadiness.read(configuration: try APIConfiguration(baseURL: registrationBase),
                                                                    transport: t, token: "test-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/payment-readiness")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertTrue(readiness.ready)
        XCTAssertEqual(readiness.message, "支付服务可用")
        let closed = RegistrationPaymentReadiness.decode(Data(#"{"code":200,"data":{"ready":false,"message":"支付服务暂不可用"}}"#.utf8), status: 200)
        XCTAssertFalse(closed.ready)
        XCTAssertEqual(closed.message, "支付服务暂不可用")
    }

    func testCancelByOwnerIsMultipartPostWithIDOnlyAndNeverDispatchesWithoutOfflineTransport() async throws {
        let service = ClubOwnerRefundService(configuration: try APIConfiguration(baseURL: registrationBase))
        let request = try service.request(registrationID: 9001, token: "test-token")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/cancel-by-owner")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(registrationFormNames(request), ["id"])
        XCTAssertEqual(registrationFormValue(request, "id"), "9001")
        XCTAssertFalse(service.canDispatchOffline)
        do {
            _ = try await service.cancel(registrationID: 9001, token: "test-token", check: {})
            XCTFail("production composition has no owner-refund dispatch")
        } catch {
            XCTAssertEqual(error as? ClubOwnerRefundFailure, .disabled)
        }
    }

    func testScanGroupMemberTicketIsURLEncodedPostWithCodeAndActivityIDAndKeepsTheEnvelope() async throws {
        let t = RegistrationRecorder()
        let service = PlayerGapService(baseURL: registrationBase, accountID: 7, token: { "test-token" }, transport: t)
        t.reply = try JSONSerialization.data(withJSONObject: ["code": 200, "msg": "验票成功",
                                                              "data": ["memberName": "林夏", "seatNo": 2]])
        let result = await service.scanGroupMemberTicket(code: "TK-k60-0001", activityID: 3201)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/registration/scan_group_member_ticket")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(registrationURLEncoded(request), ["code": "TK-k60-0001", "activityId": "3201"])
        let outcome = try XCTUnwrap(result)
        XCTAssertEqual(outcome.status, 200)
        XCTAssertEqual(outcome.envelope?["msg"].text, "验票成功")
        XCTAssertEqual(outcome.envelope?["data"]["memberName"].text, "林夏")
        XCTAssertEqual(outcome.envelope?["data"]["seatNo"].tolerantInteger, 2)
    }

    func testXPayConfirmIsAPinnedConstantWithNoPlayerSender() {
        XCTAssertEqual(PlayerContentMPContract.xpayConfirmPath, "api/registration/xpay/confirm")
    }
}
