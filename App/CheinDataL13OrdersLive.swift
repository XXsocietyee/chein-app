import Foundation
import CheinDesign
import CheinRoute
import L05Journey
import L13Orders
import L19Games

/// Live data for the L13 pages (我的订单 / 订单详情 / 取消并退款 / 票夹 / 入场码 / 优惠券 / 出示核销码).
/// Built from the same AppSession readers and reviewed services as the old screens:
/// - orders: `ownedOrderReader` (`ProfileOrdersView` / `ProfileOrderDetailView`), state from `historyState()`;
/// - cancel / cancel-refund: `OrderLifecycleCoordinator` fenced by `OwnedOrderLifecycleReader` and the session's
///   reviewed write factory (`OwnedOrdersLifecycleHost`), so every existing gate still applies;
/// - tickets: `ticketWalletReader` (`SessionTicketWalletHost`), MP 票夹 rule F13 (`isWalletUsable` / `isRefunding`);
/// - entry codes: `makeVerificationCodeCoordinator` (`api/verify/dyncode/issue`), memory only;
/// - coupons: `accountCollectionReader` (`AccountCollectionCouponsView`);
/// - coupon redeem code: `makeCouponCodeCoordinator` (`CouponCodeView`), permits / polling / QR, memory only.
@MainActor
final class L13OrdersLive: L13OrdersData {
    private weak var session: AppSession?
    private var lifecycle: OrderLifecycleCoordinator?
    private var lifecycleIdentity: ProfileReadIdentity?
    /// The server's answer to the last refund per order that came back done (memory only).
    private var receipts: [String: L13RefundReceipt] = [:]
    /// The last order read per id, so the explore-completion read is gated on the server's own order facts.
    private var readOrders: [String: ProfileOrder] = [:]
    /// The tickets of the last own wallet read and whose they are, for the team rows read after them (`walletTeams`).
    private var heldTickets: (rows: [TicketWalletTicket], accountID: Int, market: String)?

    /// The last cancel, refund or quote on the one lifecycle coordinator; the next one waits for it (`oneAtATime`).
    private var lifecycleTail: Task<Void, Never>?

    init(session: AppSession) {
        self.session = session
    }

    /// The coordinator shows one order: a second `load` during a cancel drops the first one's answer. One after the
    /// other, in the order asked. Runs to its end also when the page leaves.
    private func oneAtATime<Value: Sendable>(_ work: @escaping @MainActor () async -> Value) async -> Value {
        let before: Task<Void, Never>? = lifecycleTail
        let task = Task { @MainActor () -> Value in
            await before?.value
            return await work()
        }
        lifecycleTail = Task { @MainActor in _ = await task.value }
        return await task.value
    }

    // MARK: Access

    var access: L13Access {
        guard let session, session.account != nil, session.token != nil else { return .signedOut }
        // MP order.js:20-21: a merchant's 我的订单 is 我的项目 (MERCHANT scope).
        if PlayerLaunch.merchantCenterEnabled, session.account?.effectiveRole == "merchant" { return .noPermission }
        return .allowed
    }

    /// 申请开票 on order-detail: only where the invoice pages would open (the same presentation `L14WalletLive`
    /// reads; nil off the China market, without the reviewed approval or signed out).
    var invoicesOpen: Bool {
        guard let session, session.account != nil else { return false }
        return session.makeInvoiceLaunchPresentation() != nil
    }

    // MARK: Orders

    func orders() async -> CheinLoad<[L13Order]> {
        guard let session else { return .failed(message: L13LiveText.unavailable) }
        let reader = session.ownedOrderReader
        do {
            var rows: [ProfileOrder] = []
            var page = 1
            // Paged like 我的订单 (`scene-member-order-history`), bounded so a bad `total` cannot loop.
            while page <= 30 {
                let next = try await reader.profileOrderHistory(pageNum: page)
                rows.append(contentsOf: next.rows)
                if !next.hasMore { break }
                page += 1
            }
            if rows.isEmpty { return .empty }
            let now = Date()
            let mapped: [L13Order] = rows.map { L13LiveMap.order($0, now: now) }
            return .loaded(mapped)
        } catch {
            return .failed(message: L13LiveText.message(error))
        }
    }

    func order(id: String) async -> CheinLoad<L13Order> {
        guard let session, let number = Int(id), number > 0 else { return .failed(message: L13LiveText.unavailable) }
        do {
            let row = try await session.ownedOrderReader.profileOrder(id: number)
            guard row.id == number else { return .failed(message: L13LiveText.unavailable) }
            readOrders[id] = row
            var order = L13LiveMap.order(row, now: Date())
            // batch 28: 管理席位 opens the native lobby by the old order detail's rule (`seatsOpen`), only where it can open.
            if row.seatsOpen, let seats = CheinData.resolve(L05JourneySeatsData.self) as? L05JourneySeatsLive, seats.opens {
                order.seatsRegistration = String(row.id)
            }
            return .loaded(order)
        } catch {
            return .failed(message: L13LiveText.message(error))
        }
    }

    /// MP scene-member-order-detail `loadCompletion`: only a paid explore order (`ExploreCompletionTarget`), through
    /// the reviewed reader (`exploreCompletionProvider`: Core `/api/registration/explore-completion` liveInProduction,
    /// App player-read path `ReviewedPlayerWriteLeases.swift:616`). A failed or refused read shows no block, as there.
    func completion(id: String) async -> L13Completion? {
        guard let session, let number = Int(id), number > 0, let row = readOrders[id],
              let provider = session.exploreCompletionProvider, provider.matches(origin: session.ownedOrderReader),
              let target = ExploreCompletionTarget(order: row, requestedID: number,
                                                   accountID: provider.owner.readIdentity.accountID) else { return nil }
        let reader = provider.reader
        let identity = provider.owner.readIdentity
        do {
            let snapshot = try await reader.read(target, isCurrent: { reader.identity == identity })
            guard !Task.isCancelled, snapshot.registrationID == number, reader.identity == identity else { return nil }
            return L13LiveMap.completion(snapshot)
        } catch {
            return nil
        }
    }

    // MARK: Writes

    func cancelOrder(id: String) async -> L13WriteResult {
        await oneAtATime { [self] in await runLifecycle(.cancel, id: id) }
    }

    func refundOrder(id: String) async -> L13WriteResult {
        await oneAtATime { [self] in await runLifecycle(.refund, id: id) }
    }

    func refundOrder(id: String, expecting: L13RefundQuote?) async -> L13WriteResult {
        await oneAtATime { [self] in await runLifecycle(.refund, id: id, expecting: expecting) }
    }

