import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

// The platform pass sold through Apple (owner 2026-12-22). Agreement: chengyin docs/api/apple-pass.md.
// This file has no StoreKit: the reads, the delivery call and the rules. `ApplePassDesk` runs them;
// `App/ApplePassStoreKitStore.swift` is the StoreKit side.
//
// `ReleaseCommerce.v1NoPurchase` is not read or changed here: it still closes every other kind of payment.

/// The country rule. The app sells the pass only where Apple's storefront is on this list (three-letter codes).
public enum ApplePassStorefronts {
    /// On in Release. China and every other country stay closed, whatever the server answers.
    public static let sold: Set<String> = ["USA"]

    public static func sells(_ storefront: String?) -> Bool {
        guard let storefront else { return false }
        return sold.contains(storefront)
    }
}

/// Which Apple transactions belong to the pass. What is on sale always comes from the server; the two agreed ids only
/// recognise a payment while the server's list is not read yet. Creator goods keep their own listener and their own ids.
public enum ApplePassProducts {
    public static let agreed: Set<String> = [
        "com.chengyinhub.chengyinApp.pass.month",
        "com.chengyinhub.chengyinApp.pass.year"
    ]

    public static func isPass(_ productID: String, offer: ApplePassOffer?) -> Bool {
        agreed.contains(productID) || offer?.products.contains { $0.productID == productID } == true
    }
}

public struct ApplePassOfferProduct: Equatable, Sendable {
    public let planCode: String
    public let productID: String
    public let validDays: Int?

    public init(planCode: String, productID: String, validDays: Int?) {
        self.planCode = planCode
        self.productID = productID
        self.validDays = validDays
    }
}

/// The `apple` field of `GET /api/platform-pass`.
public struct ApplePassOffer: Equatable, Sendable {
    public let available: Bool
    public let reasonCode: String?
    /// Fixed per member; sent only to a signed-in member.
    public let accountCode: UUID?
    public let products: [ApplePassOfferProduct]

    public init(available: Bool, reasonCode: String? = nil, accountCode: UUID?, products: [ApplePassOfferProduct]) {
        self.available = available
        self.reasonCode = reasonCode
        self.accountCode = accountCode
        self.products = products
    }

    /// Nil when the server does not know the field yet. `available` counts only as a real JSON `true`.
    static func decode(_ value: Any?) -> ApplePassOffer? {
        guard let object = PlatformPassJSON.dictionary(value) else { return nil }
        let products = PlatformPassJSON.array(object["products"]).compactMap { row -> ApplePassOfferProduct? in
            guard let plan = PlatformPassJSON.text(row["planCode"]), let id = PlatformPassJSON.text(row["productId"]) else { return nil }
            return ApplePassOfferProduct(planCode: plan, productID: id, validDays: PlatformPassJSON.int(row["validDays"]))
        }
        return ApplePassOffer(available: PlatformPassJSON.flag(object["available"]),
                              reasonCode: PlatformPassJSON.text(object["reasonCode"]),
                              accountCode: PlatformPassJSON.text(object["appAccountToken"]).flatMap(UUID.init(uuidString:)),
                              products: products)
    }
}

public struct ApplePassRead: Equatable, Sendable {
    public let overview: PlatformPassOverview
    public let offer: ApplePassOffer?

    public init(overview: PlatformPassOverview, offer: ApplePassOffer?) {
        self.overview = overview
        self.offer = offer
    }
}

public enum ApplePassGrant: String, Equatable, Sendable {
    case active = "ACTIVE"
    case expired = "EXPIRED"
    case revoked = "REVOKED"
}

public enum ApplePassRefusal: Equatable, Sendable {
    case otherAccount
    case invalid
    case sandboxNotAllowed
    case disabled
    /// The server could not decide now, did not answer, or answered something this version does not know.
    case temporary
    case signedOut

