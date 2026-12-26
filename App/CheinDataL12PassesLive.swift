import Foundation
import SwiftUI
import CheinRoute
import L12Passes

// Live data for the native passes lane (CheinUI `L12Passes`): market, pass detail, pass order, membership, theme
// library, gift claim / redeem code, pass reveal and 我的参与. It reads through the same Core readers the old
// `MPParityPass*Model` and `PlayerJourney*` screens used. Purchase, payment, refund and cancel writes are not added
// here (money stays off: `MPCommerceGate`); the only writes are the gift claim and the redeem code, through their
// existing Core sources.

@MainActor
enum L12PassesLiveRegistration {
    static func register(_ session: AppSession) {
        CheinData.register(L12PassesData.self, L12PassesLive(session: session))
        CheinData.register((any CheinPassEntryData).self, ApplePassEntryLive(session: session))
    }
}

@MainActor
final class L12PassesLive: L12PassesData {
    private weak var session: AppSession?
    /// MP `this._reqId` per gift token: made on the first tap and resent unchanged on every retry.
    private var giftRequestIDs: [String: String] = [:]
    /// MP redeem `_reqId`: one request id per typed code, reused on retry.
    private var codeRequestIDs: [String: String] = [:]

    init(session: AppSession) {
        self.session = session
    }

    var isSignedIn: Bool { session?.passReadToken() != nil }

    func requestSignIn() {
        PlayerJourneySignInBridge.shared.request()
    }

    // MARK: Market