    /// `api/registration/info` read fresh through the lifecycle coordinator (the same read the refund sends after),
    /// so what the page shows is what the server states now. Opening it also lets the coordinator free an old lock.
    func refundQuote(id: String) async -> CheinLoad<L13RefundQuote> {
        await oneAtATime { [self] in await readQuote(id: id) }
    }

    private func readQuote(id: String) async -> CheinLoad<L13RefundQuote> {
        guard let coordinator = currentLifecycle() else { return .failed(message: L13LiveText.unavailable) }
        guard let number = Int(id), number > 0 else { return .failed(message: L13LiveText.unavailable) }
        await coordinator.load(id: number)
        guard coordinator.issue == nil, let detail = coordinator.detail, detail.id == number else {
            return .failed(message: L13LiveText.unavailable)
        }
        return .loaded(L13LiveMap.quote(detail))
    }

    func refundReceipt(id: String) -> L13RefundReceipt? { receipts[id] }

    /// load (fresh `info`) → local review → confirm, the same steps the old detail's review sheet takes. With
    /// `expecting`, a refund is sent only while the fresh read still states the figures the player confirmed.
    private func runLifecycle(_ action: OrderLifecycleAction, id: String, expecting: L13RefundQuote? = nil) async -> L13WriteResult {
        guard let coordinator = currentLifecycle() else { return .needsSignIn }
        guard let number = Int(id), number > 0 else { return .refused(message: L13LiveText.unavailable) }
        receipts.removeValue(forKey: id)
        await coordinator.load(id: number)
        if let issue = coordinator.issue { return L13LiveText.result(issue, server: coordinator.serverMessage) }
        if let expecting, let detail = coordinator.detail, L13LiveMap.quote(detail) != expecting {
            return .refused(message: L13LiveText.quoteChanged)
        }
        coordinator.prepare(action, orderID: number)
        guard let review = coordinator.review else {
            return L13LiveText.result(coordinator.issue ?? .ineligible, server: coordinator.serverMessage)
        }
        await coordinator.confirm(reviewID: review.id)
        if let issue = coordinator.issue {
            return Self.outcome(issue, refused: coordinator.wasRefusedByServer,
                                attempt: coordinator.attempt(orderID: number), server: coordinator.serverMessage)
        }
        guard let attempt = coordinator.attempt(orderID: number) else { return .unknown }
        switch attempt {
        case .responseReceived(_, let observation):
            if action == .refund {
                receipts[id] = L13LiveMap.receipt(observation, message: coordinator.serverMessage,
                                                  caseStatus: coordinator.detail?.manualRefundCaseStatus)
            }
            return .done
        case .acknowledged:
            if action == .refund {
                receipts[id] = L13LiveMap.receipt(nil, message: coordinator.serverMessage,
                                                  caseStatus: coordinator.detail?.manualRefundCaseStatus)
            }
            return .done
        case .submitted, .outcomeUnknown, .paymentObserved:
            return .unknown
        }
    }

    /// The page's result for a cancel or refund that ended with an issue. A refusal is the server's answer and keeps
    /// its reason; its lock goes only when the read back shows the order untouched (QA-534). Sent and no answer (timeout, lost
    /// connection, 5xx after the reservation) is 结果未知, never 网络异常 / not submitted.
    static func outcome(_ issue: OrderLifecycleCoordinatorIssue, refused: Bool, attempt: OrderLifecycleAttemptState?,
                        server: String?) -> L13WriteResult {
        if refused { return .refused(message: L13LiveText.reason(server) ?? L13LiveText.refused) }
        if unanswered(attempt) { return .unknown }
        return L13LiveText.result(issue, server: server)
    }

    /// A request that left the phone without an answer read back.
    static func unanswered(_ attempt: OrderLifecycleAttemptState?) -> Bool {
        guard let attempt else { return false }
        switch attempt {
        case .submitted, .outcomeUnknown:
            return true
        case .responseReceived, .acknowledged, .paymentObserved:
            return false
        }
    }

    private func currentLifecycle() -> OrderLifecycleCoordinator? {
        guard let session else { return nil }
        let identity = session.ownedOrderReader.identity
        guard identity != nil else { return nil }
        if let lifecycle, lifecycleIdentity == identity { return lifecycle }
        let made = OrderLifecycleCoordinator(
            reader: OwnedOrderLifecycleReader(origin: session.ownedOrderReader, base: session.orderLifecycleReader),
            production: { [weak session] in session?.makeOrderLifecycleDispatcher() })
        lifecycle = made
        lifecycleIdentity = identity
        return made
    }

    // MARK: Tickets

    /// Both parts in one answer (the page reads them apart, `L13Session.l13LoadTickets`).
    func tickets() async -> CheinLoad<[L13Ticket]> {
        let own = await walletOwn()
        guard !Task.isCancelled else { return .loading }
        let seats = await walletSeats()
        guard !Task.isCancelled else { return .loading }
        return L13WalletMerge.merge(usable: own.usable, upcoming: own.upcoming, ownFailure: own.failure, seats: seats).load
    }

    /// 票夹's own tickets (`ticketWalletReader`), MP F13: usable tickets, plus refunding ones (shown locked);
    /// upcoming ones apart, so the seats go between them.
    func walletOwn() async -> L13WalletOwn {
        guard let session else { return L13WalletOwn(usable: [], upcoming: [], failure: L13LiveText.unavailable) }
        // QA-573: whose kept list this read may write or show, taken before the read (an account change during it
        // ends the read as cancelled in `TicketWalletSessionReader`).
        let owner: (accountID: Int, market: String)? = Self.keptOwner(session)
        do {
            let snapshot = try await session.ticketWalletReader.ticketWallet()
            let rows = snapshot.tickets
            guard !Task.isCancelled else { return L13WalletOwn(usable: [], upcoming: [], failure: L13LiveText.unavailable) }
            // Another account signed in during the read: these tickets are neither shown nor kept.
            guard Self.isOwner(owner, session) else { return L13WalletOwn(usable: [], upcoming: [], failure: L13LiveText.unavailable) }
            let held = rows.filter { $0.isWalletUsable || $0.isRefunding }
            heldTickets = owner.map { (rows: held, accountID: $0.accountID, market: $0.market) }
            let usable: [L13Ticket] = held.filter { !$0.isUpcoming }.map { L13LiveMap.ticket($0) }
            let upcoming: [L13Ticket] = held.filter { $0.isUpcoming }.map { L13LiveMap.ticket($0) }
            // A complete answer replaces the kept list, also an empty one. Half an answer (event or theme tickets missing)
            // does not: the missing half would be gone at the gate.
            if let owner, snapshot.partialFailure == nil {
                L13KeptWalletStore.shared.save(usable + upcoming, accountID: owner.accountID, market: owner.market)
            }
            return L13WalletOwn(usable: usable, upcoming: upcoming)
        } catch {
            // Only a missing connection shows the kept list; a refusal, 401 or 5xx never does.
            var kept: [L13Ticket]?
            if let owner, L13KeptWallet.isConnectionLoss(error) {
                kept = L13KeptWalletStore.shared.load(accountID: owner.accountID, market: owner.market)
            }
            return L13WalletOwn(usable: [], upcoming: [], failure: L13LiveText.message(error), kept: kept)
        }
    }

