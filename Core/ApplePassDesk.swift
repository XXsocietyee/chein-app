import Foundation

public enum ApplePassPurchaseResult: Equatable, Sendable {
    case paid(ApplePassTransaction)
    /// Ask to Buy, or a bank confirmation that is still open.
    case waitingForApproval
    case cancelled
    /// Apple's signature could not be checked on this iPhone.
    case unverified
}

/// The App Store as the desk needs it. The app uses StoreKit 2; tests use a plain object.
@MainActor public protocol ApplePassStore: AnyObject {
    /// Apple's three-letter country code, nil when unknown.
    func storefront() async -> String?
    func products(_ ids: [String]) async throws -> [ApplePassStoreProduct]
    func purchase(productID: String, accountCode: UUID) async throws -> ApplePassPurchaseResult
    /// Purchases, approvals and refunds that arrive while the app runs.
    func updates() -> AsyncStream<ApplePassTransaction>
    func unfinished() async -> [ApplePassTransaction]
    /// The latest transaction of each product this Apple Account still has.
    func owned() async -> [ApplePassTransaction]
    func finish(_ id: UInt64) async
    /// Asks Apple for this account's purchases again. False when the person cancelled.
    func sync() async throws -> Bool
    /// Apple's refund sheet. False when the person closed it.
    func requestRefund(_ id: UInt64) async throws -> Bool
}

public enum ApplePassFailure: Equatable, Sendable {
    /// The pass could not be read.
    case load
    /// Apple did not take the payment.
    case purchase
    /// Paid; the server has not given the pass yet.
    case undelivered
    /// Paid; the server refused the transaction for good.
    case support
    case otherAccount
    case nothingToRestore
    /// Apple did not answer the restore.
    case restore
}

public enum ApplePassPhase: Equatable, Sendable {
    case notAvailable(ApplePassClosed)
    case loading
    case ready
    case buying(planCode: String)
    case waitingForApproval
    case delivering
    case owned(validTo: String?)
    case failed(ApplePassFailure)

    /// The only phase in which a purchase can start.
    public var offersPurchase: Bool { self == .ready }
}

public struct ApplePassSnapshot: Equatable, Sendable {
    public var phase: ApplePassPhase = .loading
    public var plans: [ApplePassPlan] = []
    public var restoring = false
    /// An Apple transaction of this member is on this Apple Account, so Apple's refund sheet can open.
    public var refundable = false

    public init() {}

    /// The page shows the Apple part. Closed by country, account kind or server means the page stays as it was.
    public var showsApplePart: Bool {
        switch phase {
        case .notAvailable(.signedOut), .notAvailable(.productMissing): return true
        case .notAvailable, .loading: return false
        case .failed(.load): return false
        default: return true
        }
    }

    /// The pass is for sale to this member (ways in read it).
    public var onSale: Bool { showsApplePart && !plans.isEmpty }
}

/// Runs buying, delivering and restoring for the signed-in member. One desk lives as long as the app session.
@MainActor public final class ApplePassDesk {
    public private(set) var snapshot = ApplePassSnapshot() {
        didSet { if snapshot != oldValue { onChange?(snapshot) } }
    }
    public var onChange: (@MainActor (ApplePassSnapshot) -> Void)?
    /// The last read that belongs to the current member.
    public private(set) var overview: PlatformPassOverview?

    /// This build sells the pass. Off: closed like a country without the sale, before anything is read.
    private let sells: Bool
    private let store: any ApplePassStore
    private let viewer: @MainActor () -> ApplePassViewer
    private let read: @MainActor (_ storefront: String) async throws -> ApplePassRead
    private let deliver: @MainActor (_ signed: String) async -> ApplePassAnswer

