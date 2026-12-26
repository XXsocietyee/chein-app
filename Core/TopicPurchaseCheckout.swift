import Foundation

/// Topic purchase checkout, transcribed from the mini-program and kept off the payment switch.
///
/// Sources:
/// - `pages/topic/index/index.wxml` standard ticket sheet (单人票 / 双人票 / 小队票, 合计, 人均)
/// - `pages/topic/utils/topic-motion.js` `buyOptions` / `seatProductOptions`
/// - `pages/topic/utils/checkout-view.js` `checkoutView` (fee lines, pass cover, trust)
/// - `pages/topic/index/index.js` `_loadCheckoutFacts` (`POST /api/registration/quote`, ownerType 1)
/// - `pages/topic/components/cy/self-play-checkout/index.wxml` 确认订单, 优惠码, 参与人, 信任行
/// - `utils/commerce/pass-unlock-view.js` `unlockSteps`
///
/// The fee total is the quote's `payAmount` (or a seat product's `totalCashAmount`). A missing quote
/// stays unknown. This file does not create an order, choose a pay channel, or read the catalog price
/// as if it were the quote.
public enum TopicPurchaseQuotePhase: Equatable, Sendable {
    case missing
    case loading
    case ready(TopicPurchaseQuote)
    /// Seat-product cash quote (`/api/marketing/product/quote`). Nil total unless the server quote is buyable.
    case productReady(TopicPurchaseProductQuote)
    case refused(String?)
    case failed
}

/// `POST /api/registration/quote` body for a topic. No price, no ticket, no pay channel.
public struct TopicPurchaseQuoteRequest: Encodable, Equatable, Sendable {
    public let ownerID: Int
    public let promoCode: String?

    public init(ownerID: Int, promoCode: String? = nil) throws {
        guard ownerID > 0 else { throw APIError.invalidRequest }
        self.ownerID = ownerID
        if let promoCode {
            let code = promoCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard code.unicodeScalars.count <= 32 else { throw APIError.invalidRequest }
            self.promoCode = code.isEmpty ? nil : code
        } else {
            self.promoCode = nil
        }
    }

    private enum CodingKeys: String, CodingKey { case ownerType, ownerId, promoCode }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(1, forKey: .ownerType)
        try c.encode(ownerID, forKey: .ownerId)
        try c.encodeIfPresent(promoCode, forKey: .promoCode)
    }
}

/// Fields the topic checkout reads. Only JSON `true` counts for the boolean flags (mini-program `=== true`).
public struct TopicPurchaseQuote: Decodable, Equatable, Sendable {
    public let payAmount: Decimal?
    public let platformPassCovered: Bool
    public let coveredByPass: Bool
    public let memberDiscountYuan: Decimal?
    public let promoCodeApplied: Bool
    public let promoCode: String?
    public let promoDiscountYuan: Decimal?
    public let promoErrorMessage: String?
    public let refundableNow: Bool?
    public let refundPercentNow: Int?
    public let validToText: String?
    public let terms: [String]
    public let purchased: Bool
    public let quoteSign: String
    public let listAmount: Decimal?

    /// Pass covers this topic only when the server says so and the quoted payable is a known zero.
    public var passCoversAtZero: Bool {
        (platformPassCovered || coveredByPass) && payAmount == .zero
    }

    private enum CodingKeys: String, CodingKey {
        case payAmount, platformPassCovered, coveredByPass, memberDiscountYuan
        case promoCodeApplied, promoCode, promoDiscountYuan, promoErrorMsg, promoMsg
        case refundableNow, refundPercentNow, validToText, terms, purchased, quoteSign, listAmount, mkt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        payAmount = Self.nonNegative(RegistrationLenient.decimal(c, .payAmount))
        platformPassCovered = Self.flag(c, .platformPassCovered)
        let nested = ((try? c.decodeIfPresent(NestedPass.self, forKey: .mkt)) ?? nil)?.coveredByPass == true
        coveredByPass = Self.flag(c, .coveredByPass) || nested
        memberDiscountYuan = Self.nonNegative(RegistrationLenient.decimal(c, .memberDiscountYuan))
        promoCodeApplied = Self.flag(c, .promoCodeApplied)
        promoCode = RegistrationLenient.string(c, .promoCode)
        promoDiscountYuan = Self.nonNegative(RegistrationLenient.decimal(c, .promoDiscountYuan))
        promoErrorMessage = RegistrationLenient.string(c, .promoErrorMsg) ?? RegistrationLenient.string(c, .promoMsg)
        refundableNow = (try? c.decodeIfPresent(Bool.self, forKey: .refundableNow)) ?? nil
        refundPercentNow = Self.percent(c)
        validToText = RegistrationLenient.string(c, .validToText)
        terms = Self.terms(c)
        purchased = Self.flag(c, .purchased)
        quoteSign = RegistrationLenient.string(c, .quoteSign) ?? ""
        listAmount = Self.nonNegative(RegistrationLenient.decimal(c, .listAmount))
    }