    /// 我的队伍 (MP signup `loadMyTeams`): one `/api/team/my` read for the whole wallet, through the session's team
    /// coordinator, only when a ticket can have a team. The page asks after the tickets are on screen and kept, so a slow
    /// team read never holds them back. A failed or refused read, or another account by then, is no row.
    func walletTeams() async -> [String: L13TeamRef] {
        guard let session, let held = heldTickets else { return [:] }
        let owner: (accountID: Int, market: String)? = (held.accountID, held.market)
        guard Self.isOwner(owner, session),
              held.rows.contains(where: { TicketWalletTeamContext(ticket: $0, requestedID: $0.id) != nil }) else { return [:] }
        let coordinator: TeamCoordinator = session.makeTeamCoordinator()
        await coordinator.loadTeams()
        guard !Task.isCancelled, Self.isOwner(owner, session), coordinator.hasCurrentTeamsRead else { return [:] }
        let teams: [OwnedTeam] = coordinator.currentTeams
        var found: [String: L13TeamRef] = [:]
        for row in held.rows {
            if let team = L13LiveMap.team(for: row, in: teams) { found[L13LiveMap.ticket(row).id] = team }
        }
        return found
    }

    /// The signed-in account and server are still the ones a read started with (both nil: a guest).
    private static func isOwner(_ owner: (accountID: Int, market: String)?, _ session: AppSession) -> Bool {
        let now: (accountID: Int, market: String)? = keptOwner(session)
        return now?.accountID == owner?.accountID && now?.market == owner?.market
    }

    /// The signed-in account and its server (the same namespace the app's per-account stores use); nil for a guest.
    private static func keptOwner(_ session: AppSession) -> (accountID: Int, market: String)? {
        guard let account = session.account, account.id > 0, session.token != nil,
              let market = session.storageScope?.service, !market.isEmpty else { return nil }
        return (account.id, market)
    }

    /// The claimed companion seats (`WalletSeatInvitationSource`: the old wallet's two requests with the same
    /// token); expired ones leave. A failed read is no seats.
    func walletSeats() async -> [L13Ticket] {
        guard let session, let source = seatSource(session) else { return [] }
        let rows = await Self.readSeats(source)
        guard !Task.isCancelled else { return [] }
        let now = Date()
        return rows.compactMap { L13LiveMap.seat($0, now: now) }
    }

    /// A failed or missing seat read is no seats (the source never throws).
    private nonisolated static func readSeats(_ read: L13SeatRead?) async -> [WalletSeatInvitation] {
        guard let read else { return [] }
        return await read.load()
    }

    /// The old wallet's gate (`TicketWalletView.loadCompanions`): signed in, a valid token, a configured base.
    /// Nil reads no seats.
    private func seatSource(_ session: AppSession) -> L13SeatRead? {
        guard session.ticketWalletReader.isAuthenticated,
              let token = session.token, AuthRequestBuilder.isValidToken(token),
              let base = session.currentRuntimeDependencyContext?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else { return nil }
        return L13SeatRead(
            source: WalletSeatInvitationSource(configuration: configuration, transport: session.runtimeHTTPTransport),
            token: token)
    }

    func entryCode(ticketID: String) async -> L13EntryCode {
        guard let session else { return .failed(message: L13LiveText.unavailable) }
        guard let number = Int(ticketID), number > 0 else { return .failed(message: L13LiveText.unavailable) }
        let coordinator = session.makeVerificationCodeCoordinator(target: VerificationCodeTarget(kind: .ticket, id: number))
        await coordinator.present()
        return Self.entryCode(from: coordinator)
    }

    /// The page's answer for a presented ticket code. A failure without a server sentence (no connection, a
    /// timeout, a broken or non-2xx answer) is `.unreachable`: the page keeps a code that still has time and says
    /// its own line. A reason the server states stays `.failed`, with its sentence only where `L13LiveText.reason` keeps it.
    static func entryCode(from coordinator: VerificationCodeCoordinator) -> L13EntryCode {
        switch coordinator.phase {
        case .ready:
            guard let code = coordinator.displayCode else { return .failed(message: L13LiveText.codeFailed) }
            return .code(value: code, seconds: coordinator.remainingSeconds > 0 ? coordinator.remainingSeconds : 30)
        case .chooseSeat:
            return .chooseSeat(count: coordinator.seatCount)
        case .login:
            return .needsSignIn
        // A scanned seat (`seatVerified`) still ends as 已签到 through the classification below.
        case .failed where !coordinator.seatVerified
            && (coordinator.serverMessage ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            return .unreachable
        default:
            // O8: an already-scanned ticket shows 已签到, not a retryable error (duplicate check-in refused).
            switch TicketEntryRefusal.classify(message: coordinator.serverMessage, seatVerified: coordinator.seatVerified) {
            case .alreadyUsed: return .alreadyUsed
            // Only a Chinese sentence for people on a Chinese page (`L13LiveText.reason`); else our own line.
            case .retryable(let message): return .failed(message: L13LiveText.reason(message) ?? L13LiveText.codeFailed)
            }
        }
    }

    // MARK: Coupons

    func coupons() async -> CheinLoad<[L13Coupon]> {
        guard let session else { return .failed(message: L13LiveText.unavailable) }
        do {
            let rows = try await session.accountCollectionReader.ownedCoupons(keyword: nil)
            if rows.isEmpty { return .empty }
            let now = Date()
            let mapped: [L13Coupon] = rows.map { L13LiveMap.coupon($0, now: now) }
            return .loaded(mapped)
        } catch {
            return .failed(message: L13LiveText.message(error))
        }
    }

    func coupon(id: String) async -> CheinLoad<L13Coupon> {
        guard let session, let number = Int(id), number > 0 else { return .empty }
        do {
            let row = try await session.accountCollectionReader.ownedCoupon(id: number)
            guard row.id == number else { return .empty }
            return .loaded(L13LiveMap.coupon(row, now: Date()))
        } catch {
            return .failed(message: L13LiveText.message(error))
        }
    }

    /// 出示核销码: the same `makeCouponCodeCoordinator` the old coupon-code screen uses (`OwnedCouponCodeDestination`),
    /// with the same reader gates; nil when signed out or not configured (the page keeps its no-code line).
    func couponCode(id: String) -> L13CouponCodeSession? {
        guard let session, let number = Int(id), number > 0 else { return nil }
        let reader = session.accountCollectionReader
        guard reader.isAuthenticated, reader.isConfigured else { return nil }
        return L13CouponCodeLive(model: session.makeCouponCodeCoordinator(historyID: number))
    }
}

/// One claimed-seat read: the source and the token it was built with.
struct L13SeatRead {
    let source: WalletSeatInvitationSource
    let token: String