    static func reason(_ code: String?) -> ApplePassRefusal {
        switch code {
        case "APPLE_PASS_OTHER_ACCOUNT": return .otherAccount
        case "APPLE_TRANSACTION_INVALID": return .invalid
        case "APPLE_SANDBOX_NOT_ALLOWED": return .sandboxNotAllowed
        case "APPLE_PASS_DISABLED": return .disabled
        default: return .temporary
        }
    }
}

/// The server's answer to one delivered transaction.
public enum ApplePassAnswer: Equatable, Sendable {
    case granted(ApplePassGrant, validTo: String?)
    case refused(ApplePassRefusal)

    /// A transaction is finished only after one of the three states. No refusal and no missing answer finishes it.
    public var finishesTransaction: Bool {
        if case .granted = self { return true }
        return false
    }
}

/// The two requests of the agreement. Nothing else can be sent with this client.
public struct ApplePassClient: Sendable {
    public static let readPath = "api/platform-pass"
    public static let deliveryPath = "api/platform-pass/apple/transactions"

    private let configuration: APIConfiguration
    private let transport: any HTTPTransport

    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration
        self.transport = transport
    }

    /// `GET /api/platform-pass?storefront=USA`. Sent only for a storefront on the app's list. Sign-in is optional.
    public func read(storefront: String, token: String?) async throws -> ApplePassRead {
        guard ApplePassStorefronts.sells(storefront) else { throw APIError.notConfigured }
        if let token, !AuthRequestBuilder.isValidToken(token) { throw APIError.invalidRequest }
        var parts = URLComponents(url: url(Self.readPath), resolvingAgainstBaseURL: false)
        parts?.queryItems = [URLQueryItem(name: "storefront", value: storefront)]
        guard let url = parts?.url else { throw APIError.invalidRequest }
        let (bytes, status) = try await transport.send(request(url, method: "GET", token: token))
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let object = try PlatformPassJSON.object(bytes)
        guard PlatformPassJSON.isBizOK(object) else { throw APIError.businessCode(PlatformPassJSON.code(object["code"]) ?? -1) }
        guard let data = PlatformPassJSON.dictionary(PlatformPassJSON.dataValue(object)) else { throw APIError.malformedResponse }
        return ApplePassRead(overview: try PlatformPassOverview.decode(data), offer: ApplePassOffer.decode(data["apple"]))
    }

    /// `POST /api/platform-pass/apple/transactions`. Never throws: no answer is `.temporary`, so the payment stays open.
    public func deliver(signedTransaction: String, token: String) async -> ApplePassAnswer {
        guard !signedTransaction.isEmpty, AuthRequestBuilder.isValidToken(token),
              let body = try? JSONSerialization.data(withJSONObject: ["signedTransactionInfo": signedTransaction]) else {
            return .refused(.temporary)
        }
        var post = request(url(Self.deliveryPath), method: "POST", token: token)
        post.setValue("application/json", forHTTPHeaderField: "Content-Type")
        post.httpBody = body
        guard let (bytes, status) = try? await transport.send(post) else { return .refused(.temporary) }
        return Self.answer(bytes, status: status)
    }

    /// Refusals come as an HTTP status or as `code` in a 200 reply; `reasonCode` decides in both cases.
    static func answer(_ bytes: Data, status: Int) -> ApplePassAnswer {
        if status == 401 { return .refused(.signedOut) }
        guard let object = try? PlatformPassJSON.object(bytes) else { return .refused(.temporary) }
        let data = PlatformPassJSON.dictionary(PlatformPassJSON.dataValue(object))
        guard (200..<300).contains(status), PlatformPassJSON.isBizOK(object) else {
            if PlatformPassJSON.code(object["code"]) == 401 { return .refused(.signedOut) }
            return .refused(.reason(PlatformPassJSON.text(object["reasonCode"]) ?? PlatformPassJSON.text(data?["reasonCode"])))
        }
        guard let data, let grant = PlatformPassJSON.text(data["state"]).flatMap(ApplePassGrant.init(rawValue:)) else {
            return .refused(.temporary)
        }
        let holding = PlatformPassJSON.dictionary(data["holding"])
        let until = PlatformPassJSON.text(holding?["coverageEnd"]) ?? PlatformPassJSON.text(holding?["validTo"])
            ?? PlatformPassJSON.text(data["validTo"])
        return .granted(grant, validTo: until)
    }

    private func url(_ path: String) -> URL {
        path.split(separator: "/").reduce(configuration.baseURL) { $0.appendingPathComponent(String($1)) }
    }

    private func request(_ url: URL, method: String, token: String?) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        request.httpShouldHandleCookies = false
        if let token { request.setValue(token, forHTTPHeaderField: "Authorization") }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }
}

