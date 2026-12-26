import CheinRoute
import SwiftUI
import CheinDesign

public enum L11Checkout {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "activity-detail",
            title: "活动详情",
            states: ["normal", "joined", "sold-out", "ended", "cancelled", "owner", "gate", "loading", "error", "empty", "missing-param", "no-tickets", "review-failed", "cancel-blocked"]
        ),
        CheinPageSpec(
            id: "official-detail",
            title: "官方活动",
            states: ["normal", "joined", "ended", "loading", "error", "refreshing", "missing", "unavailable", "network", "data", "paused", "settling", "offline", "invalid", "soon", "wait-start", "unsupported", "theme", "explore", "blocked", "policy", "recovery", "organizer", "collective", "collective-plain", "topic-miss", "checkin-soon", "checkin-open", "checkin-code", "checked-in", "checkin-closed", "contact-host"]
        ),
        CheinPageSpec(
            id: "checkout",
            title: "结算",
            states: ["normal", "unchecked", "no-participant", "participant-error", "free", "loading", "error", "submit-failed", "paying", "failed", "pending", "nonrefundable", "sold-out", "waitlist", "offered", "closed", "already", "gate", "missing-param", "quote", "quote-refused", "price-changed", "pending-order", "pay-unavailable", "family", "member-discount"]
        ),
        CheinPageSpec(
            id: "checkout-success",
            title: "支付成功",
            states: ["normal", "free"]
        ),
        CheinPageSpec(
            id: "participant-pick",
            title: "参与人信息",
            states: ["normal", "max", "empty", "loading", "error"]
        ),
        // N2 (12-20): official ops from proto ticketing-a/official-ops.js (CheinAppRoot routes these ids here).
        CheinPageSpec(
            id: "official-inbox",
            title: "官方活动邀约",
            states: ["normal", "loading", "error", "empty", "signed-out", "refreshing", "submitting", "action-error"]
        ),
        CheinPageSpec(
            id: "official-mine",
            title: "我发布的",
            states: ["normal", "loading", "error", "no-permission", "empty", "refreshing", "recover-error", "stats"]
        ),
        CheinPageSpec(
            id: "official-organizer",
            title: "主办控制台",
            states: ["ready", "loading", "missing", "denied", "error", "account", "blocked", "unknown", "paused", "form-error", "submitting", "success", "recovery"]
        )
    ]
}

private enum L11PreviewKey: EnvironmentKey {
    static let defaultValue = false
}

private enum L11OrdersKey: EnvironmentKey {
    static let defaultValue: (@MainActor () -> AnyView)? = nil
}

extension EnvironmentValues {
    var l11CheckoutPreviewEnabled: Bool {
        get { self[L11PreviewKey.self] }
        set { self[L11PreviewKey.self] = newValue }
    }

    var l11Orders: (@MainActor () -> AnyView)? {
        get { self[L11OrdersKey.self] }
        set { self[L11OrdersKey.self] = newValue }
    }
}

extension View {
    /// Only the standalone review host opts into local prices, sample participants and timed results.
    public func l11CheckoutPreview(_ enabled: Bool) -> some View {
        environment(\.l11CheckoutPreviewEnabled, enabled)
    }

    /// The host resolves the current account at presentation. No identifiers come from the checkout URL.
    public func l11CheckoutOrders(_ orders: @escaping @MainActor () -> AnyView) -> some View {
        environment(\.l11Orders, orders)
    }
}

public struct L11CheckoutRoot: View {
    @Environment(\.l11CheckoutPreviewEnabled) private var previewEnabled
    private let pageID: String
    private let state: String
    private let params: [String: String]

    public init(pageID: String = "activity-detail", state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        self.state = state
        self.params = params
    }

    @ViewBuilder
    public var body: some View {
        #if DEBUG
        if L11LiveSample.handles(pageID, state) {
            // CheinHost pictures of the page Release draws, with scripted answers (`L11LiveSample`).
            L11LiveSample.root(pageID: pageID, state: state)
        } else {
            main
        }
        #else
        main
        #endif
    }