    func load() async -> [WalletSeatInvitation] {
        await source.load(token: token)
    }
}

/// Drives a `CouponCodeCoordinator` the way `CouponCodeView` does: begin a presentation permit, issue on show,
/// tick once a second, retry / pause / resume through offered permits, end the presentation when the page leaves.
@MainActor
final class L13CouponCodeLive: L13CouponCodeSession {
    private let model: CouponCodeCoordinator
    private var permit: CouponCodePresentationPermit?
    private var ended = false

    init(model: CouponCodeCoordinator) {
        self.model = model
    }

    var snapshot: L13CouponCodeSnapshot {
        let shown = model.canDisplay
        let phase: L13CouponCodePhase
        switch model.phase {
        case .review, .loading: phase = .loading
        case .ready: phase = shown ? .ready : .loading
        case .waiting: phase = .waiting
        case .failed, .stale: phase = .failed
        case .serviceDisabled: phase = .serviceDisabled
        case .disabled: phase = .off
        case .login: phase = .needsSignIn
        case .used: phase = .used
        case .expired: phase = .expired
        case .invalid, .unavailable: phase = .void
        case .notMine: phase = .notMine
        case .paused: phase = .paused
        }
        let token: String? = model.displayToken
        let image: Data? = shown && token == nil ? model.imageBytes : nil
        let seconds: Int? = shown ? model.remainingSeconds : nil
        let startsAt: String? = AccountCollectionCoupon.calendarDay(model.receipt?.startTime)
        return L13CouponCodeSnapshot(
            phase: phase,
            token: token,
            image: image,
            seconds: seconds,
            pollDelayed: shown && model.pollDelayed,
            usedAt: L13LiveMap.playerTime(model.useTime),
            startsAt: startsAt)
    }

    func start() async {
        guard !ended, permit == nil else { return }
        guard let made = model.beginPresentation() else { return }
        permit = made
        // MKT-9-2: MP coupon-qr issues on show, no confirm step.
        guard let offer = model.offerConfirmation(presentation: made) else { return }
        await model.confirmPresentation(permit: offer)
    }

    func tick() async {
        guard !ended, let permit else { return }
        await model.tick(presentation: permit)
    }

    func retry() async {
        guard !ended, let permit else { return }
        if model.phase == .review {
            guard let offer = model.offerConfirmation(presentation: permit) else { return }
            await model.confirmPresentation(permit: offer)
            return
        }
        guard let offer = model.offerRetry(presentation: permit) else { return }
        await model.retry(permit: offer)
    }

    func pause() {
        guard !ended, let permit else { return }
        model.pause(presentation: permit)
    }

    func resume() async {
        guard !ended, let permit else { return }
        guard let offer = model.offerResume(presentation: permit) else { return }
        await model.resume(permit: offer)
    }

    func end() {
        guard !ended else { return }
        ended = true
        model.endPresentation(presentation: permit)
        permit = nil
    }
}

@MainActor
enum L13OrdersLiveRegistration {
    static func register(_ session: AppSession) {
        #if DEBUG
        // QA-290: under `--fixture-world` 票夹 holds the fixture's tickets (k1–k3); everything else stays live.
        if L19FixtureWorld.launchRequested, L19FixtureWorld.active || L19FixtureWorld.installFromBundle(.main) {
            CheinData.register(L13OrdersData.self, L13FixtureOrders(base: L13OrdersLive(session: session)))
            return
        }
        #endif
        CheinData.register(L13OrdersData.self, L13OrdersLive(session: session))
    }
}

/// Core → L13 value types. Unknown values stay a dash; nothing is synthesized.
enum L13LiveMap {
    static func text(_ value: String?) -> CheinCopy {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let shown = trimmed.isEmpty ? "—" : trimmed
        return CheinCopy(zh: shown, en: shown)
    }

    /// `yyyy-MM-dd HH:mm:ss` → `MM.dd HH:mm` (source text only; never parsed into a status).
    static func short(_ value: String?) -> String? {
        guard let value, value.count >= 16 else { return value }
        let chars = Array(value)
        return String(chars[5...6]) + "." + String(chars[8...9]) + " " + String(chars[11...15])
    }

    static func number(_ value: Decimal?) -> Double {
        guard let value else { return 0 }
        return NSDecimalNumber(decimal: value).doubleValue
    }

    /// The refund page's facts, only as the server states them: `cancelRefundAmount` (nil: no figure),
    /// `refundInfo.ratio` below 1 as a percent, `refundInfo.manualReview` and the Chinese `refundInfo.reason`.
    static func quote(_ detail: OrderLifecycleDetail, chinese: Bool = L13LiveText.chinese) -> L13RefundQuote {
        let amount: Double? = detail.cancelRefundAmount.map { number($0) }
        var percent: Int?
        if let ratio = detail.refundRatio, ratio < 1 {
            let share: Double = number(ratio) * 100
            percent = Int(share.rounded())
        }
        return L13RefundQuote(refundable: detail.refundable == true, manualReview: detail.refundManualReview == true,
                              amount: amount, percent: percent,
                              reason: L13LiveText.reason(detail.refundReason, chinese: chinese),
                              currency: detail.currency)
    }

    /// The cancel-refund answer: `msg` by the sentence rule, `cashRefundAmount` only when sent, and of
    /// `cashRefundStatus` only SUCCESS is money that arrived. Code 200 is not refunded: MANUAL_REVIEW (cancellation or
    /// cash) refunded nothing yet, and then the case status is read (the answer's, else the order read back after);
    /// NO_REFUND says nothing is refunded.
    static func receipt(_ observation: OrderCancellationObservation?, message: String?, caseStatus: String? = nil,
                        chinese: Bool = L13LiveText.chinese) -> L13RefundReceipt {
        let status: String = observation?.cashRefundStatus ?? ""
        let manual = status == "MANUAL_REVIEW" || observation?.cancellationStatus == "MANUAL_REVIEW"
        let amount: Double? = observation?.cashRefundAmount.map { number($0) }
        let caseNow: String? = observation?.manualRefundCaseStatus ?? caseStatus
        let noRefund = caseNow == "NO_REFUND"
        return L13RefundReceipt(message: L13LiveText.reason(message, chinese: chinese), amount: noRefund ? nil : amount,
                                arrived: status == "SUCCESS" && !manual && !noRefund,
                                manualReview: manual && !noRefund, noRefund: noRefund)
    }