    private struct NestedPass: Decodable {
        let coveredByPass: Bool
        private enum CodingKeys: String, CodingKey { case coveredByPass }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            coveredByPass = ((try? c.decodeIfPresent(Bool.self, forKey: .coveredByPass)) ?? nil) == true
        }
    }

    private static func flag<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> Bool {
        ((try? c.decodeIfPresent(Bool.self, forKey: key)) ?? nil) == true
    }

    private static func nonNegative(_ value: Decimal?) -> Decimal? {
        guard let value, value >= 0, !value.isNaN else { return nil }
        return value
    }

    private static func percent(_ c: KeyedDecodingContainer<CodingKeys>) -> Int? {
        if let value = RegistrationLenient.int(c, .refundPercentNow), (0...100).contains(value) { return value }
        return nil
    }

    private static func terms(_ c: KeyedDecodingContainer<CodingKeys>) -> [String] {
        if let rows = try? c.decodeIfPresent([String].self, forKey: .terms) {
            return rows.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        if let text = RegistrationLenient.string(c, .terms) { return [text] }
        return []
    }
}

/// Cash half of `/api/marketing/product/quote`, matching `product-order.js` `cashQuote`.
public struct TopicPurchaseProductQuote: Decodable, Equatable, Sendable {
    public let totalCashAmount: Decimal?
    public let quoteSign: String?
    public let quoteExpiresAt: Int?
    public let availablePayModes: [Int]
    public let cashUnavailableReason: String?

    public var buyableCashTotal: Decimal? {
        guard availablePayModes.contains(1), let totalCashAmount, let quoteSign, !quoteSign.isEmpty, quoteExpiresAt != nil else { return nil }
        return totalCashAmount
    }

    private enum CodingKeys: String, CodingKey {
        case totalCashAmount, quoteSign, quoteExpiresAt, availablePayModes, cashUnavailableReason, purchaseRouteReason
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        totalCashAmount = {
            let value = RegistrationLenient.decimal(c, .totalCashAmount)
            guard let value, value >= 0, !value.isNaN else { return nil }
            return value
        }()
        quoteSign = RegistrationLenient.string(c, .quoteSign)
        quoteExpiresAt = RegistrationLenient.int(c, .quoteExpiresAt)
        if let modes = try? c.decodeIfPresent([Int].self, forKey: .availablePayModes) {
            availablePayModes = modes
        } else {
            availablePayModes = []
        }
        cashUnavailableReason = RegistrationLenient.string(c, .cashUnavailableReason) ?? RegistrationLenient.string(c, .purchaseRouteReason)
    }
}

public enum TopicPurchaseBillKind: Equatable, Sendable {
    case ticket
    case promo
    case club
    case pass
}

public struct TopicPurchaseBillLine: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: TopicPurchaseBillKind
    /// Server label when the quote names one. Nil means the view uses the kind's catalog string.
    public let serverLabel: String?
    /// Nil for the pass line ("you can play"), which is not an amount.
    public let amount: Decimal?
    public let minus: Bool
}

public enum TopicPurchaseRefundTrust: Equatable, Sendable {
    case full
    case percent(Int)
    case notRefundable
}

