import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the marketing domain (receipt `docs/release/receipts/k60-contracts-c-r3.md`).
/// Each test drives the real Core client through a recording transport and pins the HTTP method,
/// the query/body parameter names and the fields decoded from a realistic fixture.
/// Money writes: request shape only. The payment switch is opened through its test derivation inside
/// the test and reset afterwards; one test checks that nothing is sent while it is closed.
final class K60MarketingContractTests: XCTestCase {
    private final class Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply = Data()
        var status = 200
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, status) }
    }

    private let sessionToken = "session-token"

    override func tearDown() {
        ReleaseMoneyWriteSwitch.testDerivation = nil
        super.tearDown()
    }

    private func configuration() throws -> APIConfiguration {
        try APIConfiguration(baseURL: URL(string: "https://marketing.test")!)
    }

    private func pass(_ t: Recorder) throws -> PlatformPass {
        PlatformPass(configuration: try configuration(), transport: t)
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func queryValue(_ request: URLRequest, _ name: String) -> String? {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return parts.queryItems?.first(where: { $0.name == name })?.value
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func envelope(_ data: String) -> Data {
        Data(("{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}").utf8)
    }

    // MARK: PlatformPass reads (market/passes, market/pass)

    func testProductListIsGetWithLimitAndDecodesCardFields() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"productId":9,"productName":"上海城市包","productKind":2,"saleCity":"上海","validityKind":1,"validDays":30,"seatCount":2,"cashPrice":88,"pointsPrice":800,"items":[{"topicId":990014,"topicTitle":"老城三封信"},{"topicId":990015,"topicTitle":"外滩夜行"}]},{"productName":"缺编号"}]"#)
        let rows = try await pass(t).productList(token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/list")
        XCTAssertEqual(queryNames(request), ["limit"])
        XCTAssertEqual(queryValue(request, "limit"), "20")
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), sessionToken)
        XCTAssertEqual(rows.count, 1)
        let row = try XCTUnwrap(rows.first)
        XCTAssertEqual(row.id, "9")
        XCTAssertEqual(row.name, "上海城市包")
        XCTAssertEqual(row.kind, "城市包")
        XCTAssertEqual(row.city, "上海")
        XCTAssertEqual(row.validity, "购买后 30 天内有效")
        XCTAssertEqual(row.seats, "2 人")
        XCTAssertEqual(row.price, "¥88.00 / 800 积分")
        XCTAssertEqual(row.topics, ["老城三封信", "外滩夜行"])
        XCTAssertEqual(row.topicIDs, ["990014", "990015"])
        XCTAssertEqual(row.coverCount, 2)
        XCTAssertEqual(row.productKind, 2)
        XCTAssertEqual(row.validDays, 30)
    }

    func testProductListForAGuestSendsNoAuthorization() async throws {
        let t = Recorder()
        t.reply = envelope("[]")
        let rows = try await pass(t).productList(token: nil)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.url?.path, "/api/marketing/product/list")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertTrue(rows.isEmpty)
    }

    func testOrdersIsGetWithLimitAndDecodesStateAmountAndDay() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"orderNo":"MO20261102","productId":9,"statusLabel":"PAID","fulfillmentKind":1,"payMode":1,"cashAmount":88,"paidAt":"2026-11-02 09:30:00"},{"orderNo":"MO20261103","productId":9,"statusLabel":"PENDING_CASH","payMode":2,"pointsAmount":800,"createdAt":"2026-11-03 10:00:00"}]"#)
        let rows = try await pass(t).orders(token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/orders")
        XCTAssertEqual(queryNames(request), ["limit"])
        XCTAssertEqual(rows.map(\.orderNo), ["MO20261102", "MO20261103"])
        XCTAssertEqual(rows.map(\.productID), ["9", "9"])
        XCTAssertEqual(rows.map(\.state), ["已购买", "待支付"])
        XCTAssertEqual(rows.map(\.amount), ["¥88.00", "800 积分"])
        XCTAssertEqual(rows.map(\.time), ["2026.11.02", "2026.11.03"])
        XCTAssertEqual(rows[0].row(nameByID: ["9": "上海城市包"]).name, "上海城市包")
    }

    func testGiftsReadBoughtThenReceivedWithLimitAndDecodeStatesAndDeadline() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"giftId":3,"productId":9,"status":0,"claimExpiresAt":"2026-12-01 00:00:00","createdAt":"2026-11-20 12:00:00"}]"#)
        let gifts = try await pass(t).gifts(token: sessionToken)
        XCTAssertEqual(t.requests.map { $0.httpMethod ?? "" }, ["GET", "GET"])
        XCTAssertEqual(t.requests.map { $0.url?.path ?? "" }, ["/api/marketing/product/gifts/bought", "/api/marketing/product/gifts/received"])
        XCTAssertEqual(queryNames(t.requests[0]), ["limit"])
        XCTAssertEqual(queryNames(t.requests[1]), ["limit"])
        XCTAssertEqual(gifts.bought.map(\.state), ["待领取 · 领取前你和对方都不能游玩"])
        XCTAssertEqual(gifts.bought.map(\.claimDay), ["2026.12.01"])
        XCTAssertEqual(gifts.bought.map(\.expires), ["领取截止 2026.12.01"])
        XCTAssertEqual(gifts.bought.map(\.productID), ["9"])
        XCTAssertEqual(gifts.received.map(\.state), ["待领取"])
        XCTAssertFalse(gifts.claimReachable)
    }

    func testProductDetailIsGetByIDAndRefusesActionSegments() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"productId":12,"productName":"礼品通行证","productKind":7,"saleCity":"杭州","validityKind":3,"validDays":7,"cashPrice":39.9,"items":[{"topicId":5,"topicTitle":"西湖夜行"}]}"#)
        let product = try await pass(t).product(id: "12", token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/12")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(PlatformPass.productDetailPrefix, "api/marketing/product/")
        XCTAssertEqual(product.id, "12")
        XCTAssertTrue(product.giftOnly)
        XCTAssertEqual(product.kind, "礼品通行证")
        XCTAssertEqual(product.validity, "首次游玩起 7 天内有效")
        XCTAssertEqual(product.price, "¥39.90")
        for action in ["quote", "order", "list"] {
            do {
                _ = try await pass(t).product(id: action, token: sessionToken)
                XCTFail("action segment \(action)")
            } catch APIError.invalidRequest {
            } catch { XCTFail("unexpected \(error)") }
        }
        XCTAssertEqual(t.requests.count, 1)
    }

    // MARK: PlatformPass money writes (request shape only)

    func testQuoteIsPostJSONWithProductQuantityFulfillmentAndDecodesCheckoutRows() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = Recorder()
        t.reply = envelope(#"{"productId":9,"quantity":1,"fulfillmentKind":2,"quoteSign":"sig-k60","quoteExpiresAt":1795000000000,"availablePayModes":[2],"totalCashAmount":88,"totalPointsAmount":800,"cashUnavailableReason":"CASH_DISABLED","purchaseRoute":1}"#)
        let quote = try await pass(t).quote(productID: "9", token: sessionToken, fulfillmentKind: 2)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/quote")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["productId", "quantity", "fulfillmentKind"])
        XCTAssertEqual(sent["productId"] as? Int, 9)
        XCTAssertEqual(sent["quantity"] as? Int, 1)
        XCTAssertEqual(sent["fulfillmentKind"] as? Int, 2)
        XCTAssertEqual(quote.productID, "9")
        XCTAssertEqual(quote.fulfillmentKind, 2)
        XCTAssertEqual(quote.quoteSign, "sig-k60")
        XCTAssertEqual(quote.quoteExpiresAt, 1795000000000)
        XCTAssertEqual(quote.availablePayModes, [2])
        XCTAssertEqual(quote.totalCashAmount, 88)
        XCTAssertEqual(quote.totalPointsAmount, 800)
        XCTAssertEqual(quote.cashUnavailableReason, "CASH_DISABLED")
        XCTAssertEqual(quote.purchaseRoute, 1)
    }

    func testQuoteWithoutTotalsKeepsThemUnknown() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = Recorder()
        t.reply = envelope(#"{"quoteSign":"sig","quoteExpiresAt":1795000000000,"availablePayModes":[1]}"#)
        let quote = try await pass(t).quote(productID: "9", token: sessionToken)
        XCTAssertNil(quote.totalCashAmount)
        XCTAssertNil(quote.totalPointsAmount)
        XCTAssertNil(quote.cashUnavailableReason)
        XCTAssertNil(quote.purchaseRoute)
        XCTAssertEqual(quote.fulfillmentKind, 1)
        XCTAssertEqual(try body(try XCTUnwrap(t.requests.first))["fulfillmentKind"] as? Int, 1)
    }

    func testOrderIsPostJSONEchoingTheQuoteAndDecodesOrder() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = Recorder()
        t.reply = envelope(#"{"orderNo":"MO20261129","productId":9,"statusLabel":"PENDING_CASH","payMode":1,"cashAmount":88,"createdAt":"2026-11-29 08:00:00"}"#)
        let order = try await pass(t).order(productID: "9", token: sessionToken, payMode: 1, quoteSign: "sig-k60",
                                            quoteExpiresAt: 1795000000000, requestID: "mkt_1795000000000_k60abcde")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/order")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["productId", "payMode", "quantity", "fulfillmentKind", "quoteSign", "quoteExpiresAt", "requestId"])
        XCTAssertEqual(sent["payMode"] as? Int, 1)
        XCTAssertEqual(sent["quoteSign"] as? String, "sig-k60")
        XCTAssertEqual(sent["requestId"] as? String, "mkt_1795000000000_k60abcde")
        XCTAssertEqual(order.orderNo, "MO20261129")
        XCTAssertEqual(order.state, "待支付")
        XCTAssertEqual(order.amount, "¥88.00")
        XCTAssertEqual(order.time, "2026.11.29")
    }

    func testProductOrderPayIsPostWithEmptyJSONAndNoProviderField() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = Recorder()
        t.reply = envelope(#"{"orderNo":"MO20261129","prepay":{"state":"CREATED"}}"#)
        let receipt = try await pass(t).payProductOrder(orderNo: "MO20261129", token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/orders/MO20261129/pay")
        XCTAssertEqual(PlatformPass.productOrderPayPath, "api/marketing/product/orders/{}/pay")
        XCTAssertEqual(try body(request).count, 0)
        XCTAssertEqual(receipt.orderNo, "MO20261129")
        do {
            _ = try await pass(t).payProductOrder(orderNo: "../x", token: sessionToken)
            XCTFail("bad order number")
        } catch APIError.invalidRequest {
        } catch { XCTFail("unexpected \(error)") }
        XCTAssertEqual(t.requests.count, 1)
    }

    func testClaimIsPostJSONWithTokenAndRequestIDAndDecodesRegistration() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = { $0 == .payment }
        let t = Recorder()
        t.reply = envelope(#"{"registrationId":4410}"#)
        let receipt = try await pass(t).claim(giftToken: " gift-k60 ", requestID: "gift_1795000000000_k60abcde", token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/gifts/claim")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["token", "requestId"])
        XCTAssertEqual(sent["token"] as? String, "gift-k60")
        XCTAssertEqual(receipt.registrationID, "4410")
    }

    func testMoneyWritesSendNothingWhileThePaymentSwitchIsClosed() async throws {
        ReleaseMoneyWriteSwitch.testDerivation = nil
        let t = Recorder()
        let client = try pass(t)
        do { _ = try await client.quote(productID: "9", token: sessionToken); XCTFail("quote") } catch {}
        do {
            _ = try await client.order(productID: "9", token: sessionToken, payMode: 1, quoteSign: "s", quoteExpiresAt: 1, requestID: "r")
            XCTFail("order")
        } catch {}
        do { _ = try await client.claim(giftToken: "g", requestID: "r", token: sessionToken); XCTFail("claim") } catch {}
        do { _ = try await client.payProductOrder(orderNo: "MO1", token: sessionToken); XCTFail("pay") } catch {}
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: Gift landing claim (market/gift)

    func testGiftClaimSourceIsPostJSONWithTokenAndRequestIDAndDecodesOutcomes() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"registrationId":"4410"}"#)
        let source = PlatformPassGiftClaimSource(configuration: try configuration(), transport: t)
        let outcome = await source.claim(giftToken: "gift-k60", requestID: "gift_1795000000000_k60abcde", token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/gifts/claim")
        XCTAssertEqual(Set(try body(request).keys), ["token", "requestId"])
        XCTAssertEqual(outcome, .claimed(registrationID: "4410"))
        t.reply = Data(#"{"code":400,"msg":"invalid","reasonCode":"GIFT_TOKEN_INVALID","data":null}"#.utf8)
        let missing = await source.claim(giftToken: "gift-k60", requestID: "gift_1795000000000_k60abcde", token: sessionToken)
        XCTAssertEqual(missing, .missing)
        t.reply = Data(#"{"code":400,"msg":"taken","reasonCode":"GIFT_ALREADY_CLAIMED","data":null}"#.utf8)
        let failed = await source.claim(giftToken: "gift-k60", requestID: "gift_1795000000000_k60abcde", token: sessionToken)
        XCTAssertEqual(failed, .failed(reasonCode: "GIFT_ALREADY_CLAIMED"))
    }

    // MARK: Group checkout and activation (WP07)

    private func wp07(_ t: Recorder) throws -> WP07CommerceClient {
        WP07CommerceClient(configuration: try configuration(), transport: t, token: sessionToken, apiHost: "marketing.test")
    }

    func testGroupCheckoutQuoteIsPostJSONWithProductAndQuantityAndDecodesServerTotal() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"productName":"学校团体票","productKind":6,"catalogCashPrice":999,"activityId":41,"ticketId":8,"quote":{"payAmount":360,"quoteSign":"sig","marketingAdjustments":[{"kind":"tier","label":"30-49人","amount":40}]}}"#)
        let display = try await wp07(t).quote(productID: 15, quantity: 30)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/group-checkout/quote")
        XCTAssertNil(request.url?.query)
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["productId", "quantity"])
        XCTAssertEqual(sent["quantity"] as? Int, 30)
        XCTAssertEqual(display.productName, "学校团体票")
        XCTAssertEqual(display.productKind, 6)
        XCTAssertEqual(display.tierLabel, "30-49人")
        XCTAssertEqual(display.totalText, "360")
        XCTAssertEqual(display.activityID, "41")
        XCTAssertEqual(display.ticketID, "8")
    }

    func testGroupCheckoutCreateAndActivateStayClosedAndSendNothing() throws {
        let t = Recorder()
        let client = try wp07(t)
        XCTAssertEqual(WP07CommerceClient.createPath, "api/marketing/group-checkout/create")
        XCTAssertEqual(WP07CommerceClient.activatePath, "api/marketing/product/activate")
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/group-checkout/create"), .payment)
        XCTAssertEqual(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/product/activate"), .payment)
        XCTAssertFalse(client.commerceWritesOpen)
        XCTAssertThrowsError(try client.create(productID: 15)) { XCTAssertEqual($0 as? WP07CommerceRefusal, .closed) }
        XCTAssertThrowsError(try client.activate(topicID: 5)) { XCTAssertEqual($0 as? WP07CommerceRefusal, .closed) }
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: G6 marketing reads

    private func g6(_ t: Recorder) throws -> G6CapabilitySource {
        G6CapabilitySource(configuration: try configuration(), transport: t)
    }

    func testPromotionCatalogIsGetWithOwnerTypeAndOwnerIDAndDecodesOffersPromotionsTiers() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"serverNow":1795000000000,"offers":[{"offerCode":"BUNDLE2","name":"双人套餐","available":true,"differenceAmount":12.5}],"promotions":[{"promoCode":"EARLY","name":"早鸟","eligible":true,"windowEndsAt":1795007200000},{"promoCode":"VIP","name":"会员价","eligible":false,"reasonCode":"MEMBER_LIMIT_REACHED"}],"tiers":[{"tierCode":"T3","minQuantity":3,"maxQuantity":9,"unitPrice":58}]}"#)
        let envelope = try await g6(t).promotionCatalog(activityID: 41, token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/promotions/catalog")
        XCTAssertEqual(queryNames(request), ["ownerType", "ownerId"])
        XCTAssertEqual(queryValue(request, "ownerType"), "2")
        XCTAssertEqual(queryValue(request, "ownerId"), "41")
        let catalog = G6PromotionCatalog(envelope: envelope)
        XCTAssertTrue(catalog.show)
        XCTAssertEqual(catalog.offers.map(\.name), ["双人套餐"])
        XCTAssertEqual(catalog.offers.first?.saveYuan, "12.50")
        XCTAssertEqual(catalog.promotions.map(\.name), ["早鸟", "会员价"])
        XCTAssertEqual(catalog.promotions.first?.remain, .hours(2))
        XCTAssertEqual(catalog.promotions.last?.reasonCode, "MEMBER_LIMIT_REACHED")
        XCTAssertEqual(catalog.tiers.first?.range, .span(3, 9))
        XCTAssertEqual(catalog.tiers.first?.unitPrice, "58.00")
    }

    func testAuthorRevenueIsGetWithoutQueryAndDecodesAllocationLines() async throws {
        let t = Recorder()
        t.reply = envelope(#"[{"allocationId":701,"orderType":1,"statusText":"accrued","settleableAt":"2026-12-05 00:00:00","currency":"CNY","lines":[{"entryType":1,"role":"author","amountFen":1230},{"entryType":2,"role":"author","sourceFact":"refund","amountFen":300}]}]"#)
        let envelope = try await g6(t).authorRevenue(token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/revenue/author/mine")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        guard case .ready(let rows) = G6RevenueAllocations.state(envelope) else { return XCTFail("expected ready rows") }
        XCTAssertEqual(rows.map(\.id), ["701"])
        XCTAssertEqual(rows.first?.orderType, 1)
        XCTAssertEqual(rows.first?.status, "accrued")
        XCTAssertEqual(rows.first?.settleableDay, "2026.12.05")
        XCTAssertEqual(rows.first?.lines.map(\.amountText), ["¥12.30", "\u{2212}¥3.00"])
        XCTAssertEqual(rows.first?.lines.map(\.reversal), [false, true])
    }

    func testMarketingProductIsGetByIDAndDecodesTheListCard() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"productId":9,"productName":"上海城市包","productKind":2,"saleCity":"上海","validityKind":1,"validDays":30,"cashPrice":88}"#)
        let envelope = try await g6(t).marketingProduct(id: "9", token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/product/9")
        XCTAssertNil(request.url?.query)
        guard case .ready(let product) = G6MarketingProduct.outcome(envelope) else { return XCTFail("expected product") }
        XCTAssertEqual(product.name, "上海城市包")
        XCTAssertEqual(product.city, "上海")
        XCTAssertEqual(product.price, "¥88.00")
        XCTAssertFalse(G6CapabilitySource.productIDAllowed("quote"))
        XCTAssertFalse(G6CapabilitySource.productIDAllowed("9/pay"))
    }

    func testAttributionClaimIsListedHiddenAndNoG6MethodBuildsIt() {
        XCTAssertTrue(G6CapabilitySource.hiddenPaths.contains("/api/marketing/attribution/claim"))
        XCTAssertFalse(G6CapabilitySource.paths.contains("/api/marketing/attribution/claim"))
    }

    // MARK: Affiliate summary (PWave) and referral token (journey settle/report)

    func testAffiliateSummaryIsGetWithLimitAndDecodesCountsAndHeldAmount() async throws {
        let t = Recorder()
        t.reply = Data(#"{"code":200,"msg":"ok","requiredCapabilities":["affiliate.summary"],"data":{"credentials":[{},{}],"campaigns":[{}],"allocations":[{},{},{}],"held":{"amountFen":1250,"currency":"CNY"},"currency":"CNY","payout":{"available":false}}}"#.utf8)
        let reader = try PWaveReader(configuration: try configuration(), transport: t, endpointClass: .nonProduction,
                                     capabilities: PWaveCapability(granted: [.affiliateCenter], supportedServerCapabilities: ["affiliate.summary"]))
        let scope = try PWaveSessionScope(accountID: 7, epoch: 1, namespace: "cn")
        let presentation = try await reader.affiliateSummary(token: sessionToken, scope: scope, currentScope: { scope })
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/affiliate/summary")
        XCTAssertEqual(queryNames(request), ["limit"])
        XCTAssertEqual(queryValue(request, "limit"), "20")
        guard case .ready(let summary)? = presentation.phase else { return XCTFail("expected a ready summary") }
        XCTAssertEqual(summary.credentialCount, 2)
        XCTAssertEqual(summary.campaignCount, 1)
        XCTAssertEqual(summary.allocationCount, 3)
        XCTAssertFalse(summary.heldAmountNull)
        XCTAssertEqual(summary.payoutAvailable, false)
        XCTAssertFalse(summary.withdrawShown)
        XCTAssertFalse(summary.issuesLinkOnRead)
    }

    func testJourneyAffiliateIsGetWithLimit() async throws {
        let t = Recorder()
        t.reply = envelope(#"{"credentials":[],"campaigns":[],"allocations":[]}"#)
        let source = try JourneyLoopSource(configuration: try configuration(), transport: t)
        let reply = try await source.affiliate(token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/marketing/affiliate/summary")
        XCTAssertEqual(queryNames(request), ["limit"])
        XCTAssertEqual(reply.code, "200")
        XCTAssertNotNil(reply.dataJSON)
    }

    func testReferralTokenIsPostJSONWithTargetTypeAndTargetIDOnlyWhileThePayoutSwitchIsOpen() async throws {
        let t = Recorder()
        let source = try JourneyLoopSource(configuration: try configuration(), transport: t)
        ReleaseMoneyWriteSwitch.testDerivation = nil
        defer { ReleaseMoneyWriteSwitch.testDerivation = nil }
        // The token is a share credential. kind(for:) is nil, so the POST is sent while payouts stay off.
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/marketing/referral/token"))
        XCTAssertFalse(ReleaseMoneyWriteSwitch.payoutEnabled)
        XCTAssertTrue(G6CapabilitySource.hiddenPaths.contains("/api/marketing/attribution/claim"))
        t.reply = envelope(#"{"token":"ref-k60","targetType":1,"targetId":990014}"#)
        let reply = try await source.issueReferralToken(targetType: 1, targetID: "990014", token: sessionToken)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/marketing/referral/token")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let sent = try body(request)
        XCTAssertEqual(Set(sent.keys), ["targetType", "targetId"])
        XCTAssertEqual(sent["targetId"] as? Int, 990014)
        XCTAssertEqual(reply.code, "200")
        let data = try XCTUnwrap(reply.dataJSON)
        let decoded = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(decoded["token"] as? String, "ref-k60")
    }
}