    /// `toCompletionView`: a server shell without a theme shows nothing; awards only when credited with rows;
    /// a figure only where the server sent one; the next edition only with its theme id.
    static func completion(_ value: ExploreCompletionSnapshot) -> L13Completion? {
        guard value.hasTopic else { return nil }
        let stamps: [L13Completion.Stamp] = value.stamps.map { stamp in
            L13Completion.Stamp(id: stamp.chapterID, title: plain(stamp.title), collected: stamp.collected)
        }
        var awards: [L13Completion.Award] = []
        if value.awards.credited {
            for item in value.awards.items {
                guard let title = plain(item.title) else { continue }
                awards.append(L13Completion.Award(title: title, amount: item.amount))
            }
        }
        let next: ExploreCompletionSnapshot.NextEdition? = value.revisit?.nextEdition
        return L13Completion(completed: value.completed, required: value.requiredChapterCount,
                             redeemed: value.redeemedChapterCount, stamps: stamps, awards: awards,
                             nextTopicID: next.map { String($0.topicID) }, nextName: plain(next?.name),
                             nextStart: monthDayText(next?.startDate))
    }

    /// A server name, trimmed; nil when empty.
    static func plain(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// `String(startDate).slice(5, 10)` of the mini-program: `MM-DD`; epoch milliseconds in the player's zone.
    static func monthDayText(_ value: ExploreCompletionTime?, zone: TimeZone = CheinZone.player) -> String? {
        guard let value else { return nil }
        switch value {
        case .text(let raw):
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 10 else { return nil }
            let chars = Array(trimmed)
            let part = String(chars[5..<10])
            return part.allSatisfy { $0.isNumber || $0 == "-" } ? part : nil
        case .milliseconds(let ms):
            let date = Date(timeIntervalSince1970: TimeInterval(ms) / 1000)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            let parts = calendar.dateComponents([.month, .day], from: date)
            guard let month = parts.month, let day = parts.day else { return nil }
            return String(format: "%02d-%02d", month, day)
        }
    }

    static func status(_ state: OrderLifecycleState) -> L13OrderStatus {
        switch state {
        case .manualRefund: return .manualRefund
        case .refunding: return .refunding
        case .refunded: return .refunded
        case .pendingPayment: return .pendingPayment
        case .cancelled, .expired: return .cancelled
        case .completed: return .completed
        case .nonRefundable: return .nonRefundable
        case .notStarted: return .notStarted
        case .inProgress: return .inProgress
        // Unknown is never 进行中 and offers no write (order-detail draws no footer for it).
        case .unknown: return .unknown
        }
    }

    /// Nothing to pay, in money or points: 免费, never ¥0 (the order page and the 我的 list).
    static func isFree(_ row: ProfileOrder) -> Bool {
        row.historyFacts.totalAmountIsZero && number(row.actualPaidAmount) == 0 && number(row.pointDeductAmount) == 0
    }

    static func order(_ row: ProfileOrder, now: Date, phone: TimeZone = CheinZone.player) -> L13Order {
        let state = status(row.historyState(now: now))
        let mode: CheinCopy
        let tone: L13Tone
        if row.ownerType == 2 {
            mode = CheinCopy(zh: "活动", en: "Event"); tone = .mute
        } else if row.sourceMode == .freeExplore {
            mode = CheinCopy(zh: "自由探索", en: "Free Explore"); tone = .ok
        } else {
            mode = CheinCopy(zh: "城市定向", en: "City Orienteering"); tone = .warn
        }
        let when = whenText(row, phone: phone)
        let qty = max(row.orderNum ?? 1, 1)
        let pointYuan = number(row.pointDeductAmount)
        let cash = number(row.actualPaidAmount)
        let free = isFree(row)
        let address = row.addressName ?? row.meetingPoint
        let firstScan: String? = firstScan(row)
        // When the order was placed, paid and scanned happened to the player: the phone's clock (CheinZone rule 1).
        // Until when it can be used and refunded follows the event (rule 2); a day without a time stays as sent.
        let facts = L13OrderFacts(
            paidAt: playerTime(row.paymentTime),
            registrant: row.realName,
            // O8: contact is shown masked even to the order owner (proto 138****0000); the server masks, this guards.
            phone: ContactPhoneMask.display(row.phone),
            signupDate: playerTime(row.createTime),
            redeemedAt: playerTime(row.verificationTime),
            validUntil: validUntil(row, phone: phone),
            refundDeadline: OrderPlaceTime.refundLine(row.refundDeadlineDisplay, row.placeTime, phone: phone)
                ?? eventTime(row.refundDeadlineDisplay),
            playStarted: row.startedByPlayOnly(now: now),
            firstScanAt: firstScan)
        // O8: `refundReason` is the server's refund-policy text, not the player's request reason; showing it under
        // 原因 in 退款进度 misstated why the player asked. The read has no request reason yet (backend checklist),
        // so live leaves 原因 to the reason the player just picked (RefundView writes it after submit).
        let reason: CheinCopy? = nil
        var built = L13Order(
            id: String(row.id),
            title: text(row.title),
            mode: mode,
            modeTone: tone,
            when: CheinCopy(zh: when, en: when),
            address: address.map { CheinCopy(zh: $0, en: $0) },
            status: state,
            price: (cash + pointYuan) / Double(qty),
            qty: qty,
            points: row.pointUsed ?? 0,
            pointYuan: pointYuan,
            number: row.registrationNo ?? String(row.id),
            ticket: text(row.ticketName ?? row.party?.text),
            org: text(row.organizerName ?? row.club?.name),
            // MP scene-member-order-detail `startOrderTeam`: 叫上队友 only while the server's team rule holds
            // (`teamOpen`: event order, registered, not completed, teamMode 1 or 2).
            team: row.teamOpen,
            free: free,
            reason: reason,
            transactionID: row.detailFacts.transactionID,
            canRefund: row.refundable,
            facts: facts,
            paymentLabel: row.paymentTypeLabel.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 },
            coverURL: row.coverURL ?? "",
            play: playParams(row),
            clubID: row.club.flatMap { $0.id > 0 ? String($0.id) : nil },
            statusTag: statusTag(row.historyTagKey(now: now)))
        if let invoice = invoice(row) {
            built.invoice = invoice.status
            built.invoiceApplicationID = invoice.applicationID
            built.invoiceNo = invoice.number
        }
        return built
    }

