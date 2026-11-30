import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`): cart mutations and the
/// points redemption (`api/cart/cart/add`, `api/cart/update`, `api/cart/delete`, `api/cart/order/settlement`).
/// MONEY routes: request shape only. Each test drives the real `WalletCommerceDormantAdapter` through a
/// recording transport, opening it only with the test's own `OperationEndpointApproval` + `enableReviewedWrites`
/// (the same way `WalletCommerceTests` does). No release switch is touched.
/// The cart reads (`api/cart/list`, `api/cart/settlement`) are pinned in `K60DiscoveryLedgerContractTests`.
private final class K60CartRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var reply = #"{"code":200,"msg":"操作成功","data":null}"#
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        return (Data(reply.utf8), 200)
    }
}

@MainActor final class K60CartContractTests: XCTestCase {
    private let base = URL(string: "https://cart.example.test/prod-api/")!
    private let cartToken = "k60-cart-token"

    private func configuration() throws -> APIConfiguration { try APIConfiguration(baseURL: base) }
    private func cartScope() -> WalletCommerceScope { WalletCommerceScope(namespace: "k60-cart", accountID: 42, epoch: UUID()) }

    private func adapter(_ recorder: K60CartRecorder, scope: WalletCommerceScope, path: String) throws -> WalletCommerceDormantAdapter {
        let config = try configuration()
        let approval = try OperationEndpointApproval(baseURL: config.baseURL, namespace: scope.namespace, accountID: scope.accountID, paths: [path])
        let journal = OperationDefaultsJournal(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        return WalletCommerceDormantAdapter(configuration: config, transport: recorder, journal: journal,
                                            approval: approval, enableReviewedWrites: true, currentScope: { scope })
    }

    private func onlyRequest(_ recorder: K60CartRecorder) throws -> URLRequest {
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
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), cartToken)
        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        XCTAssertTrue(contentType.hasPrefix("multipart/form-data; boundary="))
    }

    // MARK: api/cart/cart/add

    func testCartAddIsMultipartPostWithProductSkuQuantityAndIsBuyZero() async throws {
        let recorder = K60CartRecorder()
        let scope = cartScope()
        let sut = try adapter(recorder, scope: scope, path: "api/cart/cart/add")
        let review = try sut.review(.add(productID: 40, skuID: 401, quantity: 2))
        let reference = try await sut.execute(review, token: cartToken)
        XCTAssertNil(reference)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/cart/cart/add")
        XCTAssertEqual(try formNames(request), ["product_id", "sku_id", "quantity", "is_buy"])
        XCTAssertTrue(try formHas(request, "product_id", "40"))
        XCTAssertTrue(try formHas(request, "sku_id", "401"))
        XCTAssertTrue(try formHas(request, "quantity", "2"))
        XCTAssertTrue(try formHas(request, "is_buy", "0"))
    }

    /// `/api/cart/add` (no doubled segment) is only listed in the money switch; no native command sends it.
    func testLegacySingleSegmentCartAddHasNoNativeSender() {
        let commands: [WalletCommerceCommand] = [.add(productID: 1, skuID: 2, quantity: 1), .update(cartID: 1, skuID: 2, quantity: 1),
                                                 .delete(cartID: 1), .redeem(cartIDs: [1], remark: "", addressID: 2)]
        let paths: [String] = commands.map { $0.path }
        XCTAssertFalse(paths.contains("api/cart/add"))
        XCTAssertEqual(paths, ["api/cart/cart/add", "api/cart/update", "api/cart/delete", "api/cart/order/settlement"])
    }

    // MARK: api/cart/update

    func testCartUpdateIsMultipartPostWithCartSkuAndQuantity() async throws {
        let recorder = K60CartRecorder()
        let scope = cartScope()
        let sut = try adapter(recorder, scope: scope, path: "api/cart/update")
        let review = try sut.review(.update(cartID: 3, skuID: 402, quantity: 5))
        _ = try await sut.execute(review, token: cartToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/cart/update")
        XCTAssertEqual(try formNames(request), ["cart_id", "sku_id", "quantity"])
        XCTAssertTrue(try formHas(request, "cart_id", "3"))
        XCTAssertTrue(try formHas(request, "sku_id", "402"))
        XCTAssertTrue(try formHas(request, "quantity", "5"))
    }

    // MARK: api/cart/delete

    func testCartDeleteIsMultipartPostWithCartIDs() async throws {
        let recorder = K60CartRecorder()
        let scope = cartScope()
        let sut = try adapter(recorder, scope: scope, path: "api/cart/delete")
        let review = try sut.review(.delete(cartID: 7))
        _ = try await sut.execute(review, token: cartToken)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/cart/delete")
        XCTAssertEqual(try formNames(request), ["cartids"])
        XCTAssertTrue(try formHas(request, "cartids", "7"))
    }

    func testCartDeleteWithoutApprovalSendsNothing() async throws {
        let recorder = K60CartRecorder()
        let scope = cartScope()
        let journal = OperationDefaultsJournal(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let sut = WalletCommerceDormantAdapter(configuration: try configuration(), transport: recorder, journal: journal,
                                               currentScope: { scope })
        let review = try sut.review(.delete(cartID: 7))
        do {
            _ = try await sut.execute(review, token: cartToken)
            XCTFail("closed gate must not dispatch")
        } catch {
            XCTAssertEqual(error as? APIError, .notConfigured)
        }
        XCTAssertTrue(recorder.requests.isEmpty)
    }

    // MARK: api/cart/order/settlement

    func testOrderSettlementIsMultipartPostWithCartIDsRemarkAddressAndDecodesOrderReference() async throws {
        let recorder = K60CartRecorder()
        recorder.reply = #"{"code":200,"msg":"兑换成功","data":"9031"}"#
        let scope = cartScope()
        let sut = try adapter(recorder, scope: scope, path: "api/cart/order/settlement")
        let previewJSON = #"{"cartType":1,"productAmount":"300","deliveryFee":"0","taxFee":"0","totalAmount":"300","pointBalance":"500","productList":[{"id":3,"productId":40,"skuId":401,"quantity":2,"price":"100"},{"id":4,"productId":41,"skuId":411,"quantity":1,"price":"100"}],"address":{"id":8}}"#
        let preview = try JSONDecoder().decode(WalletCheckoutPreview.self, from: Data(previewJSON.utf8))
        let snapshot = WalletCheckoutSnapshot(scope: scope, cartIDs: [3, 4], preview: preview, created: Date())
        let review = try sut.review(.redeem(cartIDs: [3, 4], remark: "请周末送达", addressID: 8), snapshot: snapshot)
        let reference = try await sut.execute(review, token: cartToken)
        XCTAssertEqual(reference, 9031)
        let request = try onlyRequest(recorder)
        assertMultipartPost(request, path: "api/cart/order/settlement")
        XCTAssertEqual(try formNames(request), ["cartids", "remark", "addressid"])
        XCTAssertTrue(try formHas(request, "cartids", "3,4"))
        XCTAssertTrue(try formHas(request, "remark", "请周末送达"))
        XCTAssertTrue(try formHas(request, "addressid", "8"))
    }
}