    private var offer: ApplePassOffer?
    private var listener: Task<Void, Never>?
    private var generation = 0
    /// The read that is running, so the app root and a page that open together share one.
    private var reading: (person: ApplePassViewer, task: Task<Void, Never>)?
    /// The member the current snapshot belongs to.
    private var shownViewer: ApplePassViewer?
    /// The member whose purchase waits for approval; kept while the app runs.
    private var approvalViewer: ApplePassViewer?
    private var sending: Set<UInt64> = []
    /// Transactions the server decided for this member while the app runs. They are not sent again on their own.
    private var decided: Set<UInt64> = []

    public init(sells: Bool = true,
                store: any ApplePassStore,
                viewer: @escaping @MainActor () -> ApplePassViewer,
                read: @escaping @MainActor (_ storefront: String) async throws -> ApplePassRead,
                deliver: @escaping @MainActor (_ signed: String) async -> ApplePassAnswer) {
        self.sells = sells
        self.store = store
        self.viewer = viewer
        self.read = read
        self.deliver = deliver
    }

    deinit { listener?.cancel() }

    // MARK: Listening

    /// From app start. Handles pass products only; creator goods have their own listener.
    public func start() {
        guard listener == nil else { return }
        let updates = store.updates()
        listener = Task { [weak self] in
            for await transaction in updates {
                guard !Task.isCancelled, let self else { return }
                await self.received(transaction)
            }
        }
    }

    func received(_ transaction: ApplePassTransaction) async {
        guard ApplePassProducts.isPass(transaction.productID, offer: offer) else { return }
        guard case .player = viewer() else { return } // it stays unfinished; the next sign-in sends it
        let decidedBefore = decided.contains(transaction.id)
        if offer?.accountCode == nil || shownViewer != viewer() { await refresh() }
        // A refund repeats an id that was decided before, so only a decision from the read above ends it here.
        if !decidedBefore, decided.contains(transaction.id) { return }
        guard transaction.sendsAutomatically(for: currentCode), !sending.contains(transaction.id) else { return }
        await settle([transaction], automatic: true)
    }

    /// The member's code, only while the last read belongs to the member who is signed in now.
    private var currentCode: UUID? { shownViewer == viewer() ? offer?.accountCode : nil }

    // MARK: Reading

    private var busy: Bool {
        if snapshot.restoring || !sending.isEmpty { return true }
        if case .buying = snapshot.phase { return true }
        return false
    }

    /// Reads the storefront, the server and Apple's prices, and sends what is still unfinished.
    public func refresh() async {
        let person = viewer()
        if let reading, reading.person == person { return await reading.task.value }
        let task = Task { await self.readAll() }
        reading = (person, task)
        await task.value
        if reading?.task == task { reading = nil }
    }

    private func readAll() async {
        let person = viewer()
        if person != shownViewer { reset(for: person) } else if busy { return }
        generation += 1
        guard sells else { return close(.storefront) }
        let ticket = generation
        let country = await store.storefront()
        guard ticket == generation, person == viewer() else { return }
        guard let country, ApplePassStorefronts.sells(country) else { return close(.storefront) }
        if person == .merchant { return close(.merchant) }
        let value: ApplePassRead
        do { value = try await read(country) } catch {
            // What was paid stays visible while the server is not reachable.
            guard ticket == generation, person == viewer(), !holdsPayment else { return }
            snapshot.plans = []
            snapshot.phase = .failed(.load)
            return
        }
        guard ticket == generation, person == viewer() else { return }
        offer = value.offer
        overview = value.overview
        if case .player = person {
            let open = await openTransactions()
            guard ticket == generation, person == viewer() else { return }
            if !open.isEmpty { return await settle(open, automatic: true) }
        }
        await show(value, country: country, person: person, ticket: ticket)
    }

