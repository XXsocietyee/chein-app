import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The pass sold through Apple (chengyin docs/api/apple-pass.md). All ids, codes and prices here are made up.
final class ApplePassContractTests: XCTestCase {
    private let code = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
    private let base = URL(string: "https://pass.example.test/prod-api")!

    private final class Wire: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var reply: (String, Int)?
        init(_ reply: (String, Int)?) { self.reply = reply }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard let reply else { throw URLError(.timedOut) }
            return (Data(reply.0.utf8), reply.1)
        }
    }

    private func client(_ wire: Wire) throws -> ApplePassClient {
        ApplePassClient(configuration: try APIConfiguration(baseURL: base), transport: wire)
    }

    private static let read = #"{"code":200,"data":{"enabled":false,"holding":{"active":false},"apple":{"available":true,"reasonCode":null,"appAccountToken":"00000000-0000-4000-8000-000000000001","products":[{"planCode":"MONTH","productId":"com.chengyinhub.chengyinApp.pass.month","validDays":30},{"planCode":"YEAR","productId":"com.chengyinhub.chengyinApp.pass.year","validDays":365}]}}}"#

    func testReadSendsTheStorefrontAndDecodesTheOffer() async throws {
        let wire = Wire((Self.read, 200))
        let value = try await client(wire).read(storefront: "USA", token: "token")
        XCTAssertEqual(wire.requests.first?.url?.absoluteString, "https://pass.example.test/prod-api/api/platform-pass?storefront=USA")
        XCTAssertEqual(wire.requests.first?.httpMethod, "GET")
        XCTAssertEqual(wire.requests.first?.value(forHTTPHeaderField: "Authorization"), "token")
        XCTAssertFalse(value.overview.enabled)
        XCTAssertEqual(value.offer?.available, true)
        XCTAssertEqual(value.offer?.accountCode, code)
        XCTAssertEqual(value.offer?.products.map(\.planCode), ["MONTH", "YEAR"])
        XCTAssertEqual(value.offer?.products.map(\.validDays), [30, 365])
    }

    func testAGuestReadsWithoutAToken() async throws {
        let wire = Wire((Self.read, 200))
        _ = try await client(wire).read(storefront: "USA", token: nil)
        XCTAssertNil(wire.requests.first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testNoReadLeavesTheAppForAnotherStorefront() async throws {
        let wire = Wire((Self.read, 200))
        for country in ["CHN", "HKG", "usa", "US", ""] {
            do { _ = try await client(wire).read(storefront: country, token: nil); XCTFail(country) } catch {}
        }
        XCTAssertTrue(wire.requests.isEmpty)
    }

    func testTheOldServerHasNoOfferAndOnlyARealTrueOpensIt() throws {
        XCTAssertNil(ApplePassOffer.decode(nil))
        let loose = try JSONSerialization.jsonObject(with: Data(#"{"available":1,"products":[]}"#.utf8))
        XCTAssertEqual(ApplePassOffer.decode(loose)?.available, false)
    }

    /// `available` false is closed, whatever code comes with it: `APPLE_PASS_NOT_OPEN`, a code of a later server, none.
    func testAnUnknownReasonCodeIsOnlyClosed() throws {
        for reason in ["\"APPLE_PASS_NOT_OPEN\"", "\"SOMETHING_NEW\"", "\"\"", "7", "null"] {
            let json = #"{"available":false,"reasonCode":\#(reason),"appAccountToken":"00000000-0000-4000-8000-000000000001","products":[{"planCode":"MONTH","productId":"m","validDays":30}]}"#
            let offer = try XCTUnwrap(ApplePassOffer.decode(JSONSerialization.jsonObject(with: Data(json.utf8))), reason)
            XCTAssertEqual(ApplePassSale.decide(storefront: "USA", viewer: .player(key: "1"), offer: offer,
                                                products: [ApplePassStoreProduct(id: "m", priceText: "$0.01")]), .closed(.server), reason)
        }
    }

    func testDeliverySendsOnlyTheSignedTransaction() async throws {
        let wire = Wire((#"{"code":200,"data":{"state":"ACTIVE","orderNo":"PPO1","planCode":"MONTH","validFrom":"a","validTo":"b","holding":{"active":true,"validTo":"c"}}}"#, 200))
        let answer = try await client(wire).deliver(signedTransaction: "signed", token: "token")
        XCTAssertEqual(answer, .granted(.active, validTo: "c"))
        let request = try XCTUnwrap(wire.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/platform-pass/apple/transactions")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(request.httpBody)) as? [String: String])
        XCTAssertEqual(body, ["signedTransactionInfo": "signed"])
    }

    /// Only the three states finish a transaction. Every refusal, a lost answer and an unknown answer keep it open.
    func testWhenATransactionMayBeFinished() async throws {
        for state in ["ACTIVE", "EXPIRED", "REVOKED"] {
            let answer = ApplePassClient.answer(Data(#"{"code":200,"data":{"state":"\#(state)"}}"#.utf8), status: 200)
            XCTAssertTrue(answer.finishesTransaction, state)
        }
        let refusals: [(String, Int, ApplePassRefusal)] = [
            ("APPLE_PASS_OTHER_ACCOUNT", 409, .otherAccount), ("APPLE_TRANSACTION_INVALID", 422, .invalid),
            ("APPLE_SANDBOX_NOT_ALLOWED", 403, .sandboxNotAllowed), ("APPLE_PASS_DISABLED", 503, .disabled),
            ("APPLE_TEMPORARY", 503, .temporary), ("SOMETHING_NEW", 500, .temporary)
        ]
        for (reason, code, expected) in refusals {
            let body = Data(#"{"code":\#(code),"msg":"m","reasonCode":"\#(reason)"}"#.utf8)
            for status in [200, code] {
                let answer = ApplePassClient.answer(body, status: status)
                XCTAssertEqual(answer, .refused(expected), reason)
                XCTAssertFalse(answer.finishesTransaction, reason)
            }
        }
        XCTAssertEqual(ApplePassClient.answer(Data(), status: 401), .refused(.signedOut))
        XCTAssertEqual(ApplePassClient.answer(Data("<html>".utf8), status: 502), .refused(.temporary))
        XCTAssertEqual(ApplePassClient.answer(Data(#"{"code":200,"data":{"state":"NEW"}}"#.utf8), status: 200), .refused(.temporary))
        let lost = try await client(Wire(nil)).deliver(signedTransaction: "signed", token: "token")
        XCTAssertEqual(lost, .refused(.temporary))
    }

    // MARK: The country rule

    private func offer(available: Bool = true, code: UUID? = UUID()) -> ApplePassOffer {
        ApplePassOffer(available: available, accountCode: code, products: [
            ApplePassOfferProduct(planCode: "MONTH", productID: "m", validDays: 30),
            ApplePassOfferProduct(planCode: "YEAR", productID: "y", validDays: 365)
        ])
    }

    func testTheListContainsOnlyTheUnitedStates() {
        XCTAssertEqual(ApplePassStorefronts.sold, ["USA"])
        XCTAssertTrue(ReleaseCommerce.v1NoPurchase)
    }

    func testTheSaleNeedsAllFiveConditions() {
        let player = ApplePassViewer.player(key: "1")
        let priced = [ApplePassStoreProduct(id: "m", priceText: "$0.01"), ApplePassStoreProduct(id: "y", priceText: "$0.02")]
        func decide(_ country: String?, _ viewer: ApplePassViewer, _ offer: ApplePassOffer?, _ products: [ApplePassStoreProduct]) -> ApplePassSale {
            ApplePassSale.decide(storefront: country, viewer: viewer, offer: offer, products: products)
        }
        XCTAssertEqual(decide("CHN", player, offer(), priced), .closed(.storefront))
        XCTAssertEqual(decide(nil, player, offer(), priced), .closed(.storefront))
        XCTAssertEqual(decide("USA", player, offer(available: false), priced), .closed(.server))
        XCTAssertEqual(decide("USA", player, nil, priced), .closed(.server))
        XCTAssertEqual(decide("USA", player, offer(code: nil), priced), .closed(.server))
        XCTAssertEqual(decide("USA", player, offer(), []), .closed(.productMissing))
        XCTAssertEqual(decide("USA", .signedOut, offer(), priced), .closed(.signedOut))
        XCTAssertEqual(decide("USA", .merchant, offer(), priced), .closed(.merchant))
        XCTAssertEqual(decide("USA", player, offer(), priced), .open([
            ApplePassPlan(code: "MONTH", productID: "m", priceText: "$0.01", validDays: 30),
            ApplePassPlan(code: "YEAR", productID: "y", priceText: "$0.02", validDays: 365)
        ]))
        // One product missing at Apple: only the other plan is sold.
        XCTAssertEqual(decide("USA", player, offer(), [priced[1]]),
                       .open([ApplePassPlan(code: "YEAR", productID: "y", priceText: "$0.02", validDays: 365)]))
    }

    func testWhichTransactionsAreSkipped() {
        func transaction(_ code: UUID?) -> ApplePassTransaction { ApplePassTransaction(id: 1, productID: "m", accountCode: code, signed: "s") }
        XCTAssertTrue(transaction(code).sendsAutomatically(for: code))
        XCTAssertFalse(transaction(UUID()).sendsAutomatically(for: code))
        XCTAssertTrue(transaction(nil).sendsAutomatically(for: code))
        XCTAssertFalse(transaction(code).sendsAutomatically(for: nil))
        XCTAssertFalse(transaction(nil).sendsAutomatically(for: nil))
    }

    func testCreatorGoodsAreNotPasses() {
        XCTAssertTrue(ApplePassProducts.isPass("com.chengyinhub.chengyinApp.pass.month", offer: nil))
        XCTAssertFalse(ApplePassProducts.isPass("com.chengyinhub.chengyinApp.mod.1", offer: offer()))
        XCTAssertTrue(ApplePassProducts.isPass("m", offer: offer()))
    }

    // MARK: The approved route list

    private func request(_ path: String, _ method: String = "GET") throws -> URLRequest {
        var request = URLRequest(url: try XCTUnwrap(URL(string: ReviewedMarketLaunch.chinaProductionBaseURL + path)))
        request.httpMethod = method
        return request
    }

    func testTheApprovedListAdmitsTheTwoRequestsAndNothingMore() throws {
        XCTAssertTrue(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/platform-pass/apple/transactions"))
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/platform-pass/apple/transactions"))
        XCTAssertTrue(BackendIdempotentWriteRouteCatalog.isMoneyOrCashSensitiveWrite("/api/platform-pass/apple/transactions"))
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request("/api/platform-pass/apple/transactions", "POST")))
        XCTAssertNoThrow(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request("/api/platform-pass?storefront=USA")))
        // As before this change: the read without a sold storefront, other children and order writes stay refused.
        for (path, method) in [("/api/platform-pass", "GET"), ("/api/platform-pass?storefront=CHN", "GET"),
                               ("/api/platform-pass?storefront=USA&x=1", "GET"), ("/api/platform-pass?storefront=USA", "POST"),
                               ("/api/platform-pass/apple/refund", "POST"), ("/api/platform-pass/orders", "POST")] {
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request(path, method)), path)
        }
    }
}

@MainActor private final class FakeStore: ApplePassStore {
    var country: String? = "USA"
    var priced: [ApplePassStoreProduct] = [
        ApplePassStoreProduct(id: ApplePassDeskTests.month, priceText: "$0.01"),
        ApplePassStoreProduct(id: ApplePassDeskTests.year, priceText: "$0.02")
    ]
    var purchase: Result<ApplePassPurchaseResult, Error> = .success(.cancelled)
    var onPurchase: (() -> Void)?
    var open: [ApplePassTransaction] = []
    var kept: [ApplePassTransaction] = []
    var syncs = true
    var syncFails = false
    var finished: [UInt64] = []
    var purchases: [(String, UUID)] = []
    var productReads = 0
    let stream: AsyncStream<ApplePassTransaction>
    let push: AsyncStream<ApplePassTransaction>.Continuation

    init() {
        var continuation: AsyncStream<ApplePassTransaction>.Continuation!
        stream = AsyncStream { continuation = $0 }
        push = continuation
    }

    func storefront() async -> String? { country }
    func products(_ ids: [String]) async throws -> [ApplePassStoreProduct] {
        productReads += 1
        return priced.filter { ids.contains($0.id) }
    }
    func purchase(productID: String, accountCode: UUID) async throws -> ApplePassPurchaseResult {
        purchases.append((productID, accountCode))
        onPurchase?()
        return try purchase.get()
    }
    func updates() -> AsyncStream<ApplePassTransaction> { stream }
    func unfinished() async -> [ApplePassTransaction] { open }
    func owned() async -> [ApplePassTransaction] { kept }
    func finish(_ id: UInt64) async {
        finished.append(id)
        open.removeAll { $0.id == id }
    }
    func sync() async throws -> Bool {
        if syncFails { throw URLError(.timedOut) }
        return syncs
    }
    func requestRefund(_ id: UInt64) async throws -> Bool { true }
}

@MainActor final class ApplePassDeskTests: XCTestCase {
    nonisolated static let month = "com.chengyinhub.chengyinApp.pass.month"
    nonisolated static let year = "com.chengyinhub.chengyinApp.pass.year"
    private let mine = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!
    private let theirs = UUID(uuidString: "00000000-0000-4000-8000-000000000002")!

    @MainActor private final class World {
        let store = FakeStore()
        var viewer = ApplePassViewer.player(key: "1")
        var available = true
        var offerKnown = true
        var reasonCode: String?
        var codeKnown = true
        var holding = false
        var readFails = false
        var reads = 0
        var sent: [String] = []
        var answer: (String) -> ApplePassAnswer = { _ in .granted(.active, validTo: "2027-01-21") }
        var phases: [ApplePassPhase] = []
        var sells = true
        lazy var desk: ApplePassDesk = {
            let desk = ApplePassDesk(sells: sells, store: store, viewer: { [unowned self] in viewer }, read: { [unowned self] _ in
                reads += 1
                if readFails { throw URLError(.timedOut) }
                let signedIn: Bool
                if case .player = viewer { signedIn = true } else { signedIn = false }
                let code = viewer == .player(key: "2") ? "2" : "1"
                let offer = ApplePassOffer(available: available, reasonCode: reasonCode,
                                           accountCode: signedIn && codeKnown ? UUID(uuidString: "00000000-0000-4000-8000-00000000000" + code) : nil,
                                           products: available ? [ApplePassOfferProduct(planCode: "MONTH", productID: ApplePassDeskTests.month, validDays: 30),
                                                                  ApplePassOfferProduct(planCode: "YEAR", productID: ApplePassDeskTests.year, validDays: 365)] : [])
                return ApplePassRead(overview: PlatformPassOverview(enabled: false, merchantBlocked: false, libraryCount: 3, plans: [],
                                                                    holding: PlatformPassHolding(active: holding && signedIn, validTo: "2027-01-21", coverageEnd: nil),
                                                                    jsapiAvailable: false, xpayAvailable: false),
                                     offer: offerKnown ? offer : nil)
            }, deliver: { [unowned self] signed in
                sent.append(signed)
                return answer(signed)
            })
            desk.onChange = { [unowned self] in phases.append($0.phase) }
            return desk
        }()
    }

    private func transaction(_ id: UInt64, _ code: UUID?, product: String = ApplePassDeskTests.month) -> ApplePassTransaction {
        ApplePassTransaction(id: id, productID: product, accountCode: code, signed: "signed-\(id)")
    }

    private func settled(_ check: @escaping @MainActor () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        await waitUntil("the purchase desk to settle", file: file, line: line) { check() }
        XCTAssertTrue(check())
    }

    // MARK: A closed session (`AgeSessionGate`)

    func testAClosedSessionStartsNoPurchaseButDeliversAPaidOne() async {
        defer { AgeSessionGate.shared.set(closed: false) }
        let world = World()
        await world.desk.refresh()
        XCTAssertFalse(world.desk.snapshot.plans.isEmpty)
        AgeSessionGate.shared.set(closed: true)
        await world.desk.buy(planCode: "MONTH")
        XCTAssertTrue(world.store.purchases.isEmpty)
        world.store.open = [transaction(5, mine)]
        await world.desk.refresh()
        XCTAssertEqual(world.sent, ["signed-5"])
        AgeSessionGate.shared.set(closed: false)
    }

    // MARK: Closed: no price, no buy button, page as before

    func testChinaAndAnUnknownStorefrontReadNothing() async {
        for country in ["CHN", nil] as [String?] {
            let world = World()
            world.store.country = country
            await world.desk.refresh()
            XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.storefront))
            XCTAssertFalse(world.desk.snapshot.showsApplePart)
            XCTAssertFalse(world.desk.snapshot.onSale)
            XCTAssertTrue(world.desk.snapshot.plans.isEmpty)
            XCTAssertEqual(world.reads, 0)
            XCTAssertEqual(world.store.productReads, 0)
            await world.desk.buy(planCode: "MONTH")
            XCTAssertTrue(world.store.purchases.isEmpty)
        }
    }

    /// 1.0: the build sells no pass, although the store is American and the server offers one.
    func testABuildThatSellsNoPassReadsAndOffersNothing() async {
        let world = World()
        world.sells = false
        world.store.open = [transaction(9, mine)]
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.storefront))
        XCTAssertFalse(world.desk.snapshot.showsApplePart)
        XCTAssertFalse(world.desk.snapshot.onSale)
        XCTAssertNil(world.desk.overview)
        XCTAssertEqual(world.reads, 0)
        XCTAssertEqual(world.store.productReads, 0)
        XCTAssertTrue(world.sent.isEmpty)
        XCTAssertTrue(world.store.finished.isEmpty)
        await world.desk.buy(planCode: "MONTH")
        XCTAssertTrue(world.store.purchases.isEmpty)
    }

    func testServerOffKeepsThePage() async {
        for known in [true, false] {
            let world = World()
            world.available = false
            world.offerKnown = known
            await world.desk.refresh()
            XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.server))
            XCTAssertFalse(world.desk.snapshot.showsApplePart)
            XCTAssertEqual(world.store.productReads, 0)
        }
    }

    func testNotOpenAndUnknownReasonsShowNoPriceNoButtonNoMessage() async {
        for reason in ["APPLE_PASS_NOT_OPEN", "SOMETHING_NEW"] {
            let world = World()
            world.available = false
            world.reasonCode = reason
            await world.desk.refresh()
            XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.server))
            XCTAssertTrue(world.desk.snapshot.plans.isEmpty)
            XCTAssertFalse(world.desk.snapshot.showsApplePart)
            await world.desk.buy(planCode: "MONTH")
            XCTAssertTrue(world.store.purchases.isEmpty)
        }
    }

    /// Switch off: the server sends no account code. The payment stays unfinished and goes out after a later read.
    func testWithoutAnAccountCodeAPaymentWaitsForTheNextRead() async {
        let world = World()
        world.available = false
        world.codeKnown = false
        world.store.open = [transaction(7, mine), transaction(8, nil)]
        await world.desk.refresh()
        XCTAssertTrue(world.sent.isEmpty)
        XCTAssertTrue(world.store.finished.isEmpty)
        world.codeKnown = true
        await world.desk.refresh()
        XCTAssertEqual(world.sent, ["signed-7", "signed-8"])
        XCTAssertEqual(world.store.finished, [7, 8])
    }

    func testAFailedReadKeepsThePage() async {
        let world = World()
        world.readFails = true
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .failed(.load))
        XCTAssertFalse(world.desk.snapshot.showsApplePart)
    }

    func testMerchantReadsNothing() async {
        let world = World()
        world.viewer = .merchant
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.merchant))
        XCTAssertFalse(world.desk.snapshot.showsApplePart)
        XCTAssertEqual(world.reads, 0)
    }

    func testSignedOutAndMissingProductShowNoPriceButKeepRestore() async {
        let guest = World()
        guest.viewer = .signedOut
        await guest.desk.refresh()
        XCTAssertEqual(guest.desk.snapshot.phase, .notAvailable(.signedOut))
        XCTAssertTrue(guest.desk.snapshot.plans.isEmpty)
        XCTAssertTrue(guest.desk.snapshot.showsApplePart)
        XCTAssertFalse(guest.desk.snapshot.onSale)
        XCTAssertEqual(guest.store.productReads, 0)

        let world = World()
        world.store.priced = []
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.productMissing))
        XCTAssertTrue(world.desk.snapshot.plans.isEmpty)
        XCTAssertTrue(world.desk.snapshot.showsApplePart)
        XCTAssertFalse(world.desk.snapshot.onSale)
    }

    func testServerOffStillShowsAPassBoughtThroughApple() async {
        let world = World()
        world.available = false
        world.holding = true
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.server)) // held, but not bought through Apple here
        world.store.kept = [transaction(1, mine)]
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .owned(validTo: "2027-01-21"))
        XCTAssertFalse(world.desk.snapshot.onSale)
    }

    // MARK: Buying

    func testBuyingDeliversThenFinishes() async {
        let world = World()
        world.store.purchase = .success(.paid(transaction(7, mine)))
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
        XCTAssertEqual(world.desk.snapshot.plans.map(\.priceText), ["$0.01", "$0.02"])
        await world.desk.buy(planCode: "YEAR")
        XCTAssertEqual(world.store.purchases.first?.0, Self.year)
        XCTAssertEqual(world.store.purchases.first?.1, mine)
        XCTAssertEqual(world.phases, [.ready, .buying(planCode: "YEAR"), .delivering, .owned(validTo: "2027-01-21")])
        XCTAssertEqual(world.store.finished, [7])
    }

    func testNoAnswerNeverFinishesAndNeverOffersThePurchaseAgain() async {
        for refusal in [ApplePassRefusal.temporary, .disabled, .signedOut] {
            let world = World()
            let paid = transaction(7, mine)
            world.store.purchase = .success(.paid(paid))
            world.store.onPurchase = { world.store.open = [paid] }
            world.answer = { _ in .refused(refusal) }
            await world.desk.refresh()
            await world.desk.buy(planCode: "MONTH")
            XCTAssertEqual(world.desk.snapshot.phase, .failed(.undelivered))
            XCTAssertTrue(world.store.finished.isEmpty)
            await world.desk.buy(planCode: "MONTH")
            await world.desk.refresh()
            XCTAssertEqual(world.desk.snapshot.phase, .failed(.undelivered))
            world.readFails = true
            await world.desk.refresh()
            XCTAssertEqual(world.desk.snapshot.phase, .failed(.undelivered))
            XCTAssertEqual(world.store.purchases.count, 1)
            // The server answers later.
            world.readFails = false
            world.answer = { _ in .granted(.active, validTo: "2027-01-21") }
            await world.desk.retry()
            XCTAssertEqual(world.desk.snapshot.phase, .owned(validTo: "2027-01-21"))
            XCTAssertEqual(world.store.finished, [7])
        }
    }

    func testRefusedForGoodOffersSupportAndNoPurchase() async {
        for refusal in [ApplePassRefusal.invalid, .sandboxNotAllowed] {
            let world = World()
            world.store.open = [transaction(7, mine)]
            world.answer = { _ in .refused(refusal) }
            await world.desk.refresh()
            XCTAssertEqual(world.desk.snapshot.phase, .failed(.support))
            await world.desk.buy(planCode: "MONTH")
            XCTAssertTrue(world.store.purchases.isEmpty)
            XCTAssertTrue(world.store.finished.isEmpty)
        }
    }

    func testAskToBuyWaitsAndArrivesLater() async {
        let world = World()
        world.store.purchase = .success(.waitingForApproval)
        world.desk.start()
        await world.desk.refresh()
        await world.desk.buy(planCode: "MONTH")
        XCTAssertEqual(world.desk.snapshot.phase, .waitingForApproval)
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .waitingForApproval)
        await world.desk.buy(planCode: "MONTH")
        XCTAssertEqual(world.store.purchases.count, 1)
        world.store.push.yield(transaction(8, mine))
        await settled { world.desk.snapshot.phase == .owned(validTo: "2027-01-21") }
        XCTAssertEqual(world.store.finished, [8])
    }

    func testCancelReturnsAndAFailedPurchaseCanBeTriedAgain() async {
        let world = World()
        await world.desk.refresh()
        await world.desk.buy(planCode: "MONTH")
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
        world.store.purchase = .failure(URLError(.timedOut))
        await world.desk.buy(planCode: "MONTH")
        XCTAssertEqual(world.desk.snapshot.phase, .failed(.purchase))
        await world.desk.retry()
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
    }

    func testAnErrorAfterThePaymentStillDelivers() async {
        let world = World()
        world.store.purchase = .failure(URLError(.timedOut))
        world.store.onPurchase = { [self] in world.store.open = [transaction(9, mine)] }
        await world.desk.refresh()
        await world.desk.buy(planCode: "MONTH")
        XCTAssertEqual(world.desk.snapshot.phase, .owned(validTo: "2027-01-21"))
        XCTAssertEqual(world.store.finished, [9])
    }

    func testTheCountryIsCheckedAgainBeforeThePurchase() async {
        let world = World()
        await world.desk.refresh()
        world.store.country = "CHN"
        await world.desk.buy(planCode: "MONTH")
        XCTAssertTrue(world.store.purchases.isEmpty)
        XCTAssertEqual(world.desk.snapshot.phase, .notAvailable(.storefront))
    }

    func testAPaymentIsNotSentForAnotherMember() async {
        let world = World()
        let paid = transaction(7, mine)
        world.store.purchase = .success(.paid(paid))
        world.store.onPurchase = {
            world.viewer = .player(key: "2")
            world.store.open = [paid]
        }
        await world.desk.refresh()
        await world.desk.buy(planCode: "MONTH")
        await world.desk.refresh()
        XCTAssertTrue(world.sent.isEmpty)
        XCTAssertTrue(world.store.finished.isEmpty)
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
        world.viewer = .player(key: "1")
        await world.desk.refresh()
        XCTAssertEqual(world.sent, ["signed-7"])
        XCTAssertEqual(world.desk.snapshot.phase, .owned(validTo: "2027-01-21"))
    }

    // MARK: Automatic sending

    func testAfterSignInOnlyOwnPassTransactionsAreSent() async {
        let world = World()
        world.store.open = [transaction(1, theirs), transaction(2, mine), transaction(3, mine, product: "com.chengyinhub.chengyinApp.mod.1")]
        await world.desk.refresh()
        XCTAssertEqual(world.sent, ["signed-2"])
        XCTAssertEqual(world.store.finished, [2])
    }

    func testSignedOutSendsNothing() async {
        let world = World()
        world.viewer = .signedOut
        world.store.open = [transaction(1, mine), transaction(2, nil)]
        world.desk.start()
        await world.desk.refresh()
        await world.desk.received(transaction(1, mine))
        XCTAssertTrue(world.sent.isEmpty)
        XCTAssertTrue(world.store.finished.isEmpty)
    }

    func testAnotherAccountStaysSilentInTheAutomaticSending() async {
        let world = World()
        world.store.open = [transaction(5, nil)]
        world.answer = { _ in .refused(.otherAccount) }
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
        XCTAssertEqual(world.sent.count, 1)
        XCTAssertTrue(world.store.finished.isEmpty)
    }

    func testExpiredIsFinishedAndThePassIsForSaleAgain() async {
        let world = World()
        world.store.open = [transaction(5, mine)]
        world.answer = { _ in .granted(.expired, validTo: nil) }
        await world.desk.refresh()
        XCTAssertEqual(world.store.finished, [5])
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
    }

    func testARefundWhileTheAppRunsEndsThePass() async {
        let world = World()
        world.store.purchase = .success(.paid(transaction(7, mine)))
        await world.desk.refresh()
        await world.desk.buy(planCode: "MONTH")
        world.answer = { _ in .granted(.revoked, validTo: nil) }
        await world.desk.received(transaction(7, mine))
        XCTAssertEqual(world.sent.count, 2)
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
    }

    func testCreatorGoodsAreLeftToTheirOwnListener() async {
        let world = World()
        await world.desk.refresh()
        await world.desk.received(transaction(5, mine, product: "com.chengyinhub.chengyinApp.mod.1"))
        XCTAssertTrue(world.sent.isEmpty)
        XCTAssertTrue(world.store.finished.isEmpty)
    }

    // MARK: Restoring

    func testRestoreFindsThePass() async {
        let world = World()
        await world.desk.refresh()
        world.store.kept = [transaction(4, mine)]
        await world.desk.restore()
        XCTAssertEqual(world.desk.snapshot.phase, .owned(validTo: "2027-01-21"))
        XCTAssertFalse(world.desk.snapshot.restoring)
        XCTAssertTrue(world.desk.snapshot.refundable)
    }

    func testOnlyRestoreTellsThatThePassBelongsToAnotherAccount() async {
        let world = World()
        world.store.open = [transaction(4, theirs)]
        await world.desk.refresh()
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
        world.answer = { _ in .refused(.otherAccount) }
        await world.desk.restore()
        XCTAssertEqual(world.desk.snapshot.phase, .failed(.otherAccount))
        XCTAssertTrue(world.store.finished.isEmpty)
    }

    func testRestoreWithNothingCancelledOrFailed() async {
        let world = World()
        await world.desk.refresh()
        world.store.syncs = false
        await world.desk.restore()
        XCTAssertEqual(world.desk.snapshot.phase, .ready)
        world.store.syncs = true
        await world.desk.restore()
        XCTAssertEqual(world.desk.snapshot.phase, .failed(.nothingToRestore))
        await world.desk.retry()
        world.store.syncFails = true
        await world.desk.restore()
        XCTAssertEqual(world.desk.snapshot.phase, .failed(.restore))
        XCTAssertFalse(world.desk.snapshot.restoring)
    }
}
