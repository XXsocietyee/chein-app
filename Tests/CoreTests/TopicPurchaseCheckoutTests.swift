import XCTest
@testable import QuestifyCore

final class TopicPurchaseCheckoutTests: XCTestCase {
    func testQuoteParsesPassCoverPromoAndTrust() throws {
        let quote = try decodeQuote("""
        {"payAmount":"0","platformPassCovered":true,"memberDiscountYuan":29,"promoCodeApplied":false,
         "refundableNow":true,"refundPercentNow":100,"validToText":"2026.12.31","terms":["开玩前可退"],
         "purchased":false,"quoteSign":"sign-1","listAmount":"29.00","mkt":{"coveredByPass":false}}
        """)
        XCTAssertEqual(quote.payAmount, Decimal(0) as Decimal?)
        XCTAssertTrue(quote.platformPassCovered)
        XCTAssertFalse(quote.coveredByPass)
        XCTAssertTrue(quote.passCoversAtZero)
        XCTAssertEqual(quote.memberDiscountYuan, Decimal(29) as Decimal?)
        XCTAssertEqual(quote.listAmount, Decimal(string: "29.00", locale: Locale(identifier: "en_US_POSIX")))
        XCTAssertEqual(quote.terms, ["开玩前可退"])
        XCTAssertEqual(quote.refundPercentNow, 100 as Int?)
        XCTAssertEqual(quote.validToText, "2026.12.31" as String?)
        XCTAssertEqual(quote.quoteSign, "sign-1")

        let nested = try decodeQuote(#"{"payAmount":0,"mkt":{"coveredByPass":true}}"#)
        XCTAssertTrue(nested.coveredByPass)
        XCTAssertTrue(nested.passCoversAtZero)
        XCTAssertFalse(nested.platformPassCovered)

        let notAFlag = try decodeQuote(#"{"payAmount":0,"platformPassCovered":1,"coveredByPass":"true"}"#)
        XCTAssertFalse(notAFlag.platformPassCovered)
        XCTAssertFalse(notAFlag.coveredByPass)
        XCTAssertFalse(notAFlag.passCoversAtZero)

        let negative = try decodeQuote(#"{"payAmount":-1,"platformPassCovered":true}"#)
        XCTAssertNil(negative.payAmount)
        XCTAssertFalse(negative.passCoversAtZero)
    }

    func testZeroTotalPassUsesTheQuoteAndNotACatalogPrice() throws {
        let quote = try decodeQuote(#"{"payAmount":0,"platformPassCovered":true,"memberDiscountYuan":29,"listAmount":29}"#)
        let model = TopicPurchaseCheckout.present(.ready(quote), people: 1, ticketName: "标准单人票", kind: .standard, listedPrice: 99)
        XCTAssertEqual(model.total, Decimal(0) as Decimal?)
        XCTAssertTrue(model.passCoversOrder)
        XCTAssertEqual(model.lines.map(\.id), ["ticket", "pass"])
        XCTAssertEqual(model.lines[0].amount, Decimal(29) as Decimal?)
        XCTAssertNil(model.lines[1].amount)
        XCTAssertFalse(model.lines.contains { $0.amount == Decimal(99) as Decimal? })
        XCTAssertFalse(model.showsPromo)
        XCTAssertEqual(model.refund, nil)
    }

    func testMissingFailedAndRefusedQuotesStayUnknown() {
        for phase in [TopicPurchaseQuotePhase.missing, .loading, .failed, .refused("价格没取到")] {
            let model = TopicPurchaseCheckout.present(phase, people: 2, ticketName: "标准单人票", kind: .standard, listedPrice: 29)
            XCTAssertNil(model.total, "\(phase)")
            XCTAssertTrue(model.lines.isEmpty, "\(phase)")
            XCTAssertFalse(model.passCoversOrder, "\(phase)")
        }
        let loading = TopicPurchaseCheckout.present(.loading, people: 1, ticketName: "标准单人票", kind: .standard, listedPrice: 29)
        XCTAssertTrue(loading.loading)
        let failed = TopicPurchaseCheckout.present(.failed, people: 1, ticketName: "标准单人票", kind: .standard)
        XCTAssertTrue(failed.failed)
        XCTAssertFalse(failed.loading)

        guard let priced = try? decodeQuote(#"{"payAmount":"12.50","platformPassCovered":true,"memberDiscountYuan":3}"#) else {
            return XCTFail("quote")
        }
        let stillCharged = TopicPurchaseCheckout.present(.ready(priced), people: 1, ticketName: "标准单人票", kind: .standard, listedPrice: 0)
        XCTAssertEqual(stillCharged.total, Decimal(string: "12.50", locale: Locale(identifier: "en_US_POSIX")))
        XCTAssertFalse(stillCharged.passCoversOrder)
        XCTAssertFalse(stillCharged.lines.contains { $0.kind == .pass })
        XCTAssertFalse(stillCharged.lines.contains { $0.kind == .promo || $0.kind == .club })
    }

    func testDiscountLineNeedsAServerListAmount() throws {
        let quote = try decodeQuote(#"{"payAmount":20,"memberDiscountYuan":9,"promoCodeApplied":true,"promoCode":"SAVE"}"#)
        let model = TopicPurchaseCheckout.present(.ready(quote), people: 1, ticketName: "标准单人票", kind: .standard, listedPrice: 29)
        XCTAssertEqual(model.total, Decimal(20) as Decimal?)
        XCTAssertEqual(model.lines.map(\.kind), [.ticket])
        XCTAssertEqual(model.lines[0].amount, Decimal(20) as Decimal?)
        XCTAssertTrue(model.showsPromo)

        let listed = try decodeQuote(#"{"payAmount":20,"listAmount":29,"memberDiscountYuan":9,"promoCodeApplied":false,"refundableNow":false}"#)
        let discounted = TopicPurchaseCheckout.present(.ready(listed), people: 1, ticketName: "标准单人票", kind: .standard)
        XCTAssertEqual(discounted.lines.map(\.kind), [.ticket, .club])
        XCTAssertEqual(discounted.lines[1].amount, Decimal(9) as Decimal?)
        XCTAssertTrue(discounted.lines[1].minus)
        XCTAssertEqual(discounted.refund, .notRefundable)
    }

    func testQuoteRequestCarriesNoPrice() throws {
        let request = try TopicPurchaseQuoteRequest(ownerID: 77, promoCode: " save10 ")
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        XCTAssertEqual(object?["ownerType"] as? Int, 1)
        XCTAssertEqual(object?["ownerId"] as? Int, 77)
        XCTAssertEqual(object?["promoCode"] as? String, "SAVE10")
        XCTAssertNil(object?["payAmount"])
        XCTAssertNil(object?["quoteSign"])
        XCTAssertNil(object?["selfPlayPrice"])
        let bare = try TopicPurchaseQuoteRequest(ownerID: 3, promoCode: "   ")
        let bareObject = try JSONSerialization.jsonObject(with: JSONEncoder().encode(bare)) as? [String: Any]
        XCTAssertNil(bareObject?["promoCode"])
        XCTAssertThrowsError(try TopicPurchaseQuoteRequest(ownerID: 0))
        XCTAssertThrowsError(try TopicPurchaseQuoteRequest(ownerID: 3, promoCode: String(repeating: "A", count: 33)))
    }

    func testSeatPerPersonComesFromTheServerAndIsNotDivided() throws {
        let duo = try product("""
        {"productId":8,"productName":"主题 · 双人票","purchaseRoute":1,"cashAvailable":true,"seatCount":2,
         "cashPrice":29,"perPersonCashPrice":15,"items":[{"topicId":77}]}
        """)
        let squad = try product("""
        {"productId":9,"productName":"小队票","purchaseRoute":1,"cashAvailable":true,"seatCount":4,
         "cashPrice":80,"items":[{"topicId":77}]}
        """)
        let other = try product(#"{"productId":10,"productName":"别处","purchaseRoute":1,"cashAvailable":true,"seatCount":2,"cashPrice":10,"items":[{"topicId":4}]}"#)
        let closed = try product(#"{"productId":11,"productName":"关闭","purchaseRoute":2,"cashAvailable":true,"seatCount":2,"cashPrice":10,"items":[{"topicId":77}]}"#)
        let options = TopicPurchaseCheckout.ticketOptions(topicID: 77, selfPlay: 1, selfPlayPrice: 29, products: [squad, other, closed, duo])
        XCTAssertEqual(options.map(\.id), ["pass", "p-8", "p-9"])
        XCTAssertEqual(options[0].name, "标准单人票")
        XCTAssertEqual(options[0].kind, .standard)
        XCTAssertNil(options[0].perPersonText)
        XCTAssertEqual(options[1].shortName, "双人票")
        XCTAssertEqual(options[1].people, 2)
        XCTAssertEqual(options[1].perPersonText, "人均 ¥15")
        XCTAssertNil(options[2].perPersonText)
        XCTAssertEqual(options[1].perPersonPrice, Decimal(15) as Decimal?)
        XCTAssertNotEqual(options[1].perPersonPrice, Decimal(string: "14.5", locale: Locale(identifier: "en_US_POSIX")) as Decimal?)

        XCTAssertTrue(TopicPurchaseCheckout.ticketOptions(topicID: 77, selfPlay: 0, selfPlayPrice: 29, products: []).isEmpty)
        XCTAssertTrue(TopicPurchaseCheckout.ticketOptions(topicID: 77, selfPlay: 1, selfPlayPrice: nil, products: []).isEmpty)
        let free = TopicPurchaseCheckout.ticketOptions(topicID: 77, selfPlay: 1, selfPlayPrice: 0, products: [])
        XCTAssertEqual(free.map(\.listedPrice), [Decimal(0)])
    }

    /// 1.0: a seat product cannot be bought on the sheet, so it is not listed; the self-play pass stays.
    func testSeatProductsThatCannotBeBoughtAreNotListed() throws {
        let duo = try product("""
        {"productId":8,"productName":"主题 · 双人票","purchaseRoute":1,"cashAvailable":true,"seatCount":2,
         "cashPrice":29,"perPersonCashPrice":15,"items":[{"topicId":77}]}
        """)
        XCTAssertFalse(TopicPurchaseCheckout.seatProductsOpen)
        XCTAssertFalse(TopicPurchaseSubmit.canUseExistingCreate(kind: .seatProduct, quotePayAmount: 29, catalogPrice: 29, name: "林",
            mainlandMobile: "13800000000", consent: true, purchasesEnabled: true, paymentEnabled: true))
        let listed = TopicPurchaseCheckout.listedTicketOptions(topicID: 77, selfPlay: 1, selfPlayPrice: 29, products: [duo])
        XCTAssertEqual(listed.map(\.id), ["pass"])
        XCTAssertTrue(TopicPurchaseCheckout.listedTicketOptions(topicID: 77, selfPlay: 0, selfPlayPrice: 29, products: [duo]).isEmpty)
        let opened = TopicPurchaseCheckout.listedTicketOptions(topicID: 77, selfPlay: 1, selfPlayPrice: 29, products: [duo], seatProductsOpen: true)
        XCTAssertEqual(opened.map(\.id), ["pass", "p-8"])
    }

    func testProductQuoteWithoutABuyableTotalStaysUnknown() throws {
        let quote = try JSONDecoder().decode(TopicPurchaseProductQuote.self, from: Data(#"{"totalCashAmount":40,"availablePayModes":[2]}"#.utf8))
        let model = TopicPurchaseCheckout.present(.productReady(quote), people: 2, ticketName: "双人票", kind: .seatProduct, listedPrice: 40)
        XCTAssertNil(model.total)
        XCTAssertTrue(model.lines.isEmpty)
        XCTAssertTrue(model.refused)
    }

    func testUnlockStepsOnlyForAPaidSelfUseOrder() {
        let product = TopicPurchaseUnlockProduct(productID: 8, name: "双人票", productKind: 5, saleCity: "杭州",
                                                  topicTitles: [" 河边 ", ""], validityKind: 2, validDays: nil,
                                                  fixedValidTo: "2026-12-31 18:00", seatCount: 2)
        XCTAssertTrue(TopicPurchaseSeatUnlock.steps(product: nil, order: paid(kind: 1, registration: 4)).isEmpty)
        XCTAssertTrue(TopicPurchaseSeatUnlock.steps(product: product, order: nil).isEmpty)
        XCTAssertTrue(TopicPurchaseSeatUnlock.steps(product: product, order: TopicPurchaseUnlockOrder(statusLabel: "CREATED", fulfillmentKind: 1, primaryRegistrationID: 4)).isEmpty)
        XCTAssertTrue(TopicPurchaseSeatUnlock.steps(product: product, order: paid(kind: 2, registration: 4)).isEmpty)

        let steps = TopicPurchaseSeatUnlock.steps(product: product, order: paid(kind: 1, registration: 4))
        XCTAssertEqual(steps.map(\.id), ["pass", "themes", "dial", "seats"])
        XCTAssertEqual(steps[1].title, "1 个主题")
        XCTAssertEqual(steps[1].rows, ["河边"])
        XCTAssertEqual(steps[2].title, "有效至 2026.12.31")
        XCTAssertEqual(steps[3].inviteRegistrationID, 4)

        let noInvite = TopicPurchaseSeatUnlock.steps(product: product, order: paid(kind: nil, registration: 4))
        XCTAssertNil(noInvite.first { $0.id == "seats" }?.inviteRegistrationID)

        let noThemes = TopicPurchaseUnlockProduct(productID: 8, name: "单人", productKind: 1, saleCity: nil,
                                                   topicTitles: [], validityKind: 1, validDays: 7, fixedValidTo: nil, seatCount: 1)
        let solo = TopicPurchaseSeatUnlock.steps(product: noThemes, order: paid(kind: 1, registration: 1))
        XCTAssertEqual(solo.map(\.id), ["pass", "dial"])
        XCTAssertEqual(solo[1].title, "购买后 7 天内有效")
        XCTAssertFalse(solo.contains { $0.title.contains("0 个") })
    }

    func testMoneyMatchesTheMiniProgramTrimAndSubmitStaysOnTheExistingCreate() {
        XCTAssertEqual(TopicPurchaseMoney.yuan(29), "¥29")
        XCTAssertEqual(TopicPurchaseMoney.yuan(Decimal(string: "29.9")!), "¥29.9")
        XCTAssertEqual(TopicPurchaseMoney.yuan(Decimal(string: "12.35")!), "¥12.35")
        XCTAssertEqual(TopicPurchaseMoney.yuan(0), "¥0")
        XCTAssertEqual(TopicPurchaseMoney.yuan(Decimal(string: "0.01")!), "¥0.01")
        XCTAssertNil(TopicPurchaseMoney.yuan(-1))
        XCTAssertEqual(TopicPurchaseMoney.yuanOne(Decimal(string: "24.95")!), "¥25")
        XCTAssertEqual(TopicPurchaseCheckout.playerRefusal("quoteSign missing"), nil)
        XCTAssertEqual(TopicPurchaseCheckout.playerRefusal("价格没取到"), "价格没取到")

        XCTAssertTrue(TopicPurchaseSubmit.canUseExistingCreate(kind: .standard, quotePayAmount: 0, catalogPrice: 0, name: "林", mainlandMobile: "13800000000", consent: true, purchasesEnabled: false, paymentEnabled: false))
        XCTAssertFalse(TopicPurchaseSubmit.canUseExistingCreate(kind: .standard, quotePayAmount: 0, catalogPrice: 29, name: "林", mainlandMobile: "13800000000", consent: true, purchasesEnabled: false, paymentEnabled: false))
        XCTAssertFalse(TopicPurchaseSubmit.canUseExistingCreate(kind: .standard, quotePayAmount: nil, catalogPrice: 0, name: "林", mainlandMobile: "13800000000", consent: true, purchasesEnabled: true, paymentEnabled: true))
        XCTAssertFalse(TopicPurchaseSubmit.canUseExistingCreate(kind: .standard, quotePayAmount: 29, catalogPrice: 29, name: "林", mainlandMobile: "13800000000", consent: true, purchasesEnabled: false, paymentEnabled: false))
        XCTAssertTrue(TopicPurchaseSubmit.canUseExistingCreate(kind: .standard, quotePayAmount: 29, catalogPrice: 29, name: "林", mainlandMobile: "13800000000", consent: true, purchasesEnabled: true, paymentEnabled: true))
        XCTAssertFalse(TopicPurchaseSubmit.canUseExistingCreate(kind: .seatProduct, quotePayAmount: 29, catalogPrice: 29, name: "林", mainlandMobile: "13800000000", consent: true, purchasesEnabled: true, paymentEnabled: true))
        XCTAssertFalse(TopicPurchaseSubmit.canUseExistingCreate(kind: .standard, quotePayAmount: 0, catalogPrice: 0, name: "林", mainlandMobile: nil, consent: true, purchasesEnabled: false, paymentEnabled: false))
        XCTAssertEqual(TopicPurchaseParticipant(name: "林", phone: "+86 138-0000-0000").mainlandMobile, "13800000000")
        XCTAssertNil(TopicPurchaseParticipant(name: "林", phone: "12345").mainlandMobile)
    }

    private func decodeQuote(_ json: String) throws -> TopicPurchaseQuote {
        try JSONDecoder().decode(TopicPurchaseQuote.self, from: Data(json.utf8))
    }

    private func product(_ json: String) throws -> TopicPurchaseCatalogProduct {
        try JSONDecoder().decode(TopicPurchaseCatalogProduct.self, from: Data(json.utf8))
    }

    private func paid(kind: Int?, registration: Int) -> TopicPurchaseUnlockOrder {
        TopicPurchaseUnlockOrder(statusLabel: "PAID", fulfillmentKind: kind, primaryRegistrationID: registration)
    }

    // MARK: u3 all-in 1226: a refusal keeps only a short Chinese sentence

    func testPlayerRefusalKeepsOnlyAShortChineseSentence() {
        XCTAssertEqual(TopicPurchaseCheckout.playerRefusal(" 优惠码已过期 "), "优惠码已过期")
        XCTAssertNil(TopicPurchaseCheckout.playerRefusal("!!"))
        XCTAssertNil(TopicPurchaseCheckout.playerRefusal("No"))
        XCTAssertNil(TopicPurchaseCheckout.playerRefusal(String(repeating: "停", count: TopicPurchaseCheckout.playerRefusalLimit + 1)))
        XCTAssertNotNil(TopicPurchaseCheckout.playerRefusal(String(repeating: "停", count: TopicPurchaseCheckout.playerRefusalLimit)))
        XCTAssertNil(TopicPurchaseCheckout.playerRefusal("系统 error"))
    }

    /// Sent: a quote with a code. Back: HTTP 200 with another code and a Chinese sentence. Next: the page shows that sentence.
    func testQuoteRefusedByTheServerKeepsItsSentence() async throws {
        let client = try refusingClient(#"{"code":500,"msg":"该优惠码不适用于本主题"}"#, status: 200)
        let request = try TopicPurchaseQuoteRequest(ownerID: 7, promoCode: "SPRING")
        do {
            _ = try await client.quote(request, token: "token-1")
            XCTFail("a refusal is not a quote")
        } catch let failure as TopicPurchaseQuoteFailure {
            XCTAssertEqual(failure, .refused("该优惠码不适用于本主题"))
        }
    }

    /// Back: a refusal whose sentence names a field. Next: our own line, never the server's text.
    func testQuoteRefusalWithAFieldNameHasNoSentence() async throws {
        let client = try refusingClient(#"{"code":500,"msg":"quoteSign missing"}"#, status: 200)
        do {
            _ = try await client.quote(try TopicPurchaseQuoteRequest(ownerID: 7), token: "token-1")
            XCTFail("a refusal is not a quote")
        } catch let failure as TopicPurchaseQuoteFailure {
            XCTAssertEqual(failure, .refused(nil))
        }
    }

    /// Back: HTTP 503. Next: no answer, which is neither a refusal nor an invalid code; the player may retry.
    func testQuoteWithoutAnAnswerIsNotARefusal() async throws {
        let client = try refusingClient(#"{"msg":"优惠码无效"}"#, status: 503)
        do {
            _ = try await client.quote(try TopicPurchaseQuoteRequest(ownerID: 7, promoCode: "SPRING"), token: "token-1")
            XCTFail("no answer is not a quote")
        } catch let failure as TopicPurchaseQuoteFailure {
            XCTAssertEqual(failure, .failed)
        }
    }

    private func refusingClient(_ body: String, status: Int) throws -> TopicPurchaseQuoteClient {
        let configuration = try APIConfiguration(baseURL: XCTUnwrap(URL(string: "https://example.com/fixture/")))
        return TopicPurchaseQuoteClient(configuration: configuration, transport: TopicQuoteFixedTransport(body: Data(body.utf8), status: status))
    }
}

private struct TopicQuoteFixedTransport: HTTPTransport {
    let body: Data
    let status: Int
    func send(_ request: URLRequest) async throws -> (Data, Int) { (body, status) }
}