    func market() async -> CheinLoad<L12LiveMarket> {
        guard let session, let reader = session.makePlatformPassReader() else { return .failed(message: "") }
        let token = session.passReadToken()
        let merchant = session.mpViewerIsMerchant
        do {
            let products = try await reader.productList(token: token)
            var orders: [PlatformPassOrder] = []
            var gifts = PlatformPassGifts.empty
            var passOrders: [PlatformPassSubscriptionOrder] = []
            var points: Double?
            var overview: PlatformPassOverview?
            if let token {
                orders = try await reader.orders(token: token)
                gifts = try await reader.gifts(token: token)
                passOrders = (try? await reader.passOrders(token: token)) ?? []
                if !merchant {
                    if let memberID = session.account?.id, memberID > 0 {
                        points = try? await reader.points(token: token, memberID: memberID)
                    } else {
                        points = try? await reader.points(token: token)
                    }
                    overview = try? await reader.overview(token: token, viewerIsMerchant: false)
                }
            }
            let redeem = await session.loadPassRedeemEnabled()
            var names: [String: String] = [:]
            for product in products where !product.name.isEmpty { names[product.id] = product.name }

            var rows: [L12LiveOrder] = passOrders.map(Self.passOrderRow)
            for order in orders {
                let row = order.row(nameByID: names)
                rows.append(L12LiveOrder(orderNo: order.orderNo, name: row.name, status: row.state,
                                         amount: row.amount.isEmpty ? "—" : MPParityBindings.moneyText(row.amount),
                                         date: row.time.isEmpty ? "—" : row.time, opensPassOrder: false))
            }
            let holding = overview?.holding
            let active = holding?.active ?? false
            var memberLine: String?
            if active, let left = holding?.daysRemaining {
                memberLine = cheinLiveText("chein.live.pass.activeDaysLeft \(left)")
            }
            return .loaded(L12LiveMarket(
                signedIn: token != nil,
                points: MPParityBindings.wholePoints(points),
                memberActive: active,
                memberLine: memberLine,
                purchasesEnabled: MPCommerceGate.purchasesEnabled,
                // Buyer walk 1122: an extra seat is bought from its original order, so it is not listed as on sale.
                products: products.filter { !$0.isExtraSeat }.map(Self.product),
                orders: rows,
                giftsSent: gifts.bought.map { Self.gift($0, names: names) },
                giftsReceived: gifts.received.map { Self.gift($0, names: names) },
                redeemEnabled: redeem))
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    // MARK: Pass detail

    func passDetail(productID: String) async -> CheinLoad<L12LivePassDetail> {
        guard let session, !productID.isEmpty, let reader = session.makePlatformPassReader() else {
            return .failed(message: "")
        }
        let token = session.passReadToken()
        do {
            // `GET /api/marketing/product/{id}` like the mini-program, so an off-sale or older product still opens.
            let product = try await reader.product(id: productID, token: token)
            let buy: L12LiveBuy
            if !MPCommerceGate.passesSoldOnIOS {
                // QA-218: no passes are sold on iOS, so a guest is never asked to sign in to buy one.
                buy = .unavailable(reason: appLocalized("mp.member.off", locale: Locale.current))
            } else if product.isExtraSeat {
                buy = .unavailable(reason: appLocalized("mp.pass.buy.extraSeat", locale: Locale.current))
            } else if token == nil {
                buy = .signIn
            } else {
                // Owner 2026-12-01 (v1 without IAP): no checkout, group quote or buy bar while purchases are off.
                buy = .purchasesOff
            }
            return .loaded(L12LivePassDetail(product: Self.product(product), buy: buy))
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    // MARK: Pass order

    func passOrder(orderNo: String) async -> CheinLoad<L12LivePassOrder> {
        guard PlatformPassSubscriptionOrder.orderNoAllowed(orderNo) else { return .empty }
        guard let session, let reader = session.makePlatformPassReader() else { return .failed(message: "") }
        guard let token = session.passReadToken() else {
            PlayerJourneySignInBridge.shared.request()
            return .failed(message: "")
        }
        do {
            let order = try await reader.passOrderDetail(orderNo: orderNo, token: token)
            return .loaded(Self.passOrder(order))
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    // MARK: Membership

    func membership() async -> CheinLoad<L12LiveMembership> {
        guard let session else { return .failed(message: "") }
        if session.mpViewerIsMerchant { return .loaded(Self.blocked("merchant")) }
        // Owner 2026-12-22: sold through Apple in the US only. Both ways in (the Me row, 购买通行证 on a route) show
        // only while the Apple pass is on sale (`ApplePassSnapshot.onSale`).
        if let apple = await ApplePassRuntime.shared(for: session).membership() { return .loaded(apple) }
        // Review 12-24: owned purchases stay readable in 1.0 (`ReviewedAreaSwitch.ownedPurchaseReads`). A pass bought
        // in the mini-program shows as the active page with its dates. Nothing else comes from the platform read: iOS
        // 1.0 sells no pass that way (App Store 3.1.1), so no plans, no price and no 通行证暂未开放.
        guard let reader = session.makePlatformPassReader() else { return .failed(message: "") }
        do {
            let overview = try await reader.overview(token: session.passReadToken(), viewerIsMerchant: false)
            return Self.ownedOnly(overview)
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    /// The platform read outside the Apple sale: an owned, active pass is the active page with its dates (no plans,
    /// `purchasesEnabled: false`); a merchant gets the merchant page; anything else is the failed state with 重试.
    static func ownedOnly(_ overview: PlatformPassOverview) -> CheinLoad<L12LiveMembership> {
        if overview.merchantBlocked { return .loaded(blocked("merchant")) }
        let holding = overview.holding
        guard holding.active else { return .failed(message: "") }
        let day = MPParityChinaClock.dotDay(holding.coverageEnd ?? holding.validTo)
        return .loaded(L12LiveMembership(
            pageState: "active", active: true, validTo: day.isEmpty ? nil : day,
            daysTotal: holding.daysTotal, daysRemaining: holding.daysRemaining,
            libraryCount: overview.libraryCount, plans: [], purchasesEnabled: false))
    }

    var passShop: L12PassShop? { session.map { ApplePassRuntime.shared(for: $0).shop } }

    // MARK: Library

    func library(kind: String) async -> CheinLoad<[L12LiveTheme]> {
        // Mini-program `market/library` reads the public catalog: no pass switch, no account view, no session needed.
        guard let session, let reader = session.makePlatformPassReader() else { return .failed(message: "") }
        let allowed: Set<String> = ["all", "city", "free"]
        let safeKind = allowed.contains(kind) ? kind : "all"
        do {
            let cards = try await reader.publicLibrary(kind: safeKind, token: session.passReadToken())
            if cards.isEmpty { return .empty }
            return .loaded(cards.map(Self.theme))
        } catch is CancellationError {
            return .loading
        } catch let reply as PlatformPassLibraryServerMessage {
            return .failed(message: reply.message)
        } catch {
            return .failed(message: "")
        }
    }

    // MARK: Gift claim and redeem code

    func claimGift(token giftToken: String) async -> L12LiveClaim {
        guard !giftToken.isEmpty, !giftToken.contains(".."), !giftToken.contains("://") else { return .missing }
        guard let session, let token = session.passReadToken() else {
            PlayerJourneySignInBridge.shared.request()
            return .signIn
        }
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else {
            return .failed(reason: MPParityBindings.giftClaimReason(nil))
        }
        let requestID = giftRequestIDs[giftToken] ?? PlatformPassGiftClaimSource.requestID()
        giftRequestIDs[giftToken] = requestID
        let source = PlatformPassGiftClaimSource(configuration: configuration, transport: session.composition.makeTransport())
        let outcome = await source.claim(giftToken: giftToken, requestID: requestID, token: token)
        switch outcome {
        case .claimed(let registrationID):
            giftRequestIDs[giftToken] = nil
            // MP goOrder: 查看 opens the registration the gift became (`data.registrationId`).
            return .claimedOpening(registrationID: registrationID, topicID: nil)
        case .missing:
            return .missing
        case .failed(let code):
            return .failed(reason: MPParityBindings.giftClaimReason(code))
        case .unknown:
            return .unknown
        }
    }

    func redeemEnabled() async -> Bool {
        guard let session, let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else { return false }
        // MP `loadCodeStatus` runs for guests too: the field shows, and 兑换 asks for sign-in.
        let token = session.token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        let source = ChannelRedeemSource(configuration: configuration, transport: session.composition.makeTransport())
        return await Self.redeemOpen(source, token: token) != false
    }

    /// The server's answer on redeem codes: true / false, nil when it did not answer (timeout, lost connection).
    /// Only a refusal by the app's own gate (`ChannelRedeemRefusal`) or the server's answer reads as closed, so no
    /// answer never shows 兑换暂不可用: the field stays and 兑换 reads 仍在确认 until the server answers.
    static func redeemOpen(_ source: ChannelRedeemSource, token: String?) async -> Bool? {
        do {
            return try await source.status(token: token)
        } catch is ChannelRedeemRefusal {
            return false
        } catch {
            return nil
        }
    }

    func redeemCode(_ code: String) async -> L12LiveClaim {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.utf8.count <= 64 else { return .failed(reason: nil) }
        guard let session, let token = session.token, AuthRequestBuilder.isValidToken(token) else {
            PlayerJourneySignInBridge.shared.request()
            return .signIn
        }
        guard let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else { return .unavailable }
        let source = ChannelRedeemSource(configuration: configuration, transport: session.composition.makeTransport())
        switch await Self.redeemOpen(source, token: token) {
        case .some(true): break
        case .some(false): return .unavailable
        case .none: return .unknown
        }
        let requestID = codeRequestIDs[trimmed] ?? source.makePlatformCodeRequestID()
        if let requestID { codeRequestIDs[trimmed] = requestID }
        do {
            let envelope = try await source.redeemPlatformCode(code: trimmed, token: token, requestID: requestID)
            if envelope.netFail { return .unknown }
            if envelope.ok {
                codeRequestIDs[trimmed] = nil
                // MP redeemCode: `data.topicIds` with exactly one id makes 去玩 open that theme.
                return .claimedOpening(registrationID: nil, topicID: Self.singleTopic(envelope.dataJSON))
            }
            let key = PlatformCodeRedeemPage.titleKey(for: envelope)
            return .failed(reason: appLocalized(String.LocalizationValue(key), locale: Locale.current))
        } catch is CancellationError {
            return .unknown
        } catch {
            return .unknown
        }
    }

    /// `ChannelRedeemResult.topicIds` of a redeem answer's `data`: the id when the list holds exactly one, else nil
    /// (a collection, an empty list or no list keeps 去玩 on the library).
    static func singleTopic(_ data: Data?) -> String? {
        guard let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = object["topicIds"] as? [Any], list.count == 1 else { return nil }
        let item: Any = list[0]
        if let text = item as? String { return text }
        if let number = item as? NSNumber, CFGetTypeID(number as CFTypeRef) != CFBooleanGetTypeID() {
            return number.stringValue
        }
        return nil
    }

    // MARK: Participation (我的参与)

    func participations() async -> CheinLoad<[L12LiveRecord]> {
        guard let session else { return .failed(message: "") }
        let reader = session.playerJourneyReader
        guard reader.isAuthenticated else {
            PlayerJourneySignInBridge.shared.request()
            return .failed(message: "")
        }
        do {
            let records = try await reader.participations()
            if records.isEmpty { return .empty }
            return .loaded(records.map { Self.record($0, canCancel: false) })
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    func participation(id: String) async -> CheinLoad<L12LiveRecord> {
        guard let session else { return .failed(message: "") }
        guard let number = Int(id), number > 0, String(number) == id else { return .empty }
        let reader = session.playerJourneyReader
        guard reader.isAuthenticated else {
            PlayerJourneySignInBridge.shared.request()
            return .failed(message: "")
        }
        do {
            let detail = try await reader.detail(id: number)
            let score: (topicID: Int, activityID: Int)? = ParticipationOrientScoreEntry.request(detail, accountID: session.account?.id)
            return .loaded(Self.record(detail.record, canCancel: detail.canCancel(), score: score))
        } catch is CancellationError {
            return .loading
        } catch {
            return .failed(message: "")
        }
    }

    /// 我的角色卡: MP participation-detail reads the registration (`api/registration/info`), keeps its theme only when
    /// the record is the viewer's own (`memberId`), then `_probeCharacter` (`GET api/play/character?topicId=`) shows
    /// the row when the card is created or has attributes. A failed read on either step hides the row.
    func characterCardTopic(recordID: String) async -> String? {
        guard let session else { return nil }
        guard let number = Int(recordID), number > 0, String(number) == recordID else { return nil }
        let reader = session.playerJourneyReader
        guard reader.isAuthenticated else { return nil }
        let viewer: Int? = session.account?.id
        guard let detail = try? await reader.detail(id: number) else { return nil }
        guard let topicID = Self.characterTopic(detail, viewerID: viewer) else { return nil }
        guard await session.probeCharacterCard(topicID: topicID) else { return nil }
        // An account switch while the two reads ran: the card belongs to the old viewer.
        guard session.account?.id == viewer else { return nil }
        return String(topicID)
    }

    /// 本次定向成绩: the app's score page (`OrientScoreDeepLinkScreen`, the reviewed `orient-score` deep link) for the
    /// ids `participation(id:)` put on the record. Ids that are not plain positive digits (activity: 0 or more) draw none.
    func orientScorePage(topicID: String, activityID: String) -> AnyView? {
        guard let session else { return nil }
        guard let topic = Int(topicID), topic > 0, String(topic) == topicID else { return nil }
        guard let activity = Int(activityID), activity >= 0, String(activity) == activityID else { return nil }
        return AnyView(OrientScoreDeepLinkScreen(session: session, topicID: topic, activityID: activity))
    }

    /// The registration's theme id (`ParticipationDetail.topicID`, the consistent owner rule), only for the viewer's
    /// own record (MP `character.exactId(info.memberId) !== reader.id` returns no entry).
    static func characterTopic(_ detail: ParticipationDetail, viewerID: Int?) -> Int? {
        guard let topicID = detail.topicID, topicID > 0 else { return nil }
        guard let member = detail.record.order.memberID, member > 0 else { return nil }
        if let viewerID, viewerID != member { return nil }
        return topicID
    }

    // MARK: Mapping

    private static func blocked(_ pageState: String) -> L12LiveMembership {
        L12LiveMembership(pageState: pageState, active: false, validTo: nil, daysTotal: nil, daysRemaining: nil,
                          libraryCount: nil, plans: [], purchasesEnabled: MPCommerceGate.purchasesEnabled)
    }

    private static func product(_ product: PlatformPassProduct) -> L12LiveProduct {
        let seats: String?
        let digits = product.seats.prefix { $0.isNumber }
        if let count = Int(digits), count > 1 { seats = product.seats } else { seats = nil }
        let price: String? = product.cashPrice.flatMap { $0.isFinite ? MPParityBindings.yuanFen(Int(($0 * 100).rounded())) : nil }
        return L12LiveProduct(
            id: product.id,
            kind: product.kind.isEmpty ? MPText.unknown : product.kind,
            city: product.city.isEmpty ? MPText.unknown : product.city,
            name: product.name.isEmpty ? MPText.unknown : product.name,
            validity: product.validity.isEmpty ? MPText.unknown : product.validity,
            seats: seats,
            price: price,
            points: MPParityBindings.wholePoints(product.pointsPrice),
            topics: product.topics,
            topicIDs: product.topicIDs,
            // The app has no gift purchase while purchases are off (`productCard` giftAllowed false).
            canGift: false,
            giftOnly: product.giftOnly)
    }

    private static func gift(_ gift: PlatformPassGift, names: [String: String]) -> L12LiveGift {
        let name = gift.name(nameByID: names)
        return L12LiveGift(id: gift.key, name: name.isEmpty ? gift.state : name, status: gift.state,
                           date: gift.time.isEmpty ? MPText.unknown : gift.time)
    }

    private static func passOrderRow(_ order: PlatformPassSubscriptionOrder) -> L12LiveOrder {
        let status = order.refundText.isEmpty ? order.stateText : order.refundText
        return L12LiveOrder(orderNo: order.orderNo, name: order.name, status: status,
                            amount: order.amount.isEmpty ? MPText.unknown : MPParityBindings.moneyText(order.amount),
                            date: order.time.isEmpty ? MPText.unknown : order.time, opensPassOrder: true)
    }

    private static func passOrder(_ order: PlatformPassSubscriptionOrder) -> L12LivePassOrder {
        var pageState: String
        switch order.status {
        case .pending: pageState = "pending"
        case .refunding: pageState = "refunding"
        case .refunded: pageState = "refunded"
        default: pageState = "normal"
        }
        var refundAmount: String?
        var refundTime: String?
        var rejectReason: String?
        switch order.refundDetail {
        case .refunded(let amount, let time)?:
            pageState = "refunded"
            refundAmount = amount.isEmpty ? nil : MPParityBindings.moneyText(amount)
            refundTime = time.isEmpty ? nil : time
        case .rejected(let reason, let time)?:
            pageState = "refund-rejected"
            rejectReason = reason.isEmpty ? nil : reason
            refundTime = time.isEmpty ? nil : time
        case nil:
            if !order.refundText.isEmpty, order.status == .paid { pageState = "refunding" }
        }
        return L12LivePassOrder(
            orderNo: order.orderNo,
            name: order.name,
            sub: order.sub,
            pageState: pageState,
            stateText: order.stateText,
            refundText: order.refundText.isEmpty ? nil : order.refundText,
            refundAmount: refundAmount,
            refundTime: refundTime,
            rejectReason: rejectReason,
            amount: order.amount.isEmpty ? MPText.unknown : MPParityBindings.moneyText(order.amount),
            paidAt: order.time.isEmpty ? nil : order.time,
            validTo: order.validTo.isEmpty ? nil : order.validTo)
    }

    private static func theme(_ card: PlatformPassLibraryCard) -> L12LiveTheme {
        let kind: Int
        switch card.productType {
        case 1: kind = 1
        case 2: kind = 2
        default: kind = 0
        }
        var detail = card.data
        if detail.isEmpty, let minutes = card.minuteCount { detail = cheinLiveText("chein.live.minutes \(minutes)") }
        return L12LiveTheme(
            id: card.id,
            title: card.title.isEmpty ? MPText.unknown : card.title,
            city: card.city,
            kind: kind,
            free: card.free,
            detail: detail,
            tags: card.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty },
            cover: card.cover)
    }

    private static func record(_ record: ParticipationRecord, canCancel: Bool,
                               score: (topicID: Int, activityID: Int)? = nil) -> L12LiveRecord {
        let order = record.order
        // QA-483: the order list's rule (MP `summarizeOrderState`), which knows the server's 通关.
        let now = Date()
        let code = record.listState(now: now)
        let finished = code == .completed
        let cancels = canCancel && record.offersCancel(now: now)
        let kind = record.isFreeExplore ? "explore" : (record.isTopic ? "topic" : "activity")
        let verified: Bool?
        if order.verificationStatus == 1 {
            verified = true
        } else if order.registrationStatus == 2, !finished { // MP: a finished play has no 未核销
            verified = false
        } else {
            verified = nil
        }
        // The server sends one URL, a comma or `;` list, or a JSON list: Core's reader takes all three.
        let cover: String = TopicChapterCards.imageList(record.cover).first ?? ""
        return L12LiveRecord(
            id: String(record.id),
            sourceID: record.sourceID.map { String($0) } ?? "",
            isTopic: record.isTopic,
            name: record.name ?? order.title ?? MPText.unknown,
            state: recordStateCode(record, code: code, now: now),
            kind: kind,
            date: recordDates(order),
            address: record.address ?? "",
            verified: verified,
            voucher: order.registrationStatus == 2,
            cover: cover,
            canCancel: cancels,
            scoreTopicID: score.map { String($0.topicID) } ?? "",
            scoreActivityID: score.map { String($0.activityID) } ?? "")
    }

    /// One word per order state on order-list and participation-list (MP mycanyu and order both call
    /// `summarizeOrderState`): where the order page has a finer word for a state (`L13LiveMap.statusTag`), the record
    /// carries it too. Same rule as `ProfileOrder.historyTagKey`; anything else is the plain state.
    static func recordStateCode(_ record: ParticipationRecord, code: OrderLifecycleState, now: Date) -> String {
        if record.isUnusedPass(now: now) { return "passReady" }
        switch record.history?.historyTagKey(now: now) {
        case "orderLifecycle.state.passEnded"?: return "passEnded"
        case "playerJourney.parity.state.activityCancelled"?: return "activityCancelled"
        case "profile.orderParity.refundApplication.review"?: return "refundReview"
        // QA-584: started with one tap; the order state stays `.notStarted`, so the record keeps its cancel row.
        case "orderLifecycle.state.inProgress"? where code == .notStarted: return "playStarted"
        default: return code.rawValue
        }
    }

    /// The record's days at the event's place when the server sends its zone (`OrderPlaceTime`), else as sent.
    static func recordDates(_ order: OrderLifecycleDetail) -> String {
        let place = order.placeTime
        return dateRange(OrderPlaceTime.wall(order.ownerStartDate, utc: place.startAtUtc, place)?.text ?? order.ownerStartDate,
                         OrderPlaceTime.wall(order.ownerEndDate, utc: place.endAtUtc, place)?.text ?? order.ownerEndDate)
    }

    /// "2026-12-14 10:00:00" → "12.14", the form of HTML ticketing-a/participation.js:11 (`01.03`); a range reads
    /// "12.14 – 12.16", with the dash of the HTML ranges (zzz-r2-1219f.js:197 `12.01 – 12.31`); unknown is empty.
    private static func dateRange(_ start: String?, _ end: String?) -> String {
        let from = monthDay(start)
        let to = monthDay(end)
        if from.isEmpty { return to }
        if to.isEmpty || to == from { return from }
        return "\(from) – \(to)"
    }

    private static func monthDay(_ raw: String?) -> String {
        guard let raw else { return "" }
        let day = raw.prefix(10)
        let parts = day.split(whereSeparator: { $0 == "-" || $0 == "/" || $0 == "." })
        guard parts.count == 3, parts[0].count == 4 else { return "" }
        return "\(parts[1]).\(parts[2])"
    }
}