    @ViewBuilder
    private var main: some View {
        if previewEnabled {
            preview
        } else if L11LiveDetailRoute.isLive(pageID), let data = CheinData.resolve(L11CheckoutData.self) {
            // QA-201: the event pages read the server (guests too); a field it does not send stays hidden.
            L11LiveDetailRoot(pageID: pageID, rawID: params["id"], data: data, asksCancel: params["cancel"] == "1")
        } else if L11OfficialLive.serves(pageID), let ops = CheinData.resolve(L11OfficialOpsData.self) {
            // 官方活动邀约 / 我发布的 read and answer the server (`L11OfficialOpsData`); the lane stack carries the page's
            // toasts, confirmations and the push to 登录. The pages draw no sample while `l11OfficialOps` is set.
            L11CheckoutPreview(pageID: pageID, state: "normal", params: [:])
                .environment(\.l11OfficialOps, ops)
                .environment(\.l11Organizer, CheinData.resolve(L11OrganizerData.self))
        } else if pageID == "official-organizer", let organizer = CheinData.resolve(L11OrganizerData.self) {
            // 主办控制台 reads publish-check and the event and sends the commands (`L11OrganizerData`); `id` is the event.
            L11CheckoutPreview(pageID: pageID, state: "normal", params: [:])
                .environment(\.l11Organizer, organizer)
                .environment(\.l11OrganizerEventID, params["id"])
                .environment(\.l11OfficialOps, CheinData.resolve(L11OfficialOpsData.self))
        } else if L11Official.ids.contains(pageID) {
            // Without the live data (no session): the honest state, never samples.
            L11OfficialUnavailable(pageID: pageID)
        } else {
            // PR #1104: no way into this branch is left in Release (checkout / checkout-success / participant-pick are
            // the app's own sign-up sheet; the detail pages read the registered live data). A DEBUG `chein://page/…` link
            // that still names one opens the activity list, as 看看其他活动 does.
            CheinRoutedPage(id: L11CheckoutRoot.fallbackPage)
        }
    }

    /// Where a page of this lane with no live route opens instead.
    static let fallbackPage = "activity-list"

    @ViewBuilder private var preview: some View {
        #if DEBUG
        if L11LiveCheckoutSample.states.contains(state), ["checkout", "participant-pick", "checkout-success"].contains(pageID) {
            // ui-3 pictures of the live sign-up (host-states.txt): the app's live parts with scripted data.
            L11LiveCheckoutSample(pageID: pageID, state: state)
        } else if L11ShareSample.states.contains(state) {
            L11CheckoutPreview(pageID: pageID, state: "normal", params: params)
                .modifier(L11ShareSample(official: pageID == "official-detail", state: state))
        } else {
            L11CheckoutPreview(pageID: pageID, state: state, params: params)
        }
        #else
        L11CheckoutPreview(pageID: pageID, state: state, params: params)
        #endif
    }
}

private struct L11CheckoutPreview: View {
    @State private var store: L11Store

    init(pageID: String = "activity-detail", state: String = "normal", params: [String: String] = [:]) {
        let store = L11Store()
        // A routed URL cannot supply receipt amounts. Internal checkout uses the existing store.
        store.bootstrap(pageID: pageID, state: state, params: pageID == "checkout-success" ? [:] : params)
        _store = State(wrappedValue: store)
    }

