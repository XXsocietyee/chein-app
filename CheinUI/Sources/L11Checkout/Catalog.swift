import CheinRoute
import SwiftUI
import CheinDesign

public enum L11Checkout {
    public static let pages: [CheinPageSpec] = [
        CheinPageSpec(
            id: "activity-detail",
            title: "活动详情",
            states: ["normal", "joined", "sold-out", "ended", "cancelled", "owner", "gate", "loading", "error", "empty", "missing-param"]
        ),
        CheinPageSpec(
            id: "official-detail",
            title: "官方活动",
            states: ["normal", "joined", "ended", "loading", "error"]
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
        )
    ]
}

public struct L11CheckoutRoot: View {
    @State private var store: L11Store

    public init(pageID: String = "activity-detail", state: String = "normal", params: [String: String] = [:]) {
        let store = L11Store()
        // A routed URL cannot supply receipt amounts. Internal checkout uses the existing store.
        store.bootstrap(pageID: pageID, state: state, params: pageID == "checkout-success" ? [:] : params)
        _store = State(wrappedValue: store)
    }

    public var body: some View {
        NavigationStack(path: Binding(get: { store.path }, set: { store.path = $0 })) {
            L11Page(store: store, id: store.rootPage)
                .navigationDestination(for: L11Dest.self) { dest in
                    L11Page(store: store, id: dest.id, state: dest.state, params: dest.params)
                }
        }
        #if os(iOS)
        .fullScreenCover(item: $store.orderDestination, content: ordersPage)
        #else
        .sheet(item: $store.orderDestination, content: ordersPage)
        #endif
        .preference(key: CheinInnerNavigation.self, value: !store.path.isEmpty)
        .onDisappear { store.stopPaymentPreview() }
        .animation(CheinMotion.push, value: store.path.count)
        .accessibilityHidden(store.sheet != nil || store.dialog != nil)
        .overlay {
            L11SheetStage(sheet: Binding(get: { store.sheet }, set: { store.sheet = $0 }), covered: store.dialog != nil, onLift: { store.pulse(.light) }) { item, dismiss in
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

    var body: some View {
        page
            .l11SwipeBack(enabled: store.path.isEmpty == false) { store.pop() }
    }

    @ViewBuilder
    private var page: some View {
        switch id {
        case "activity-detail":
            ActivityDetailView(store: store)
        case "official-detail":
            OfficialDetailView(store: store)
        case "checkout":
            CheckoutView(store: store)
        case "checkout-success":
            CheckoutSuccessView(store: store)
        case "participant-pick":
            ParticipantPickView(store: store)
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
}

#Preview("Checkout") {
    L11CheckoutRoot(pageID: "checkout", state: "normal")
}

#Preview("Checkout English") {
    L11CheckoutRoot(pageID: "checkout", state: "normal")
        .environment(\.cheinLang, .en)
}