public struct TopicPurchaseCheckoutModel: Equatable, Sendable {
    public let lines: [TopicPurchaseBillLine]
    /// Nil when the quote has not produced a payable amount. Never a catalog stand-in.
    public let total: Decimal?
    public let passCoversOrder: Bool
    public let people: Int
    public let refund: TopicPurchaseRefundTrust?
    public let deadlineText: String?
    public let noticeLines: [String]
    public let purchased: Bool
    public let showsPromo: Bool
    public let loading: Bool
    public let refused: Bool
    public let failed: Bool
    public let refusal: String?

    public var totalKnown: Bool { total != nil }
}

public enum TopicPurchaseTicketKind: Equatable, Sendable {
    case standard
    case seatProduct
}

/// One row of the standard ticket sheet. Prices here are catalog fields from the server, not the checkout quote.
public struct TopicPurchaseTicketOption: Equatable, Sendable, Identifiable {
    public let id: String
    public let kind: TopicPurchaseTicketKind
    public let name: String
    public let shortName: String
    public let people: Int
    public let listedPrice: Decimal?
    /// Server `perPersonCashPrice` only. Nil when the server did not send one (the client does not divide).
    public let perPersonPrice: Decimal?
    public let productID: Int?

    public var perPersonText: String? {
        guard let perPersonPrice, let text = TopicPurchaseMoney.yuanOne(perPersonPrice) else { return nil }
        return "人均 " + text
    }
}

public struct TopicPurchaseCatalogItem: Decodable, Equatable, Sendable {
    public let topicId: Int?
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        topicId = RegistrationLenient.int(c, .topicId)
    }
    private enum CodingKeys: String, CodingKey { case topicId }
}

/// One row of `GET /api/marketing/product/list`.
public struct TopicPurchaseCatalogProduct: Decodable, Equatable, Sendable {
    public let productId: Int
    public let productName: String
    public let purchaseRoute: Int?
    public let cashAvailable: Bool
    public let seatCount: Int?
    public let cashPrice: Decimal?
    public let perPersonCashPrice: Decimal?
    public let productKind: Int?
    public let items: [TopicPurchaseCatalogItem]

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let id = RegistrationLenient.int(c, .productId), id > 0 else { throw APIError.malformedResponse }
        productId = id
        productName = RegistrationLenient.string(c, .productName) ?? ""
        purchaseRoute = RegistrationLenient.int(c, .purchaseRoute)
        cashAvailable = ((try? c.decodeIfPresent(Bool.self, forKey: .cashAvailable)) ?? nil) == true
        seatCount = RegistrationLenient.int(c, .seatCount)
        cashPrice = Self.kept(RegistrationLenient.decimal(c, .cashPrice))
        perPersonCashPrice = Self.kept(RegistrationLenient.decimal(c, .perPersonCashPrice))
        productKind = RegistrationLenient.int(c, .productKind)
        items = (try? c.decodeIfPresent([TopicPurchaseCatalogItem].self, forKey: .items)) ?? []
    }

    private static func kept(_ value: Decimal?) -> Decimal? {
        guard let value, value >= 0, !value.isNaN else { return nil }
        return value
    }

    private enum CodingKeys: String, CodingKey {
        case productId, productName, purchaseRoute, cashAvailable, seatCount, cashPrice, perPersonCashPrice, productKind, items
    }
}