    private func show(_ value: ApplePassRead, country: String, person: ApplePassViewer, ticket: Int) async {
        var products: [ApplePassStoreProduct] = []
        if case .player = person, let offer = value.offer, offer.available, !offer.products.isEmpty {
            products = (try? await store.products(offer.products.map(\.productID))) ?? []
        }
        var refundable = false
        if value.overview.holding.active { refundable = await ownTransaction() != nil }
        guard ticket == generation, person == viewer() else { return }
        let sale = ApplePassSale.decide(storefront: country, viewer: person, offer: value.offer, products: products)
        var next = snapshot
        if case .open(let plans) = sale { next.plans = plans } else { next.plans = [] }
        next.refundable = refundable
        // While the server does not sell, only a pass bought through Apple changes the page.
        if let offer = value.offer, case .player = person, value.overview.holding.active, offer.available || refundable {
            approvalViewer = nil
            next.phase = .owned(validTo: value.overview.holding.coverageEnd ?? value.overview.holding.validTo)
            snapshot = next // one change, so the page never sees plans of one phase with the state of another
            return
        }
        switch sale {
        case .closed(let reason): next.phase = .notAvailable(reason)
        case .open: next.phase = approvalViewer == person ? .waitingForApproval : .ready
        }
        snapshot = next
    }

    private func reset(for person: ApplePassViewer) {
        shownViewer = person
        decided = []
        offer = nil
        overview = nil
        snapshot = ApplePassSnapshot()
    }

    private func close(_ reason: ApplePassClosed) {
        overview = nil
        var next = snapshot
        next.plans = []
        next.refundable = false
        next.phase = .notAvailable(reason)
        snapshot = next
    }

    private var holdsPayment: Bool {
        switch snapshot.phase {
        case .owned, .waitingForApproval, .delivering, .failed(.undelivered), .failed(.support): return true
        default: return false
        }
    }

    /// This member's unfinished pass transactions.
    private func openTransactions() async -> [ApplePassTransaction] {
        let code = currentCode
        return await store.unfinished().filter {
            ApplePassProducts.isPass($0.productID, offer: offer) && $0.sendsAutomatically(for: code) && !sending.contains($0.id) && !decided.contains($0.id)
        }
    }

    private func ownTransaction() async -> ApplePassTransaction? {
        guard let code = currentCode else { return nil }
        return await store.owned().first { ApplePassProducts.isPass($0.productID, offer: offer) && $0.accountCode == code }
    }

    // MARK: Buying

    public func buy(planCode: String) async {
        guard AgeSessionGate.shared.enter(.paidOrders) else { return }
        let person = viewer()
        guard snapshot.phase.offersPurchase, !busy, person == shownViewer, case .player = person,
              let code = offer?.accountCode, let plan = snapshot.plans.first(where: { $0.code == planCode }) else { return }
        generation += 1 // a read that is still running must not replace the purchase
        snapshot.phase = .buying(planCode: planCode)
        // The country can change while the page is open.
        guard ApplePassStorefronts.sells(await store.storefront()) else { return close(.storefront) }
        guard person == viewer() else { return }
        let result: ApplePassPurchaseResult
        do { result = try await store.purchase(productID: plan.productID, accountCode: code) } catch {
            guard person == viewer() else { return }
            // Apple can fail after the payment. Never offer the purchase again before looking.
            let open = await openTransactions()
            guard person == viewer() else { return }
            if open.isEmpty { snapshot.phase = .failed(.purchase) } else { await settle(open, automatic: true) }
            return
        }
        // Another member signed in meanwhile: the payment stays unfinished for the member who paid.
        guard person == viewer(), person == shownViewer else { return }
        switch result {
        case .paid(let transaction):
            guard transaction.accountCode == nil || transaction.accountCode == code else {
                snapshot.phase = .failed(.otherAccount)
                return
            }
            await settle([transaction], automatic: false)
        case .waitingForApproval:
            approvalViewer = person
            snapshot.phase = .waitingForApproval
        case .cancelled: snapshot.phase = .ready
        case .unverified: snapshot.phase = .failed(.support)
        }
    }

    // MARK: Delivering

