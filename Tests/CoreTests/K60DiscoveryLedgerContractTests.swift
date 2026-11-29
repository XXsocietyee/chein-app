import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins, slice 6 (receipt `docs/release/receipts/k60-contracts-r3.md`): home discovery reads
/// (`api/common/banner`, `api/category/list`, `api/common/dict`), the play-guide articles
/// (`api/common/infomation_list`, `api/common/infomation_detail`), the APNs token upload shape
/// (`api/device/push-token`), the identity badge wall (`api/badge/wall-v2`), the points ledger and cart reads
/// (`api/balance/list`, `api/cart/list`, `api/cart/settlement`) and the own-comment delete (`api/comment/delete`).
/// Each test drives the real Core service through a recording transport.
private final class K60DiscoveryLedgerRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [String: String] = [:]
    var fallback = #"{"code":200,"msg":"ok","data":null}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let path = request.url?.path ?? ""
        let key = replies.keys.first { path.hasSuffix($0) }
        return (Data((key.flatMap { replies[$0] } ?? fallback).utf8), 200)
    }
}

@MainActor final class K60DiscoveryLedgerContractTests: XCTestCase {
    private let base = URL(string: "https://discovery.example.test/prod-api/")!
    private let ledgerToken = "k60-discovery-ledger-token"

    private func configuration() throws -> APIConfiguration { try APIConfiguration(baseURL: base) }

    private func onlyRequest(_ recorder: K60DiscoveryLedgerRecorder) throws -> URLRequest {
        XCTAssertEqual(recorder.requests.count, 1)
        return try XCTUnwrap(recorder.requests.first)
    }

    /// Field names of a multipart/form-data body built by `AuthRequestBuilder.makeFormRequest`.
    private func formNames(_ request: URLRequest) throws -> Set<String> {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        let regex = try NSRegularExpression(pattern: "name=\"([A-Za-z0-9_]+)\"")
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return Set(regex.matches(in: text, range: range).compactMap { match in
            Range(match.range(at: 1), in: text).map { String(text[$0]) }
        })
    }

    private func formHas(_ request: URLRequest, _ field: String, _ value: String) throws -> Bool {
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        return text.contains("name=\"\(field)\"\r\n\r\n\(value)\r\n")
    }