public enum TopicPurchaseCheckout {
    /// Fee lines for the 确认订单 card. `listedPrice` is ignored: it must not fill in for a missing quote.
    public static func present(_ phase: TopicPurchaseQuotePhase, people: Int, ticketName: String, kind: TopicPurchaseTicketKind, listedPrice _: Decimal? = nil) -> TopicPurchaseCheckoutModel {
        let people = max(1, people)
        switch phase {
        case .missing:
            return empty(people: people, kind: kind, loading: false, refused: false, failed: false, refusal: nil)
        case .loading:
            return empty(people: people, kind: kind, loading: true, refused: false, failed: false, refusal: nil)
        case .failed:
            return empty(people: people, kind: kind, loading: false, refused: false, failed: true, refusal: nil)
        case .refused(let message):
            return empty(people: people, kind: kind, loading: false, refused: true, failed: false, refusal: playerRefusal(message))
        case .productReady(let quote):
            guard let total = quote.buyableCashTotal else {
                return empty(people: people, kind: kind, loading: false, refused: true, failed: false, refusal: playerRefusal(quote.cashUnavailableReason))
            }
            return priced(total: total, people: people, ticketName: ticketName, kind: kind, passCovers: false, listAmount: nil,
                          memberDiscount: nil, promoApplied: false, refund: nil, deadline: nil, notice: [], purchased: false)
        case .ready(let quote):
            guard let pay = quote.payAmount else {
                return empty(people: people, kind: kind, loading: false, refused: false, failed: false, refusal: nil, purchased: quote.purchased)
            }
            let covers = quote.passCoversAtZero
            let discount = (!covers && (quote.memberDiscountYuan ?? 0) > 0) ? quote.memberDiscountYuan : nil
            return priced(total: pay, people: people, ticketName: ticketName, kind: kind, passCovers: covers,
                          listAmount: quote.listAmount ?? (covers ? quote.memberDiscountYuan : nil),
                          memberDiscount: discount, promoApplied: quote.promoCodeApplied,
                          refund: refund(quote), deadline: quote.validToText, notice: quote.terms, purchased: quote.purchased)
        }
    }

    /// `topic-motion.js` `buyOptions` for the self-play pass plus seat products. Session tickets stay on the session picker.
    public static func ticketOptions(topicID: Int, selfPlay: Int, selfPlayPrice: Decimal?, products: [TopicPurchaseCatalogProduct]) -> [TopicPurchaseTicketOption] {
        var out: [TopicPurchaseTicketOption] = []
        if selfPlay == 1, let selfPlayPrice, selfPlayPrice >= 0, !selfPlayPrice.isNaN {
            out.append(TopicPurchaseTicketOption(id: "pass", kind: .standard, name: "标准单人票", shortName: "标准单人票",
                                                  people: 1, listedPrice: selfPlayPrice, perPersonPrice: nil, productID: nil))
        }
        let seats = products.compactMap { seatOption(topicID: topicID, product: $0) }.sorted { $0.people < $1.people }
        out.append(contentsOf: seats)
        return out
    }

    /// 1.0: a seat product (双人票 / 小队票) can be chosen but never bought on this sheet: `TopicPurchaseSubmit.canUseExistingCreate`
    /// refuses `.seatProduct` and no product quote or product order is sent. So it is not listed, and the product list is
    /// not read at all. A build that opens seat products sets this and gets the list, or an error with 重试.
    public static let seatProductsOpen = false

    /// The rows the sheet shows: `ticketOptions`, without seat products while they cannot be bought.
    public static func listedTicketOptions(topicID: Int, selfPlay: Int, selfPlayPrice: Decimal?, products: [TopicPurchaseCatalogProduct],
                                           seatProductsOpen: Bool = TopicPurchaseCheckout.seatProductsOpen) -> [TopicPurchaseTicketOption] {
        let all = ticketOptions(topicID: topicID, selfPlay: selfPlay, selfPlayPrice: selfPlayPrice, products: products)
        if seatProductsOpen { return all }
        return all.filter { $0.kind == .standard }
    }

    /// Server sentences that contain field names or ids are not shown (`checkout-view.js` `playerText`).
    /// Only a Chinese sentence of at most 80 characters reaches the player; anything else gets our own line.
    public static let playerRefusalLimit = 80

    public static func playerRefusal(_ message: String?) -> String? {
        let text = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty, text.count <= playerRefusalLimit else { return nil }
        if text.range(of: "[A-Za-z0-9_]{3,}", options: .regularExpression) != nil { return nil }
        if text.range(of: "\\p{Han}", options: .regularExpression) == nil { return nil }
        let lowered = text.lowercased()
        if lowered.contains("exception") || lowered.contains("error") { return nil }
        return text
    }