    /// The order's own invoice request from `api/registration/info` (server `RegistrationQueryApplication` fills
    /// `invoiceStatus` / `invoiceApplicationId` / `invoiceNo` from the caller's active invoice line). As the MP order
    /// detail `loadInvoice`: a status other than NONE counts only with its request id; NONE, REJECTED, CANCELLED or a
    /// missing id leave the block to the apply rule (`invoicesOpen`), so an issued invoice never reads 去申请.
    static func invoice(_ row: ProfileOrder) -> (status: L13InvoiceStatus, applicationID: String, number: String?)? {
        guard let state = row.invoiceState, let id = row.invoiceApplicationID, id > 0 else { return nil }
        let status: L13InvoiceStatus
        switch state {
        case .notApplied: return nil
        case .issuing: status = .issuing
        case .issued: status = .issued
        case .paused: status = .paused
        }
        let number: String? = state == .issued ? row.invoiceNo : nil
        return (status, String(id), number)
    }

    /// The order's event start – end (`MM.dd HH:mm`), at the event's place when the server sends its zone
    /// (`OrderPlaceTime`), else exactly as before.
    static func whenText(_ row: ProfileOrder, phone: TimeZone = CheinZone.player) -> String {
        let place = row.placeTime
        let placeStart = OrderPlaceTime.wall(row.startDate, utc: place.startAtUtc, place, phone: phone)
        let placeEnd = OrderPlaceTime.wall(row.endDate, utc: place.endAtUtc, place, phone: phone)
        let start = placeStart.map { OrderPlaceTime.short($0) } ?? short(eventTime(row.startDate)) ?? ""
        let end = placeEnd.map { OrderPlaceTime.short($0, after: placeStart) } ?? short(eventTime(row.endDate)) ?? ""
        let when = start.isEmpty ? "" : (end.isEmpty ? start : "\(start) – \(end)")
        return when
    }

    /// 可玩至 / 权益有效至: `usableUntilUtc` at the place when the server sends its zone, else as before.
    static func validUntil(_ row: ProfileOrder, phone: TimeZone = CheinZone.player) -> String? {
        let place = row.placeTime
        let utc = place.usableUntilUtc ?? (row.expiresAt == nil ? place.endAtUtc : nil)
        return OrderPlaceTime.wallText(row.expiresAt ?? row.endDate, utc: utc, place, phone: phone)
            ?? eventTime(row.expiresAt ?? row.endDate)
    }

    /// QA-442: the order says what its ticket says. These words share a state with another one.
    /// registrationStatus 4 is 已过期 (server `CmsRegistration`: 1待支付 2报名成功 3已取消 4已过期, set by
    /// `OrderCloseTask.closeExpired` on an unpaid order; MP order-status.js:94): it stays under `.cancelled` (closed, no
    /// write) but never reads 已取消.
    static func statusTag(_ key: String) -> CheinCopy? {
        switch key {
        case "orderLifecycle.state.expired": return CheinCopy(zh: "已过期", en: "Expired")
        // QA-584: a pass started with one tap (`playStartedAt`) stays `.notStarted` for 申请退款 / 取消报名, but reads 进行中.
        case "orderLifecycle.state.inProgress": return CheinCopy(zh: "进行中", en: "In progress")
        case "orderLifecycle.state.passReady": return CheinCopy(zh: "可使用", en: "Ready to use")
        case "orderLifecycle.state.passEnded": return CheinCopy(zh: "已结束", en: "Ended")
        case "playerJourney.parity.state.activityCancelled": return CheinCopy(zh: "活动已取消", en: "Event canceled")
        case "profile.orderParity.refundApplication.review": return CheinCopy(zh: "退款审核中", en: "Under review")
        default: return nil
        }
    }

    /// QA-385: the play 查看记录 opens, by the same rule as the old order detail (`ProfileOrderRecordSection.scope(for:)`,
    /// MP scene-member-order-detail `startPlay`): registered, paid, `purchaseKind` 3, completed, with an owner. Else none.
    /// Batch 29: with the registration (`registrationId`, plain digits) so the finish page can show 同行席位.
    static func playParams(_ row: ProfileOrder) -> [String: String] {
        guard let scope = ProfileOrderRecordSection.scope(for: row) else { return [:] }
        return L13PlayRegistration.adding(row.id, to: scope.fields)
    }

    /// The ticket's own team, by the old wallet's rule (`TicketWalletTeamContext`: same owner type and id, team
    /// recruiting, full or running; ended and disbanded teams open nothing); the newest one when there are several.
    static func team(for row: TicketWalletTicket, in teams: [OwnedTeam]) -> L13TeamRef? {
        guard let context = TicketWalletTeamContext(ticket: row, requestedID: row.id),
              let team = teams.last(where: { context.includes($0) }) else { return nil }
        let title: String = team.title.trimmingCharacters(in: .whitespacesAndNewlines)
        var count = ""
        if let joined = team.joinedCount, let most = team.maxMembers { count = "\(joined)/\(most)" }
        return L13TeamRef(title: CheinCopy(zh: title, en: title), count: count, teamID: String(team.id))
    }

    @MainActor static func ticket(_ row: TicketWalletTicket, phone: TimeZone = CheinZone.player) -> L13Ticket {
        let activity = row.ownerType == 2
        let explore = row.productType == 2
        let mode = activity ? "活动" : (explore ? "自由探索" : "城市定向")
        let modeEN = activity ? "Event" : (explore ? "Free Explore" : "City Orienteering")
        let place = row.addressName.map { " · \($0)" } ?? ""
        var tag: CheinCopy?
        if row.isRefunding {
            tag = CheinCopy(zh: "退款中", en: "Refunding")
        } else if row.isUpcoming {
            if let day = walletStart(row) {
                // English as the other L13 dates (`Starts Mar 26`); Chinese as approved.
                tag = L13TicketDates.starts(month: day.month, day: day.day)
            } else {
                tag = CheinCopy(zh: "即将开始", en: "Starting soon")
            }
        } else if let cleared = row.clearedFlag {
            tag = cleared ? CheinCopy(zh: "已通关", en: "Cleared") : CheinCopy(zh: "未通关", en: "Not cleared")
        }
        let until = walletUntil(row, phone: phone)
        // QA-574 (c): English in the L13 form (`Valid until Mar 26, 10:48`); Chinese as approved.
        let expiry: CheinCopy? = until.map { L13TicketDates.validUntil($0) }
        return L13Ticket(
            id: String(row.id),
            title: text(row.title),
            subtitle: CheinCopy(zh: mode + place, en: modeEN + place),
            tag: tag,
            expiry: expiry,
            tone: activity ? .info : (explore ? .ok : .warn),
            team: nil,
            orderID: String(row.id),
            locked: row.isRefunding || row.isUpcoming,
            completed: row.clearedFlag == true,
            noGame: activity,
            play: playParams(row),
            eventID: activity ? row.ownerID.map { String($0) } : nil,
            topicID: row.ownerType == 1 ? row.ownerID.map { String($0) } : nil)
    }