    private func assertMultipartPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/" + path)
        XCTAssertNil(request.url?.query)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
    }

    // MARK: api/common/banner

    func testBannerIsPostFormWithShowTypeAndLinkTypeAndDecodesLinkTargets() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":[{"id":11,"picUrl":"https://cdn.example.test/b11.jpg","linkType":3,"dataId":"501","contents":"西湖夜走"},{"id":12,"picUrl":"https://cdn.example.test/b12.jpg","linkType":4,"dataId":"77"},{"id":13,"linkType":1,"dataId":"https://h5.example.test"}]}"#
        let service = DiscoveryService(configuration: try configuration(), transport: recorder, coalescesReads: false)
        let banners = try await service.banners(token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/common/banner")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertEqual(try formNames(request), ["showType", "linkType"])
        XCTAssertTrue(try formHas(request, "showType", "1"))
        XCTAssertTrue(try formHas(request, "linkType", "0"))
        XCTAssertEqual(banners.map(\.id), [11, 12, 13])
        let first = try XCTUnwrap(banners.first)
        XCTAssertEqual(first.picUrl, "https://cdn.example.test/b11.jpg")
        XCTAssertEqual(first.contents, "西湖夜走")
        XCTAssertEqual(first.destination, .activity(501))
        XCTAssertEqual(banners[1].destination, .topic(77))
        XCTAssertNil(banners[2].destination)
    }

    // MARK: api/category/list

    func testCategoryListIsPostFormWithParentIDAndOptionalTypeAndDecodesNames() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":[{"id":5,"categoryName":"城市漫游","type":2,"icon":"https://cdn.example.test/c5.png"},{"id":6,"name":"解谜"}]}"#
        let service = DiscoveryService(configuration: try configuration(), transport: recorder, coalescesReads: false)
        let categories = try await service.categories(type: 2, token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/category/list")
        XCTAssertEqual(try formNames(request), ["parentid", "type"])
        XCTAssertTrue(try formHas(request, "parentid", "0"))
        XCTAssertTrue(try formHas(request, "type", "2"))
        XCTAssertEqual(categories.map(\.id), [5, 6])
        XCTAssertEqual(categories.map(\.name), ["城市漫游", "解谜"])
        XCTAssertEqual(categories.first?.type, 2)
        XCTAssertEqual(categories.first?.icon, "https://cdn.example.test/c5.png")
        XCTAssertNil(categories.last?.type)

        let rootOnly = K60DiscoveryLedgerRecorder()
        rootOnly.fallback = #"{"code":200,"msg":"ok","data":[]}"#
        let roots = try await DiscoveryService(configuration: try configuration(), transport: rootOnly, coalescesReads: false).categories(token: ledgerToken)
        let rootRequest = try onlyRequest(rootOnly)
        XCTAssertEqual(try formNames(rootRequest), ["parentid"])
        XCTAssertTrue(roots.isEmpty)
    }

    // MARK: api/common/dict

    func testDictIsPostFormWithDictTypeAndKeepsServerValueLabelOrder() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":"200","msg":"ok","data":[{"dictValue":"30","dictLabel":"30 分钟"},{"dictValue":"90","dictLabel":"1.5 小时"},{"dictValue":"half-day","dictLabel":"半天"}]}"#
        let service = DiscoveryService(configuration: try configuration(), transport: recorder, coalescesReads: false)
        let options = try await service.templateMetadataDictionary(kind: .duration, token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/common/dict")
        XCTAssertEqual(try formNames(request), ["dictType"])
        XCTAssertTrue(try formHas(request, "dictType", "app_template_duration"))
        XCTAssertEqual(TemplateMetadataKind.players.rawValue, "app_template_players")
        XCTAssertEqual(options.map(\.value), ["30", "90", "half-day"])
        XCTAssertEqual(options.map(\.label), ["30 分钟", "1.5 小时", "半天"])
        XCTAssertEqual(options.first?.losslessDurationMinutes, 30)
        XCTAssertNil(options.last?.losslessDurationMinutes)
    }

    // MARK: api/common/infomation_list

    func testInformationListIsPostFormWithFirstPageOfTenAndDropsUnusableRows() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"rows":[{"id":31,"title":"自由探索怎么玩","subtitle":"不用路线,走到哪算哪","contents":"<p>打开漫游……</p>","createTime":"2026-11-01 09:00:00"},{"id":32,"title":"空白条目","contents":""}],"total":2}}"#
        let service = SocialAccountService(configuration: try configuration(), transport: recorder)
        let rows = try await service.informationList(token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/common/infomation_list")
        XCTAssertEqual(try formNames(request), ["pageNum", "pageSize"])
        XCTAssertTrue(try formHas(request, "pageNum", "1"))
        XCTAssertTrue(try formHas(request, "pageSize", "10"))
        XCTAssertEqual(rows.map(\.id), [31])
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.title, "自由探索怎么玩")
        XCTAssertEqual(row.summary, "不用路线,走到哪算哪")
        XCTAssertEqual(row.contents, "<p>打开漫游……</p>")
        XCTAssertEqual(row.createTime, "2026-11-01 09:00:00")
    }

    // MARK: api/common/infomation_detail

    func testInformationDetailIsPostFormWithIDAndDecodesMetaLineAndRemovedArticle() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"id":31,"title":"自由探索怎么玩","subtitle":"自由探索怎么玩","contents":"<p>正文</p>","createTime":"2026-11-01 09:00:00"}}"#
        let service = SocialAccountService(configuration: try configuration(), transport: recorder)
        let article = try await service.information(id: 31, token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/common/infomation_detail")
        XCTAssertEqual(try formNames(request), ["id"])
        XCTAssertTrue(try formHas(request, "id", "31"))
        XCTAssertEqual(article.id, 31)
        XCTAssertEqual(article.title, "自由探索怎么玩")
        XCTAssertNil(article.summary)
        XCTAssertEqual(article.contents, "<p>正文</p>")
        XCTAssertEqual(article.createTime, "2026-11-01 09:00:00")
        XCTAssertFalse(article.isRemoved)

        let gone = K60DiscoveryLedgerRecorder()
        gone.fallback = #"{"code":200,"msg":"ok"}"#
        let removed = try await SocialAccountService(configuration: try configuration(), transport: gone).information(id: 32, token: ledgerToken)
        XCTAssertTrue(removed.isRemoved)
    }

    // MARK: api/device/push-token

    func testPushTokenUploadIsPostJSONWithSortedBundleEnvironmentTokenAndStaysGated() throws {
        let body = try XCTUnwrap(DevicePushTokenUploadRequest(token: Data(repeating: 0xab, count: 32), environment: DevicePushTokenUpload.sandbox, bundleId: "app.example.chein"))
        let request = try XCTUnwrap(DevicePushTokenUpload.urlRequest(for: body, configuration: try configuration(), sessionToken: ledgerToken))
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/device/push-token")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), ledgerToken)
        XCTAssertFalse(request.httpShouldHandleCookies)
        let hex = String(repeating: "ab", count: 32)
        let text = String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self)
        XCTAssertEqual(text, #"{"bundleId":"app.example.chein","environment":"SANDBOX","token":""# + hex + #""}"#)
        XCTAssertNil(DevicePushTokenUploadRequest(token: Data(repeating: 0xab, count: 16), environment: DevicePushTokenUpload.sandbox, bundleId: "app.example.chein"))
        XCTAssertNil(DevicePushTokenUploadRequest(token: Data(repeating: 0xab, count: 32), environment: "PRODUCTION_LABEL", bundleId: "app.example.chein"))
        XCTAssertNil(DevicePushTokenUpload.urlRequest(for: body, configuration: try configuration(), sessionToken: nil))
        let deliverable = DevicePushTokenUpload.deliverableRequest(for: body, configuration: try configuration(), sessionToken: ledgerToken)
        XCTAssertEqual(deliverable == nil, !DevicePushTokenUpload.compositionAdmitsUpload())
    }

    // MARK: api/badge/wall-v2

    func testBadgeWallIsPostJSONEmptyObjectAndDecodesIdentityCards() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.replies["api/badge/wall-v2"] = #"{"code":200,"msg":"ok","data":{"identity":[{"badgeCode":"NIGHT_WALKER","badgeName":"夜行者","nameEn":"Night Walker","statement":"走完 3 条夜路","iconUrl":"https://cdn.example.test/night.png","category":"explore","unlockHint":"完成 3 次夜间漫游","unlocked":1,"unlockTime":"2026-11-20 22:10:00"},{"badgeCode":"CLUB_HOST","badgeName":"主理人","unlocked":false}]}}"#
        recorder.replies["api/medal/wall"] = #"{"code":200,"msg":"ok","data":{"medals":[]}}"#
        let wall = try await ProfileService(configuration: try configuration(), transport: recorder).badgeWall(token: ledgerToken)
        XCTAssertEqual(recorder.requests.count, 2)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/badge/wall-v2")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self), "{}")
        XCTAssertEqual(recorder.requests.last?.url?.path, "/prod-api/api/medal/wall")
        XCTAssertEqual(wall.identities.count, 2)
        let first = try XCTUnwrap(wall.identities.first)
        XCTAssertEqual(first.badgeCode, "NIGHT_WALKER")
        XCTAssertEqual(first.badgeName, "夜行者")
        XCTAssertEqual(first.nameEn, "Night Walker")
        XCTAssertEqual(first.statement, "走完 3 条夜路")
        XCTAssertEqual(first.iconURL, "https://cdn.example.test/night.png")
        XCTAssertEqual(first.category, "explore")
        XCTAssertEqual(first.unlockHint, "完成 3 次夜间漫游")
        XCTAssertTrue(first.unlocked)
        XCTAssertEqual(first.unlockTime, "2026-11-20 22:10:00")
        XCTAssertFalse(wall.identities[1].unlocked)
        XCTAssertEqual(wall.identities[1].iconURL, "")
        XCTAssertFalse(wall.isPartial)
    }

    // MARK: api/balance/list

    func testBalanceListIsPostFormWithOnlyChangeTypeAndDecodesLedgerRows() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":[{"id":71,"changeBalance":"12.50","afterBalance":"112.50","changeType":1,"eventType":2,"eventId":9001,"changeReason":"活动分成","createTime":"2026-11-25 18:00:00","currency":"CNY"}]}"#
        let service = WalletCommerceService(configuration: try configuration(), transport: recorder)
        let page = try await service.ledger(.balance, changeType: 1, token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/balance/list")
        XCTAssertEqual(try formNames(request), ["change_type"])
        XCTAssertTrue(try formHas(request, "change_type", "1"))
        XCTAssertNil(page.total)
        let row = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(row.id, 71)
        XCTAssertEqual(row.changeBalance?.text, "12.5")
        XCTAssertEqual(row.afterBalance?.text, "112.5")
        XCTAssertEqual(row.changeType, 1)
        XCTAssertEqual(row.eventType, 2)
        XCTAssertEqual(row.eventId, 9001)
        XCTAssertEqual(row.changeReason, "活动分成")
        XCTAssertEqual(row.createTime, "2026-11-25 18:00:00")
        XCTAssertEqual(row.currency, "CNY")
        XCTAssertEqual(row.incomeDirection, .income)
        XCTAssertEqual(row.signedText(points: false, income: true), "+12.5")
    }

    // MARK: api/cart/list

    func testCartListIsPostFormWithoutFieldsAndDecodesCartRows() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"rows":[{"id":3,"productId":40,"skuId":401,"quantity":2,"productName":"城瘾徽章","skuName":"银色","price":"150"}],"total":1}}"#
        let service = WalletCommerceService(configuration: try configuration(), transport: recorder)
        let page = try await service.cart(token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/cart/list")
        XCTAssertEqual(try formNames(request), [])
        XCTAssertEqual(page.total, 1)
        let item = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(item.id, 3)
        XCTAssertEqual(item.productId, 40)
        XCTAssertEqual(item.skuId, 401)
        XCTAssertEqual(item.quantity, 2)
        XCTAssertEqual(item.productName, "城瘾徽章")
        XCTAssertEqual(item.skuName, "银色")
        XCTAssertEqual(item.price?.text, "150")
        XCTAssertEqual(item.subtotalPoints, Decimal(300))
    }

    // MARK: api/cart/settlement

    func testCartSettlementIsPostFormWithCommaCartIDsAndDecodesPreviewWithMaskedPhone() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"ok","data":{"cartType":1,"productAmount":"300","productQuantity":2,"productWeight":"0.2","deliveryFee":"0","taxFee":"0","totalAmount":"300.4","pointBalance":"500","productList":[{"id":3,"productId":40,"skuId":401,"quantity":2,"price":"150"}],"address":{"id":8,"name":"不应保留","mobilePhone":"13800001234","address":"不应保留"}}}"#
        let service = WalletCommerceService(configuration: try configuration(), transport: recorder)
        let preview = try await service.checkout(cartIDs: [3, 4], token: ledgerToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/cart/settlement")
        XCTAssertEqual(try formNames(request), ["cartids"])
        XCTAssertTrue(try formHas(request, "cartids", "3,4"))
        XCTAssertEqual(preview.cartType, 1)
        XCTAssertEqual(preview.productAmount?.text, "300")
        XCTAssertEqual(preview.productQuantity, 2)
        XCTAssertEqual(preview.totalAmount?.text, "300.4")
        XCTAssertEqual(preview.requiredPoints, Decimal(301))
        XCTAssertEqual(preview.hasEnoughPoints, true)
        XCTAssertEqual(preview.productList?.count, 1)
        XCTAssertEqual(preview.address?.id, 8)
        XCTAssertEqual(preview.address?.maskedPhone, "•••• 1234")
    }

    // MARK: api/comment/delete

    func testCommentDeleteIsPostURLEncodedWithIDOnly() async throws {
        let recorder = K60DiscoveryLedgerRecorder()
        recorder.fallback = #"{"code":200,"msg":"删除成功","data":null}"#
        let token = ledgerToken
        let gap = PlayRoamGapService(baseURL: base, token: { token }, transport: recorder)
        let reply = await gap.deleteComment(id: 8801)
        let request = try onlyRequest(recorder)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/comment/delete")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), token)
        XCTAssertEqual(String(decoding: try XCTUnwrap(request.httpBody), as: UTF8.self), "id=8801")
        guard case .ok(_, let message) = reply else { return XCTFail("expected ok, got \(reply)") }
        XCTAssertEqual(message, "删除成功")
    }
}