    private static func seatOption(topicID: Int, product: TopicPurchaseCatalogProduct) -> TopicPurchaseTicketOption? {
        guard product.purchaseRoute == 1, product.cashAvailable, let seats = product.seatCount, seats >= 2,
              !product.productName.isEmpty, let price = product.cashPrice else { return nil }
        guard product.items.count == 1, product.items[0].topicId == topicID else { return nil }
        let tail = product.productName.split(separator: "·").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        let shortName = tail.isEmpty ? product.productName : tail
        return TopicPurchaseTicketOption(id: "p-\(product.productId)", kind: .seatProduct, name: product.productName,
                                          shortName: shortName, people: seats, listedPrice: price,
                                          perPersonPrice: product.perPersonCashPrice, productID: product.productId)
    }

    private static func refund(_ quote: TopicPurchaseQuote) -> TopicPurchaseRefundTrust? {
        if quote.refundableNow == true, let percent = quote.refundPercentNow, percent > 0 {
            return percent >= 100 ? .full : .percent(percent)
        }
        if quote.refundableNow == false { return .notRefundable }
        return nil
    }

    private static func empty(people: Int, kind: TopicPurchaseTicketKind, loading: Bool, refused: Bool, failed: Bool, refusal: String?, purchased: Bool = false) -> TopicPurchaseCheckoutModel {
        TopicPurchaseCheckoutModel(lines: [], total: nil, passCoversOrder: false, people: people, refund: nil, deadlineText: nil,
                                   noticeLines: [], purchased: purchased, showsPromo: kind == .standard && !purchased,
                                   loading: loading, refused: refused, failed: failed, refusal: refusal)
    }

    private static func priced(total: Decimal, people: Int, ticketName: String, kind: TopicPurchaseTicketKind, passCovers: Bool,
                               listAmount: Decimal?, memberDiscount: Decimal?, promoApplied: Bool, refund: TopicPurchaseRefundTrust?,
                               deadline: String?, notice: [String], purchased: Bool) -> TopicPurchaseCheckoutModel {
        var lines: [TopicPurchaseBillLine] = []
        // The ticket line is a server amount. A discount is shown only beside a server list amount,
        // so a pay-only quote is not turned into a made-up pre-discount price.
        let ticketAmount = listAmount ?? total
        lines.append(TopicPurchaseBillLine(id: "ticket", kind: .ticket, serverLabel: ticketName, amount: ticketAmount, minus: false))
        if listAmount != nil, let memberDiscount, memberDiscount > 0 {
            lines.append(TopicPurchaseBillLine(id: promoApplied ? "promo" : "club", kind: promoApplied ? .promo : .club,
                                                serverLabel: nil, amount: memberDiscount, minus: true))
        }
        if passCovers {
            lines.append(TopicPurchaseBillLine(id: "pass", kind: .pass, serverLabel: nil, amount: nil, minus: true))
        }
        return TopicPurchaseCheckoutModel(lines: lines, total: total, passCoversOrder: passCovers, people: people, refund: refund,
                                           deadlineText: deadline, noticeLines: notice, purchased: purchased,
                                           showsPromo: kind == .standard && !passCovers && !purchased,
                                           loading: false, refused: false, failed: false, refusal: nil)
    }
}

/// `utils/money-format.js` `yuan` / `yuanTrim` / `yuanOne`. Whole yuan has no decimals.
public enum TopicPurchaseMoney {
    public static func yuan(_ amount: Decimal) -> String? {
        guard amount >= 0, !amount.isNaN else { return nil }
        var value = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        let cents = NSDecimalNumber(decimal: rounded).multiplying(by: NSDecimalNumber(value: 100)).intValue
        if cents == 0 { return "¥0" }
        let body: String
        if cents % 100 == 0 {
            body = String(cents / 100)
        } else if cents % 10 == 0 {
            body = "\(cents / 100).\((cents % 100) / 10)"
        } else {
            body = String(format: "%d.%02d", cents / 100, cents % 100)
        }
        return "¥" + body
    }

    public static func yuanOne(_ amount: Decimal) -> String? {
        guard amount >= 0, !amount.isNaN else { return nil }
        var value = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 1, .plain)
        return yuan(rounded)
    }
}