    /// 票夹 「M月D日开始」: the day of `usableFromUtc` at the place when the server sends its zone, else as before.
    static func walletStart(_ row: TicketWalletTicket) -> (month: Int, day: Int)? {
        let from = OrderPlaceTime.wall(row.usableFrom, utc: row.placeTime.usableFromUtc, row.placeTime)
        return monthDay(from?.text ?? eventTime(row.usableFrom))
    }

    /// 票夹 「MM.dd HH:mm 前有效」: `usableUntilUtc` at the place when the server sends its zone, else as before.
    static func walletUntil(_ row: TicketWalletTicket, phone: TimeZone = CheinZone.player) -> String? {
        let place = row.placeTime
        let utc = place.usableUntilUtc ?? (row.usableUntil == nil ? place.endAtUtc : nil)
        return OrderPlaceTime.wall(row.usableUntil ?? row.endDate, utc: utc, place, phone: phone).map { OrderPlaceTime.short($0) }
            ?? short(eventTime(row.usableUntil ?? row.endDate))
    }

    /// A claimed companion seat (MP 同伴席位 card, `L13CompanionSeat`); nil once it has expired.
    static func seat(_ row: WalletSeatInvitation, now: Date) -> L13Ticket? {
        L13CompanionSeat.ticket(invitationID: row.invitationID, ownerID: row.ownerID, ownerType: row.ownerType,
                                title: row.title, coverURL: row.coverURL, usableUntil: row.usableUntil, now: now,
                                topicID: row.topicID)
    }

    /// The same vetted registration facts as `TicketWalletPlayEntry.entry`; anything else opens no real play.
    /// Batch 29: the vetted entry's own registration goes along as `registrationId`.
    @MainActor private static func playParams(_ row: TicketWalletTicket) -> [String: String] {
        // The entry exists only for this very registration (`requestedID == row.id`), so that is the one passed.
        let fields = TicketWalletPlayEntry.entry(ticket: row, requestedID: row.id)?.scope.fields ?? [:]
        return L13PlayRegistration.adding(row.id, to: fields)
    }

    static func coupon(_ row: AccountCollectionCoupon, now: Date) -> L13Coupon {
        let state: L13CouponState
        switch row.useStatus {
        case 0?: state = .ready
        case 1?: state = .used
        case 2?: state = .expired
        default: state = .voided
        }
        let notStarted = state == .ready && (sourceDate(row.startTime).map { $0 > now } ?? false)
        var shop: CheinCopy?
        if let name = row.shopName {
            let line = row.shopAddress.map { "\(name) · \($0)" } ?? name
            shop = CheinCopy(zh: line, en: line)
        }
        // O8: the prototype's 有效期至 12月31日 / Valid until Dec 31 (China time, no time of day).
        let endDay = CouponValidityTime.untilDay(row.endTime, now: now)
            ?? row.endTime.map { (zh: String($0.prefix(10)), en: String($0.prefix(10))) }
        let date = endDay.map { CheinCopy(zh: "有效期至 \($0.zh)", en: "Valid until \($0.en)") } ?? text(nil)
        // QA-255: the redeemed time to the minute (the source is `yyyy-MM-dd HH:mm:ss`), never seconds.
        let used: CheinCopy? = playerTime(row.usedTime).map { raw in
            let minute = raw.count == 19 && raw.dropFirst(16).first == ":" ? String(raw.prefix(16)) : raw
            return CheinCopy(zh: "\(minute) 已核销", en: "Redeemed \(minute)")
        }
        return L13Coupon(
            id: String(row.id),
            name: text(row.name),
            status: state,
            notStarted: notStarted,
            detail: text(row.displayDescription),
            shop: shop,
            date: date,
            merchant: text(row.shopName ?? row.name),
            used: used)
    }

    /// QA-584: the server's `firstSuccessfulScanAt` on the phone's clock, only for a real scan; "0", empty, unreadable
    /// or not sent (a pass started with one tap, an old answer) is no scan.
    static func firstScan(_ row: ProfileOrder, zone: TimeZone = CheinZone.player) -> String? {
        let raw: String? = row.historyFacts.firstSuccessfulScanAt
        guard OrderLifecycleTime.date(raw) != nil else { return nil }
        return playerTime(raw, zone: zone)
    }

    /// A Beijing wall-clock source time of something the player did, written in the same pattern on the phone's clock.
    /// A day without a time and anything unreadable are kept as sent.
    static func playerTime(_ value: String?, zone: TimeZone = CheinZone.player) -> String? {
        CheinZone.wallText(value, in: zone)
    }

    /// The time of an event or of a ticket, sent as Beijing text without a zone: the same zone as on the event page
    /// (CheinZone rule 2). A day without a time and anything unreadable are kept as sent.
    static func eventTime(_ value: String?, zone: TimeZone = CheinZone.eventFallback()) -> String? {
        CheinZone.wallText(value, in: zone)
    }

    /// The month and day a `yyyy-MM-dd…` text starts with (`TicketWalletTicket.upcomingStartMonthDay`'s reading).
    static func monthDay(_ value: String?) -> (month: Int, day: Int)? {
        let parts = (value ?? "").prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        return (parts[1], parts[2])
    }

    /// Source times are Beijing `yyyy-MM-dd HH:mm:ss` (reading keeps Beijing, CheinZone rule 4).
    static func sourceDate(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.date(from: value)
    }
}

/// The time of an event, ticket or order at its place (`CheinPlaceTime`, plan us-event-timezone-20261224), for the
/// order, wallet and pass pages. Every function gives nil when the server sent no known `timezone` or the text is no
/// moment: the caller then keeps today's line letter by letter. Nothing is guessed from a country, a market or the phone.
/// The zone name is added only when the place's clock differs from the phone's at that moment (`needsZoneName`).
enum OrderPlaceTime {
    /// The place's zone the server sent, or nil.
    static func zone(_ fields: PlaceTimeFields) -> TimeZone? { CheinPlaceTime.zone(fields.timezone) }

    /// The server's China text written in the same pattern at the place, with the short zone name when it differs
    /// from the phone's. The moment is `utc` when it reads, else the China text.
    static func wall(_ text: String?, utc: String?, _ fields: PlaceTimeFields,
                     phone: TimeZone = CheinZone.player) -> (text: String, zoneName: String?)? {
        guard let place = zone(fields),
              let written = CheinPlaceTime.wallText(utc: utc, chinaText: text, timezone: fields.timezone),
              let moment = CheinPlaceTime.moment(utc: utc, chinaText: text) else { return nil }
        let name = CheinPlaceTime.needsZoneName(place: place, phone: phone, at: moment)
            ? CheinPlaceTime.shortName(place, at: moment) : nil
        return (written, name)
    }