    var body: some View {
        CheinLaneStack(path: Binding(get: { store.path }, set: { store.path = $0 })) {
            L11Page(store: store, id: store.rootPage, state: store.rootState)
        } destination: { dest in
            L11Page(store: store, id: dest.id, state: dest.state, params: dest.params)
        }
        #if os(iOS)
        .fullScreenCover(item: $store.orderDestination, content: ordersPage)
        #else
        .sheet(item: $store.orderDestination, content: ordersPage)
        #endif
        .preference(key: CheinInnerNavigation.self, value: !store.path.isEmpty)
        .onDisappear { store.stopPaymentPreview() }
        .animation(CheinMotion.push, value: store.path.count)
        .overlay {
            L11SheetStage(sheet: Binding(get: { store.sheet }, set: { store.sheet = $0 })) { item, dismiss in
                sheetBody(item, dismiss: dismiss)
            }
        }
        .overlay {
            if let dialog = store.dialog {
                switch dialog {
                case .ticketFull, .ownerConfirm, .ownerDone, .deleteParticipant, .reward, .address, .more:
                    L11Prompt(store: store, dialog: dialog)
                default:
                    L11DialogOverlay(store: store, dialog: dialog)
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toastText {
                L11ToastBanner(text: toast)
            }
        }
        .cheinHaptic(store.haptic, trigger: store.hapticTick)
        .onChange(of: store.toastText) { _, next in
            guard let next else { return }
            Task {
                try? await Task.sleep(for: .seconds(2))
                if store.toastText == next {
                    store.toastText = nil
                }
            }
        }
    }

    private func ordersPage(_ destination: L11Dest) -> some View {
        CheinRoutedPage(id: destination.id, state: destination.state, params: destination.params)
            .environment(\.cheinLocalBack) { [weak store] in store?.orderDestination = nil }
            .cheinOwnsNavigation()
    }

    @ViewBuilder
    private func sheetBody(_ item: L11Sheet, dismiss: @escaping () -> Void) -> some View {
        if item == .review {
            L11ReviewSheet(store: store)
        } else if item == .participantForm {
            L11ParticipantForm(store: store)
        } else if item == .share {
            L11ShareSheet(store: store)
        } else {
            L11SheetHost(store: store, sheet: item, closeSheet: dismiss)
        }
    }
}

struct L11Page: View {
    var store: L11Store
    var id: String
    var state: String = "normal"
    var params: [String: String] = [:]
    /// Set on the live official-ops pages: an event they open is the routed live page, never the sample detail.
    @Environment(\.l11OfficialOps) private var officialLive
    /// Set on the live 主办控制台 and the live pages that push it.
    @Environment(\.l11Organizer) private var organizerLive
    @Environment(\.l11OrganizerEventID) private var organizerRootID

    var body: some View {
        page
            // System edge swipe-back. A pushed page keeps the system back now (l11Nav, rule R1); the probe stays for
            // a lane root that a host pushes without setting `cheinPushedPage`.
            .cheinSystemSwipeBack(store.path.isEmpty ? nil : true)
    }

    @ViewBuilder
    private var page: some View {
        switch id {
        case "activity-detail":
            ActivityDetailView(store: store)
        case "official-detail" where officialLive != nil:
            L11ExternalPage(store: store, id: id, state: state, params: params)
        case "official-detail" where organizerLive != nil:
            // 主办控制台's event row: the live event page, never the sample detail.
            L11ExternalPage(store: store, id: id, state: state, params: params)
        case "official-detail":
            OfficialDetailView(store: store)
        case "checkout":
            CheckoutView(store: store)
        case "checkout-success":
            CheckoutSuccessView(store: store)
        case "participant-pick":
            ParticipantPickView(store: store)
        case "official-inbox":
            OfficialInboxView(store: store, state: state)
        case "official-mine":
            OfficialMineView(store: store, state: state)
        case "official-organizer":
            if let organizerLive {
                OfficialOrganizerLiveView(store: store, data: organizerLive, rawID: params["id"] ?? organizerRootID)
            } else {
                OfficialOrganizerView(store: store, state: state)
            }
        default:
            L11ExternalPage(store: store, id: id, state: state, params: params)
        }
    }
}

struct L11ExternalPage: View {
    var store: L11Store
    var id: String
    var state: String = "normal"
    var params: [String: String] = [:]
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinRoutedPage(id: id, state: state, params: params) { laneFallback }
    }

    @ViewBuilder private var laneFallback: some View {
        L11Scroll {
            Text(L11Pages.title(for: id).text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CheinSpace.side)
        }
        .l11Nav(title: L11Pages.title(for: id).text(lang), back: { store.pop() }, trailing: { EmptyView() })
    }
}

#Preview("Activity") {
    L11CheckoutRoot(pageID: "activity-detail", state: "normal")
        .l11CheckoutPreview(true)
}

#Preview("Checkout") {
    L11CheckoutRoot(pageID: "checkout", state: "normal")
        .l11CheckoutPreview(true)
}

#Preview("Checkout English") {
    L11CheckoutRoot(pageID: "checkout", state: "normal")
        .l11CheckoutPreview(true)
        .environment(\.cheinLang, .en)
}