public struct TopicPurchaseParticipant: Equatable, Sendable {
    public let name: String
    public let phone: String
    public init(name: String, phone: String) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.phone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The 11-digit mobile `TopicSelfPlayIntent` already requires. A bound `+86` number is unwrapped; anything else stays unbound.
    public var mainlandMobile: String? {
        let digits = phone.filter(\.isNumber)
        let body = (digits.count == 13 && digits.hasPrefix("86")) ? String(digits.dropFirst(2)) : digits
        guard body.range(of: "^1[0-9]{10}$", options: .regularExpression) != nil else { return nil }
        return body
    }
}

/// `pass-unlock-view.js` `unlockSteps`. No fact, no step. Gift orders and unpaid orders produce none.
public struct TopicPurchaseUnlockProduct: Equatable, Sendable {
    public let productID: Int
    public let name: String
    public let productKind: Int?
    public let saleCity: String?
    public let topicTitles: [String]
    public let validityKind: Int?
    public let validDays: Int?
    public let fixedValidTo: String?
    public let seatCount: Int?
    public init(productID: Int, name: String, productKind: Int?, saleCity: String?, topicTitles: [String],
                validityKind: Int?, validDays: Int?, fixedValidTo: String?, seatCount: Int?) {
        self.productID = productID
        self.name = name
        self.productKind = productKind
        self.saleCity = saleCity
        self.topicTitles = topicTitles
        self.validityKind = validityKind
        self.validDays = validDays
        self.fixedValidTo = fixedValidTo
        self.seatCount = seatCount
    }
}

public struct TopicPurchaseUnlockOrder: Equatable, Sendable {
    public let statusLabel: String
    public let fulfillmentKind: Int?
    public let primaryRegistrationID: Int?
    public init(statusLabel: String, fulfillmentKind: Int?, primaryRegistrationID: Int?) {
        self.statusLabel = statusLabel
        self.fulfillmentKind = fulfillmentKind
        self.primaryRegistrationID = primaryRegistrationID
    }
}

public struct TopicPurchaseUnlockStep: Equatable, Sendable, Identifiable {
    public let id: String
    public let eyebrow: String
    public let title: String
    public let line: String?
    public let rows: [String]
    public let inviteRegistrationID: Int?
}

public enum TopicPurchaseSeatUnlock {
    public static let maxRows = 4
    public static let maxLinks = 8

    public static func steps(product: TopicPurchaseUnlockProduct?, order: TopicPurchaseUnlockOrder?) -> [TopicPurchaseUnlockStep] {
        guard let product, product.productID > 0, let order, order.statusLabel == "PAID", order.fulfillmentKind != 2 else { return [] }
        var steps: [TopicPurchaseUnlockStep] = []
        let kind = kindText(product.productKind)
        let line = [kind, product.saleCity?.trimmingCharacters(in: .whitespacesAndNewlines)].compactMap { value -> String? in
            guard let value, !value.isEmpty else { return nil }
            return value
        }.joined(separator: " · ")
        steps.append(TopicPurchaseUnlockStep(id: "pass", eyebrow: "已到账", title: product.name, line: line.isEmpty ? nil : line, rows: [], inviteRegistrationID: nil))
        let titles = product.topicTitles.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if !titles.isEmpty {
            steps.append(TopicPurchaseUnlockStep(id: "themes", eyebrow: "可玩主题", title: "\(titles.count) 个主题", line: nil,
                                                  rows: Array(titles.prefix(maxRows)), inviteRegistrationID: nil))
        }
        if let dial = validityLine(product) {
            steps.append(TopicPurchaseUnlockStep(id: "dial", eyebrow: "有效期", title: dial, line: nil, rows: [], inviteRegistrationID: nil))
        }
        if let seats = product.seatCount, seats > 1 {
            let reg = order.primaryRegistrationID
            let invite = (order.fulfillmentKind == 1 && (reg ?? 0) > 0) ? reg : nil
            steps.append(TopicPurchaseUnlockStep(id: "seats", eyebrow: "同行", title: "\(seats) 人可用", line: nil,
                                                  rows: (0..<min(seats, maxLinks)).map { "\($0 + 1)" }, inviteRegistrationID: invite))
        }
        return steps
    }

    public static func faceText(saleCity: String?, productKind: Int?) -> String {
        let city = saleCity?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !city.isEmpty { return city }
        return kindText(productKind)
    }