/// Who is looking. `key` changes with the account, so an answer never lands on another member.
public enum ApplePassViewer: Equatable, Sendable {
    case signedOut
    case merchant
    case player(key: String)
}

public struct ApplePassStoreProduct: Equatable, Sendable {
    public let id: String
    /// Apple's own price text, shown unchanged.
    public let priceText: String

    public init(id: String, priceText: String) {
        self.id = id
        self.priceText = priceText
    }
}

/// One plan the member can buy now.
public struct ApplePassPlan: Equatable, Sendable {
    public let code: String
    public let productID: String
    public let priceText: String
    public let validDays: Int?

    public init(code: String, productID: String, priceText: String, validDays: Int?) {
        self.code = code
        self.productID = productID
        self.priceText = priceText
        self.validDays = validDays
    }
}

/// Why the pass is not sold here and now. No case shows a price or a buy button.
public enum ApplePassClosed: Equatable, Sendable {
    case storefront
    case merchant
    case server
    case signedOut
    case productMissing
}

/// The five conditions of the agreement ("Rules for the app" 1), in one place.
public enum ApplePassSale: Equatable, Sendable {
    case closed(ApplePassClosed)
    case open([ApplePassPlan])

    public static func decide(storefront: String?, viewer: ApplePassViewer, offer: ApplePassOffer?,
                              products: [ApplePassStoreProduct]) -> ApplePassSale {
        guard ApplePassStorefronts.sells(storefront) else { return .closed(.storefront) }
        if viewer == .merchant { return .closed(.merchant) }
        guard let offer, offer.available, !offer.products.isEmpty else { return .closed(.server) }
        guard case .player = viewer else { return .closed(.signedOut) }
        // Without the member's code a payment could not be matched to the account.
        guard offer.accountCode != nil else { return .closed(.server) }
        let prices = Dictionary(products.map { ($0.id, $0.priceText) }, uniquingKeysWith: { first, _ in first })
        let plans = offer.products.compactMap { product -> ApplePassPlan? in
            guard let price = prices[product.productID], !price.isEmpty else { return nil }
            return ApplePassPlan(code: product.planCode, productID: product.productID, priceText: price, validDays: product.validDays)
        }
        return plans.isEmpty ? .closed(.productMissing) : .open(plans)
    }
}

/// One verified Apple transaction, without StoreKit types.
public struct ApplePassTransaction: Equatable, Sendable {
    public let id: UInt64
    public let productID: String
    public let accountCode: UUID?
    /// Apple's signed form, sent to the server unchanged.
    public let signed: String

    public init(id: UInt64, productID: String, accountCode: UUID?, signed: String) {
        self.id = id
        self.productID = productID
        self.accountCode = accountCode
        self.signed = signed
    }

    /// The automatic sending skips a transaction that carries another member's code. One without any code belongs to
    /// the first signed-in member who sends it (server rule 5), so it is sent.
    public func sendsAutomatically(for accountCode: UUID?) -> Bool {
        guard let mine = accountCode else { return false }
        return self.accountCode == nil || self.accountCode == mine
    }
}