    /// Sends the member's transactions and shows the result. In the automatic sending a pass of another account stays
    /// silent: only a purchase or "Restore Purchases" may tell it.
    private func settle(_ transactions: [ApplePassTransaction], automatic: Bool) async {
        guard !transactions.isEmpty else { return }
        generation += 1
        let person = viewer()
        snapshot.phase = .delivering
        let answers = await send(transactions)
        guard person == viewer(), person == shownViewer else { return }
        approvalViewer = nil
        if let failure = Self.paidFailure(answers), !(automatic && failure == .otherAccount) {
            snapshot.phase = .failed(failure)
            return
        }
        if let until = Self.activeUntil(answers) {
            snapshot.phase = .owned(validTo: until)
            snapshot.refundable = await ownTransaction() != nil
            return
        }
        await readAll()
    }

    /// One request per transaction. Finishes a transaction only after the server gave one of the three states.
    private func send(_ transactions: [ApplePassTransaction]) async -> [ApplePassAnswer] {
        var answers: [ApplePassAnswer] = []
        for transaction in transactions where !sending.contains(transaction.id) {
            sending.insert(transaction.id)
            let answer = await deliver(transaction.signed)
            if answer.finishesTransaction { await store.finish(transaction.id) }
            sending.remove(transaction.id)
            if answer.finishesTransaction || answer == .refused(.otherAccount) { decided.insert(transaction.id) }
            answers.append(answer)
        }
        return answers
    }

    /// Anything paid and not answered outranks a given pass: the member must not lose it from sight.
    static func paidFailure(_ answers: [ApplePassAnswer]) -> ApplePassFailure? {
        let refusals = answers.compactMap { answer -> ApplePassRefusal? in
            if case .refused(let refusal) = answer { return refusal }
            return nil
        }
        if refusals.contains(where: { $0 == .temporary || $0 == .disabled || $0 == .signedOut }) { return .undelivered }
        if refusals.contains(where: { $0 == .invalid || $0 == .sandboxNotAllowed }) { return .support }
        if refusals.contains(.otherAccount) { return .otherAccount }
        return nil
    }

    private static func activeUntil(_ answers: [ApplePassAnswer]) -> String?? {
        for answer in answers.reversed() {
            if case .granted(.active, let until) = answer { return .some(until) }
        }
        return nil
    }

    // MARK: Restoring

    /// The only place that sends transactions of any account, so only here a person learns that a pass belongs to another.
    public func restore() async {
        let person = viewer()
        guard case .player = person, person == shownViewer, !busy, snapshot.phase != .delivering else { return }
        generation += 1
        let before = snapshot.phase
        snapshot.restoring = true
        do {
            guard try await store.sync() else {
                if person == shownViewer { snapshot.restoring = false }
                return
            }
        } catch {
            guard person == viewer(), person == shownViewer else { return }
            snapshot.restoring = false
            snapshot.phase = .failed(.restore)
            return
        }
        var seen: Set<UInt64> = []
        let known = offer
        let found = (await store.unfinished() + (await store.owned())).filter {
            ApplePassProducts.isPass($0.productID, offer: known) && seen.insert($0.id).inserted
        }
        guard person == viewer(), person == shownViewer else { return }
        let answers = await send(found)
        guard person == viewer(), person == shownViewer else { return }
        snapshot.restoring = false
        if let until = Self.activeUntil(answers) {
            approvalViewer = nil
            snapshot.phase = .owned(validTo: until)
            snapshot.refundable = await ownTransaction() != nil
        } else if let failure = Self.paidFailure(answers) {
            snapshot.phase = .failed(failure)
        } else if case .owned = before {
            await refresh()
        } else {
            snapshot.phase = .failed(.nothingToRestore)
        }
    }

    // MARK: After a failure, refunds

    /// The one action under a failure.
    public func retry() async {
        guard case .failed = snapshot.phase else { return }
        await refresh()
    }

    /// Apple's refund sheet. The server hears the result from Apple. Nil when there is nothing to refund here.
    public func requestRefund() async throws -> Bool? {
        guard let transaction = await ownTransaction() else { return nil }
        return try await store.requestRefund(transaction.id)
    }
}