    private static func kindText(_ kind: Int?) -> String {
        switch kind {
        case 1: return "单关票"
        case 2: return "城市包"
        case 3: return "时限通票"
        case 4: return "固定期年卡"
        case 5: return "团体票"
        case 6: return "学校团体票"
        case 7: return "礼品通行证"
        case 8: return "加座"
        default: return ""
        }
    }

    private static func validityLine(_ product: TopicPurchaseUnlockProduct) -> String? {
        switch product.validityKind {
        case 1, 3:
            guard let days = product.validDays, days > 0 else { return nil }
            return (product.validityKind == 3 ? "首次游玩起 " : "购买后 ") + "\(days) 天内有效"
        case 2:
            let raw = product.fixedValidTo?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard raw.count >= 10 else { return nil }
            let day = raw.prefix(10).replacingOccurrences(of: "-", with: ".")
            guard day.count == 10 else { return nil }
            return "有效至 " + day
        default:
            return nil
        }
    }
}

/// Reads the topic quote and the public product list. Does not create an order or call a pay route.
public struct TopicPurchaseQuoteClient {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport

    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration
        self.transport = transport
    }

    public func quote(_ request: TopicPurchaseQuoteRequest, token: String) async throws -> TopicPurchaseQuote {
        let http = try jsonRequest("api/registration/quote", value: request, token: token)
        return try await execute(http)
    }

    public func products(token: String?) async throws -> [TopicPurchaseCatalogProduct] {
        guard var parts = URLComponents(url: configuration.baseURL.appendingPathComponent("api/marketing/product/list"), resolvingAgainstBaseURL: false) else {
            throw APIError.invalidRequest
        }
        parts.queryItems = [URLQueryItem(name: "limit", value: "50")]
        guard let url = parts.url else { throw APIError.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token {
            guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
            request.setValue(token, forHTTPHeaderField: "Authorization")
        }
        let (data, status) = try await transport.send(request)
        guard (200..<300).contains(status) else { throw TopicPurchaseQuoteFailure.failed }
        let envelope = try JSONDecoder().decode(RegistrationResponse<[ProductBox]>.self, from: data)
        return envelope.data.compactMap(\.product)
    }

    /// A catalog row without a product id is skipped. One bad row does not drop the rest of the list.
    private struct ProductBox: Decodable {
        let product: TopicPurchaseCatalogProduct?
        init(from decoder: Decoder) throws {
            product = try? TopicPurchaseCatalogProduct(from: decoder)
        }
    }

    private func jsonRequest<Value: Encodable>(_ path: String, value: Value, token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        request.httpBody = try encoder.encode(value)
        return request
    }

    private func execute(_ request: URLRequest) async throws -> TopicPurchaseQuote {
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        guard (200..<300).contains(status) else { throw TopicPurchaseQuoteFailure.failed }
        do {
            return try JSONDecoder().decode(RegistrationResponse<TopicPurchaseQuote>.self, from: data).data
        } catch let failure as RegistrationResponseFailure {
            throw TopicPurchaseQuoteFailure.refused(TopicPurchaseCheckout.playerRefusal(failure.message))
        } catch {
            throw TopicPurchaseQuoteFailure.failed
        }
    }
}

public enum TopicPurchaseQuoteFailure: Error, Equatable {
    case refused(String?)
    case failed
}

/// Whether the checkout may call the existing registration create. It never opens a new pay route.
/// A payable amount has to equal the catalog price the create already checks, and a positive amount
/// stays behind both v1 switches. A pass that quotes ¥0 against a priced topic does not create an order.
public enum TopicPurchaseSubmit {
    public static func canUseExistingCreate(kind: TopicPurchaseTicketKind, quotePayAmount: Decimal?, catalogPrice: Decimal?, name: String, mainlandMobile: String?, consent: Bool, purchasesEnabled: Bool, paymentEnabled: Bool) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard kind == .standard, consent, !trimmedName.isEmpty, mainlandMobile != nil else { return false }
        guard let quotePayAmount, let catalogPrice, quotePayAmount == catalogPrice else { return false }
        if quotePayAmount > 0 { return purchasesEnabled && paymentEnabled }
        return quotePayAmount == .zero
    }
}
