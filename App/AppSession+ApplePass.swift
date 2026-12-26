import CheinDesign
import CheinRoute
import Foundation
import L12Passes
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The pass sold through Apple, for one app session: the desk (Core rules), the page's model (L12) and the way in on
/// the player's own page. `ReleaseCommerce` and `MPCommerceGate` are not touched: they still close every other payment.
@MainActor final class ApplePassRuntime {
    private static var current: ApplePassRuntime?

    let desk: ApplePassDesk
    let shop = L12PassShop()
    private weak var session: AppSession?

    /// One runtime per session, so the page, the own page and the listener share one state.
    static func shared(for session: AppSession) -> ApplePassRuntime {
        if let current, current.session === session { return current }
        let runtime = ApplePassRuntime(session: session)
        current = runtime
        return runtime
    }

    private init(session: AppSession) {
        self.session = session
        desk = ApplePassDesk(
            sells: MPCommerceGate.applePassOnSale,
            store: ApplePassStoreKitStore(),
            viewer: { [weak session] in session?.applePassViewer ?? .signedOut },
            read: { [weak session] storefront in
                guard let session, let client = session.makeApplePassClient() else { throw APIError.notConfigured }
                return try await client.read(storefront: storefront, token: session.passReadToken())
            },
            deliver: { [weak session] signed in
                guard let session, let token = session.passReadToken(), let client = session.makeApplePassClient() else {
                    return .refused(.signedOut)
                }
                return await client.deliver(signedTransaction: signed, token: token)
            })
        desk.onChange = { [weak self] in self?.show($0) }
        shop.onBuy = { [weak self] code in await self?.desk.buy(planCode: code) }
        shop.onRestore = { [weak self] in await self?.restore() }
        shop.onRetry = { [weak self] in await self?.desk.retry() }
        shop.onRefund = { [weak self] in await self?.refund() ?? false }
    }

    private func restore() async {
        guard session?.passReadToken() != nil else {
            PlayerJourneySignInBridge.shared.request()
            return
        }
        await desk.restore()
    }

    /// True unless Apple's refund sheet could not open.
    private func refund() async -> Bool {
        do { return try await desk.requestRefund() != nil } catch { return false }
    }

    private func show(_ snapshot: ApplePassSnapshot) {
        shop.plans = snapshot.plans.map {
            L12PassPlan(code: $0.code, price: $0.priceText, validDays: $0.validDays)
        }
        shop.restoring = snapshot.restoring
        shop.refundable = snapshot.refundable
        shop.phase = Self.phase(snapshot.phase)
    }

    static func phase(_ phase: ApplePassPhase) -> L12PassShop.Phase {
        switch phase {
        case .loading: return .closed
        case .notAvailable: return .closed
        case .ready: return .ready
        case .buying: return .buying
        case .waitingForApproval: return .waitingForApproval
        case .delivering: return .delivering
        case .owned: return .owned
        case .failed(let failure):
            switch failure {
            case .load: return .closed
            case .purchase: return .failed(.purchase)
            case .undelivered: return .failed(.undelivered)
            case .support: return .failed(.support)
            case .otherAccount: return .failed(.otherAccount)
            case .nothingToRestore: return .failed(.nothingToRestore)
            case .restore: return .failed(.restore)
            }
        }
    }

    /// The membership page in the Apple case; nil leaves the page to the read it always had.
    func membership() async -> L12LiveMembership? {
        await desk.refresh()
        let snapshot = desk.snapshot
        guard snapshot.showsApplePart, let overview = desk.overview else { return nil }
        let holding = overview.holding
        var until: String?
        if holding.active { until = holding.coverageEnd ?? holding.validTo }
        var active = holding.active
        if case .owned(let value) = snapshot.phase {
            active = true
            until = value ?? until
        }
        let day = MPParityChinaClock.dotDay(until)
        return L12LiveMembership(
            pageState: active ? "active" : "normal", active: active, validTo: day.isEmpty ? nil : day,
            daysTotal: holding.active ? holding.daysTotal : nil, daysRemaining: holding.active ? holding.daysRemaining : nil,
            libraryCount: overview.libraryCount, plans: [], purchasesEnabled: false, soldThroughApple: true)
    }
}

/// The way in on the player's own page.
@MainActor final class ApplePassEntryLive: CheinPassEntryData {
    private weak var session: AppSession?

    init(session: AppSession) { self.session = session }

    func passEntry() async -> CheinPassEntry? {
        guard let session else { return nil }
        let desk = ApplePassRuntime.shared(for: session).desk
        await desk.refresh()
        guard desk.snapshot.onSale else { return await ownedElsewhere(session) }
        guard case .owned(let until) = desk.snapshot.phase else { return CheinPassEntry(active: false, validTo: nil) }
        let day = MPParityChinaClock.dotDay(until)
        return CheinPassEntry(active: true, validTo: day.isEmpty ? nil : day)
    }

    /// No sale here (China and every other country): only a member who already holds a pass gets the row, and it opens
    /// nothing. No pass, a guest, a merchant view or a failed read: no row.
    private func ownedElsewhere(_ session: AppSession) async -> CheinPassEntry? {
        guard !session.mpViewerIsMerchant, let token = session.passReadToken(), let reader = session.makePlatformPassReader(),
              let overview = try? await reader.overview(token: token, viewerIsMerchant: false), !Task.isCancelled,
              session.passReadToken() == token else { return nil }
        return Self.ownedRow(overview.holding)
    }

    static func ownedRow(_ holding: PlatformPassHolding) -> CheinPassEntry? {
        guard holding.active else { return nil }
        let day: String = MPParityChinaClock.dotDay(holding.coverageEnd ?? holding.validTo)
        return CheinPassEntry(active: true, validTo: day.isEmpty ? nil : day, readOnly: true)
    }
}

extension AppSession {
    var applePassViewer: ApplePassViewer {
        guard passReadToken() != nil, let account else { return .signedOut }
        return mpViewerIsMerchant ? .merchant : .player(key: String(account.id))
    }

    /// Two requests only (`ApplePassClient`). The approved route list still decides on the production host.
    func makeApplePassClient() -> ApplePassClient? {
        guard let base = currentRuntimeDependencyContext?.baseURL ?? regionalConfiguration?.apiConfiguration?.baseURL,
              let configuration = try? APIConfiguration(baseURL: base) else { return nil }
        return ApplePassClient(configuration: configuration, transport: composition.makeTransport())
    }
}

/// On the app root: Apple's transaction updates from app start, unfinished transactions after sign-in and whenever the
/// app comes back to the front.
struct ApplePassSessionTasks: ViewModifier {
    @ObservedObject var session: AppSession
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .task { ApplePassRuntime.shared(for: session).desk.start() }
            .task(id: session.applePassViewer) { await ApplePassRuntime.shared(for: session).desk.refresh() }
            .onChange(of: phase) { _, next in
                guard next == .active else { return }
                Task { await ApplePassRuntime.shared(for: session).desk.refresh() }
            }
    }
}
