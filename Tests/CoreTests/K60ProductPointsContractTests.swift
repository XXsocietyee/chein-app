import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/product/{list,info}` and `api/points/{list,result_list}`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`). All four are reads sent by `WalletCommerceService`
/// (App: `WalletCommerceViews` product list/detail and points rules, `WalletLedgerView(kind: .assetPoints)`).
/// Points reads go through `PassMarketPointsReadTransport` like `PassMarketPointsDestination`.
/// MP `subpackageMember/points-history` rows show `reason, timeText, deltaText, afterText`
/// (`changeReason, createTime, changePoints, afterPoints`). No cart, settlement or purchase path is driven.
/// `MemberRound2Service.fetchPointsList` is a second `api/points/list` sender with no App call site; its shape is pinned too.
@MainActor final class K60ProductPointsContractTests: XCTestCase {
    private final class K60ProductPointsRecorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var replies: [Data] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (replies.isEmpty ? Data("{\"code\":200}".utf8) : replies.removeFirst(), 200)
        }
    }

    private let k60ProductPointsBase = URL(string: "https://wallet-k60.test")!
    private let k60ProductPointsToken = "k60-wallet-token"

    private func k60ProductPointsService(_ transport: any HTTPTransport) throws -> WalletCommerceService {
        WalletCommerceService(configuration: try APIConfiguration(baseURL: k60ProductPointsBase), transport: transport)
    }

    private func k60ProductPointsFormFields(_ request: URLRequest) -> [String: String] {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [:] }
        var fields: [String: String] = [:]
        for chunk in text.components(separatedBy: "Content-Disposition: form-data; name=\"").dropFirst() {
            let pair = chunk.components(separatedBy: "\"\r\n\r\n")
            guard pair.count == 2, let value = pair[1].components(separatedBy: "\r\n").first else { continue }
            fields[pair[0]] = value
        }
        return fields
    }

    private func k60ProductPointsAssertMultipartPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), k60ProductPointsToken)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="), contentType)
    }

    // MARK: api/product/list

    func testProductListIsMultipartPostWithSortTypeKeywordAndDecodesTable() async throws {
        let recorder = K60ProductPointsRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"data":{"rows":[
          {"id":10,"productName":"Lake postcard","price":"8","originalPrice":12,"stock":5,"unit":"pcs","pic":"https://cdn.wallet-k60.test/p10.png"},
          {"id":11,"productName":"Badge","price":3,"stock":null}
        ],"total":"2"}}
        """#.utf8)]
        let service = try k60ProductPointsService(recorder)
        let page = try await service.products(sortType: 2, keyword: "lake", token: k60ProductPointsToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ProductPointsAssertMultipartPost(request, path: "/api/product/list")
        XCTAssertEqual(k60ProductPointsFormFields(request), ["sort_type": "2", "keyword": "lake"])
        XCTAssertEqual(page.total, 2)
        XCTAssertNil(page.page)
        XCTAssertEqual(page.rows.map(\.id), [10, 11])
        let first = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(first.productName, "Lake postcard")
        XCTAssertEqual(first.price?.value, Decimal(8))
        XCTAssertEqual(first.originalPrice?.value, Decimal(12))
        XCTAssertEqual(first.stock, 5)
        XCTAssertEqual(first.unit, "pcs")
        XCTAssertEqual(first.pic, "https://cdn.wallet-k60.test/p10.png")
        XCTAssertNil(page.rows.last?.stock)
    }

    func testProductListDefaultSendsOnlySortType() async throws {
        let recorder = K60ProductPointsRecorder()
        recorder.replies = [Data(#"{"code":200,"data":{"rows":[],"total":0}}"#.utf8)]
        let service = try k60ProductPointsService(recorder)
        let page = try await service.products(token: k60ProductPointsToken)
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(k60ProductPointsFormFields(request), ["sort_type": "0"])
        XCTAssertTrue(page.rows.isEmpty)
        XCTAssertEqual(page.total, 0)
    }

    // MARK: api/product/info

    func testProductInfoIsMultipartPostWithIDAndDecodesSkuList() async throws {
        let recorder = K60ProductPointsRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"data":{"id":10,"productName":"Lake postcard","price":8,"originalPrice":"12.5","stock":5,"unit":"pcs",
          "pic":"https://cdn.wallet-k60.test/p10.png","albumPics":"https://cdn.wallet-k60.test/a1.png,https://cdn.wallet-k60.test/a2.png",
          "detailHtml":"<p>Printed on recycled card</p>",
          "skuList":[{"id":21,"skuName":"Blue","price":"8","stock":3},{"id":22,"skuName":"Green","price":9,"stock":null}]}}
        """#.utf8)]
        let service = try k60ProductPointsService(recorder)
        let product = try await service.product(id: 10, token: k60ProductPointsToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ProductPointsAssertMultipartPost(request, path: "/api/product/info")
        XCTAssertEqual(k60ProductPointsFormFields(request), ["id": "10"])
        XCTAssertEqual(product.id, 10)
        XCTAssertEqual(product.productName, "Lake postcard")
        XCTAssertEqual(product.price?.value, Decimal(8))
        XCTAssertEqual(product.originalPrice?.text, "12.5")
        XCTAssertEqual(product.albumPics, "https://cdn.wallet-k60.test/a1.png,https://cdn.wallet-k60.test/a2.png")
        XCTAssertEqual(product.detailHtml, "<p>Printed on recycled card</p>")
        let skus = try XCTUnwrap(product.skuList)
        XCTAssertEqual(skus.map(\.id), [21, 22])
        XCTAssertEqual(skus.map { $0.skuName ?? "" }, ["Blue", "Green"])
        XCTAssertEqual(skus.first?.stock, 3)
        XCTAssertEqual(skus.last?.price?.value, Decimal(9))
        XCTAssertNil(skus.last?.stock)
    }

    // MARK: api/points/list

    func testPointsListIsEmptyMultipartPostAndDecodesBareLedgerRows() async throws {
        let recorder = K60ProductPointsRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"data":[
          {"id":3,"currentPoints":47,"changePoints":7,"afterPoints":40,"changeType":2,"eventType":3,"eventId":901,"changeReason":"Signup points use","createTime":"2026-11-20 10:00:00"},
          {"id":4,"changePoints":"5","afterPoints":"45","changeType":1,"changeReason":"Check-in reward","createTime":"2026-11-21 09:30:00"}
        ]}
        """#.utf8)]
        let service = try k60ProductPointsService(PassMarketPointsReadTransport(underlying: recorder))
        let page = try await service.ledger(.assetPoints, token: k60ProductPointsToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ProductPointsAssertMultipartPost(request, path: "/api/points/list")
        XCTAssertTrue(k60ProductPointsFormFields(request).isEmpty)
        XCTAssertTrue(PassMarketPointsReads.isAllowedRead(request))
        XCTAssertNil(page.total)
        XCTAssertNil(page.page)
        XCTAssertNil(page.pageSize)
        XCTAssertEqual(page.rows.map(\.id), [3, 4])
        let first = try XCTUnwrap(page.rows.first)
        XCTAssertEqual(first.currentPoints?.value, Decimal(47))
        XCTAssertEqual(first.changePoints?.value, Decimal(7))
        XCTAssertEqual(first.afterPoints?.value, Decimal(40))
        XCTAssertEqual(first.changeType, 2)
        XCTAssertEqual(first.eventType, 3)
        XCTAssertEqual(first.eventId, 901)
        XCTAssertEqual(first.changeReason, "Signup points use")
        XCTAssertEqual(first.createTime, "2026-11-20 10:00:00")
        XCTAssertEqual(first.signedText(points: true, income: false), "−7")
        let last = try XCTUnwrap(page.rows.last)
        XCTAssertNil(last.currentPoints)
        XCTAssertEqual(last.signedText(points: true, income: false), "+5")
        XCTAssertEqual(last.afterPoints?.text, "45")
    }

    func testMemberRoundTwoPointsListIsEmptyURLEncodedPost() async throws {
        let recorder = K60ProductPointsRecorder()
        recorder.replies = [Data(#"{"code":200,"data":[]}"#.utf8)]
        let service = MemberRound2Service(baseURL: k60ProductPointsBase, token: { "k60-wallet-token" }, transport: recorder)
        let reply = await service.fetchPointsList()
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/points/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")
        XCTAssertEqual(request.httpBody?.count ?? 0, 0)
        guard case .ok = reply else { return XCTFail("Expected ok, got \(reply)") }
    }

    // MARK: api/points/result_list

    func testPointsResultListIsEmptyMultipartPostAndDecodesListedRules() async throws {
        let recorder = K60ProductPointsRecorder()
        recorder.replies = [Data(#"""
        {"code":200,"data":[
          {"id":50,"status":1,"eventType":1,"title":"Publish a topic","description":"Each approved topic","value":"5","pointsNum":2,"delFlag":"0"},
          {"id":51,"status":1,"eventType":14,"title":"Spend on signup","value":1},
          {"id":52,"status":1,"eventType":2,"title":"Deleted rule","delFlag":"2"},
          {"id":53,"status":0,"eventType":5,"title":"Disabled rule"}
        ]}
        """#.utf8)]
        let service = try k60ProductPointsService(PassMarketPointsReadTransport(underlying: recorder))
        let rows = try await service.pointsTasks(token: k60ProductPointsToken)
        let request = try XCTUnwrap(recorder.requests.first)
        k60ProductPointsAssertMultipartPost(request, path: "/api/points/result_list")
        XCTAssertTrue(k60ProductPointsFormFields(request).isEmpty)
        XCTAssertEqual(rows.map(\.id), [50, 51])
        let first = try XCTUnwrap(rows.first)
        XCTAssertEqual(first.eventType, 1)
        XCTAssertEqual(first.title, "Publish a topic")
        XCTAssertEqual(first.description, "Each approved topic")
        XCTAssertEqual(first.value?.value, Decimal(5))
        XCTAssertEqual(first.pointsNum, 2)
        XCTAssertEqual(first.status, 1)
        XCTAssertEqual(first.delFlag, 0)
        let rules = WalletPointsRules(rows)
        XCTAssertEqual(rules.earn.map(\.id), [50])
        XCTAssertEqual(rules.spend.map(\.id), [51])
    }
}