    /// `wall` as one text: `2026-12-11 16:40:00 PST`.
    static func wallText(_ text: String?, utc: String?, _ fields: PlaceTimeFields,
                         phone: TimeZone = CheinZone.player) -> String? {
        wall(text, utc: utc, fields, phone: phone).map { joined($0.text, $0.zoneName) }
    }

    /// `L13LiveMap.short` of a place time (`12.11 16:40 PST`). The end of a range drops the name the start already
    /// shows, so a zone is never written twice in one line.
    static func short(_ value: (text: String, zoneName: String?),
                      after start: (text: String, zoneName: String?)? = nil) -> String {
        let name = value.zoneName != nil && value.zoneName == start?.zoneName ? nil : value.zoneName
        return joined(L13LiveMap.short(value.text) ?? value.text, name)
    }

    /// `OrderLifecycleTime.display` at the place, with the zone name. Nil unless the China text reads as a moment.
    static func civil(_ raw: String?, utc: String?, _ fields: PlaceTimeFields, locale: Locale,
                      phone: TimeZone = CheinZone.player) -> (text: String, zoneName: String?)? {
        guard let place = zone(fields), CheinPlaceTime.chinaMoment(raw) != nil,
              let moment = CheinPlaceTime.moment(utc: utc, chinaText: raw) else { return nil }
        let source = CheinPlaceTime.utcMoment(utc) != nil ? utc : raw
        guard let shown = OrderLifecycleTime.display(source, locale: locale, zone: place), !shown.isEmpty else { return nil }
        let name = CheinPlaceTime.needsZoneName(place: place, phone: phone, at: moment)
            ? CheinPlaceTime.shortName(place, at: moment) : nil
        return (shown, name)
    }

    /// `civil` as one text.
    static func civilText(_ raw: String?, utc: String?, _ fields: PlaceTimeFields, locale: Locale,
                          phone: TimeZone = CheinZone.player) -> String? {
        civil(raw, utc: utc, fields, locale: locale, phone: phone).map { joined($0.text, $0.zoneName) }
    }

    /// The order page's 时间 row (`start – end`) at the place; the end drops the start's zone name and a same end.
    static func civilRange(start: String?, end: String?, _ fields: PlaceTimeFields, locale: Locale,
                           phone: TimeZone = CheinZone.player) -> String? {
        guard let first = civil(start, utc: fields.startAtUtc, fields, locale: locale, phone: phone) else { return nil }
        let opening = joined(first.text, first.zoneName)
        guard let last = civil(end, utc: fields.endAtUtc, fields, locale: locale, phone: phone),
              last.text != first.text else { return opening }
        let name = last.zoneName != nil && last.zoneName == first.zoneName ? nil : last.zoneName
        return opening + " – " + joined(last.text, name)
    }

    /// The server's refund line (`可免费取消至 2026-12-11 19:30`) with its time at the place. Only when the server sent
    /// `refundDeadlineUtc` and a known zone, the line holds exactly one wall time that reads in China time as that very
    /// moment, and it names no zone yet. Anything else keeps the server's line: it may already be written at the place
    /// with its own zone label, and a zone is never shown twice.
    static func refundLine(_ line: String?, _ fields: PlaceTimeFields, phone: TimeZone = CheinZone.player) -> String? {
        guard let line, zone(fields) != nil, let deadline = CheinPlaceTime.utcMoment(fields.refundDeadlineUtc) else { return nil }
        let pattern = #"[0-9]{4}[-/][0-9]{2}[-/][0-9]{2}[ T][0-9]{2}:[0-9]{2}(:[0-9]{2})?"#
        guard let range = line.range(of: pattern, options: .regularExpression),
              line[range.upperBound...].range(of: pattern, options: .regularExpression) == nil else { return nil }
        let after = line[range.upperBound...]
        let named = ["时间", "时区", "北京", "GMT", "UTC"].contains { line.contains($0) }
            || after.contains { $0.isASCII && ($0.isLetter || $0 == "+") }
        let found = String(line[range])
        guard !named, let read = CheinPlaceTime.chinaMoment(found), abs(read.timeIntervalSince(deadline)) < 60,
              let shown = wallText(found, utc: fields.refundDeadlineUtc, fields, phone: phone) else { return nil }
        return line.replacingCharacters(in: range, with: shown)
    }

    static func joined(_ text: String, _ name: String?) -> String { name.map { "\(text) \($0)" } ?? text }
}

/// Short player-facing failure lines (zh first, as the old screens).
enum L13LiveText {
    static var chinese: Bool { Locale.preferredLanguages.first?.hasPrefix("zh") ?? true }
    private static func pick(_ zh: String, _ en: String) -> String { chinese ? zh : en }

    static var unavailable: String { pick("暂时无法读取，请稍后重试", "Couldn't load. Try again later") }
    static var refused: String { pick("操作未被接受，请联系客服", "Not accepted. Contact Support") }
    static var codeFailed: String { pick("入场码生成失败，请重试", "Couldn't create the entry code. Try again") }
    /// The server's refund figures changed between the confirm dialog and the send: nothing was sent.
    static var quoteChanged: String { pick("退款金额已更新，未提交，请重新确认", "The refund amount changed. Nothing was sent. Check it again") }

    static func message(_ error: Error) -> String {
        if let api = error as? APIError, api == .unauthorized { return pick("登录已失效，请重新登录", "Session expired. Sign in again") }
        return unavailable
    }

    /// The server's own refusal sentence, kept only on a Chinese page and only when it reads as a sentence for people
    /// (`PlayerSafeMessage`, at most 80 characters, no error words). English pages and anything else get our line.
    static func reason(_ server: String?, chinese: Bool = L13LiveText.chinese) -> String? {
        guard chinese, let text = PlayerSafeMessage.display(server), text.count <= 80 else { return nil }
        let lowered = text.lowercased()
        if lowered.contains("exception") || lowered.contains("error") { return nil }
        return text
    }

    static func result(_ issue: OrderLifecycleCoordinatorIssue, server: String?) -> L13WriteResult {
        switch issue {
        case .login:
            return .needsSignIn
        case .ineligible:
            return .refused(message: reason(server) ?? pick("当前订单状态不支持此操作", "This order can't do that right now"))
        case .alreadyAttempted:
            return .unknown
        case .dispatchDisabled, .notConfigured:
            return .refused(message: pick("此版本暂不支持该操作，请联系客服", "Not available in this version. Contact Support"))
        case .network:
            return .refused(message: pick("网络异常，请稍后重试", "Network error. Please try again later."))
        default:
            return .refused(message: reason(server) ?? unavailable)
        }
    }
}
