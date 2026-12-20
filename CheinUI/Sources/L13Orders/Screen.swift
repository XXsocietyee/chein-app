import CheinRoute
import SwiftUI
import CheinDesign

public struct L13OrdersRoot: View {
    private let pageID: String
    private let state: String
    private let params: [String: String]
    @StateObject private var session = L13Session()
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinLang) private var lang

    /// `params` are the prototype push params (`{ id }` for an order, ticket or coupon).
    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        self.state = state
        self.params = params
    }

    public var body: some View {
        CheinLaneStack(path: $session.path) {
            L13Page(id: pageID, state: state, params: params)
                .modifier(L13RootBack())
        } destination: { hop in
            L13Page(id: hop.id, state: hop.state, zoom: hop.zoom, params: hop.params)
                .id(hop)
        } chrome: { page in
            page
                .tint(CheinColor.textPrimary)
                .cheinGround(.content)
                .overlay { L13SheetStack() }
                .overlay { L13Overlay() }
                .environmentObject(session)
        }
        #if os(iOS)
        .fullScreenCover(item: $session.projectDestination, content: projectsPage)
        #else
        .sheet(item: $session.projectDestination, content: projectsPage)
        #endif
        .preference(key: CheinInnerNavigation.self, value: !session.path.isEmpty)
        .cheinHaptic(session.haptic, trigger: session.hapticTick)
        .onAppear { session.lang = lang }
        .onChange(of: lang) { _, new in session.lang = new }
        // Last, so the sheet stack and overlay above are inside it too (they read L13Session and
        // crashed with "No ObservableObject of type L13Session" when it sat before them).
        .environmentObject(session)
    }

    private func projectsPage(_ destination: L13Hop) -> some View {
        CheinRoutedPage(id: destination.id, state: destination.state, params: destination.params)
            .cheinOwnsNavigation()
    }
}

/// The root page's back: inside another lane's stack it pops this lane's page, not the outer frame.
private struct L13RootBack: ViewModifier {
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLocalBack) private var localBack

    func body(content: Content) -> some View {
        content.onAppear { session.rootBack = localBack }
    }
}

struct L13Page: View {
    let id: String
    let state: String
    var zoom = false
    var params: [String: String] = [:]

    @EnvironmentObject private var session: L13Session

    var body: some View {
        page
            .modifier(L13PushSettle(zoom: zoom))
            .onAppear { session.adopt(page: id, params: params) }
    }

    private var ref: String? { params["id"] }

    @ViewBuilder
    private var page: some View {
        switch id {
        case CheinLink.to("order-list"):
            L13OrderListView(state: state)
        case CheinLink.to("order-detail"):
            L13OrderDetailView(state: state, ref: ref)
        case CheinLink.to("refund"):
            L13RefundView(state: state, ref: ref)
        case CheinLink.to("ticket-wallet"):
            L13TicketWalletView(state: state)
        case CheinLink.to("ticket-detail"):
            if session.data != nil && session.liveTickets == nil {
                // Live deep link: read the wallet first, then show this ticket (or the focus-missing block).
                L13TicketDetailLoading()
            } else if let ref, let ticket = session.tickets.first(where: { $0.id == ref }) {
                if let reason = session.codeBlockReason(for: ref) {
                    L13StatusBlock(title: reason)
                } else {
                    L13TicketDetailView(state: state, ticket: ticket)
                }
            } else {
                L13StatusBlock(title: L13Copy.focusMissing)
            }
        case CheinLink.to("coupon-wallet"):
            L13CouponWalletView(state: state)
        case CheinLink.to("coupon-detail"):
            L13CouponDetailView(state: state, ref: ref)
        case CheinLink.to("published-coupons"):
            L13PublishedCouponsView(state: state)
        default:
            CheinRoutedPage(id: id, state: state, params: params) {
                L13StatusBlock(title: L13Copy.unavailableTitle, detail: L13Copy.unavailableDetail, symbol: "exclamationmark.triangle")
            }
        }
    }
}

struct L13Chrome: ViewModifier {
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinPushedPage) private var pushed
    var title: CheinCopy
    var showsHeading = true
    var clear = false
    var glassBack = false
    var trailing: L13Sheet?
    var info = false
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            // Prototype pushed pages: large title under the back chevron, gliding to 17 pt on scroll.
            .navigationTitle(showsHeading ? title.text(lang) : "")
            .navigationBarTitleDisplayMode(showsHeading ? .large : .inline)
            .toolbar {
                // A pushed page has the system back; the stack root draws one only to leave the lane.
                if !pushed {
                    ToolbarItem(placement: .topBarLeading) {
                        CheinBackButton {
                            if session.path.isEmpty, let localBack {
                                localBack()
                            } else {
                                session.back()
                            }
                        }
                            .background {
                                Circle()
                                    .fill(.ultraThinMaterial)
                                    .opacity(glassBack ? 1 : 0)
                                    .animation(CheinMotion.glass, value: glassBack)
                            }
                    }
                    .l13OwnGlass()
                }
                if let trailing {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            session.sheet = trailing
                        } label: {
                            Image(systemName: info ? "info.circle" : "ellipsis")
                                .font(.chein(.body, weight: .semibold))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L13PressButtonStyle())
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text((info ? L13Copy.instructions : L13Copy.more).text(lang)))
                    }
                }
            }
            .toolbarBackground(clear ? .hidden : .automatic, for: .navigationBar)
            .l13ClearTopEdge(clear)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .cheinGround(.content)
    }
}

struct L13Overlay: View {
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            if let dialog = session.dialog {
                CheinColor.primaryText.opacity(0.72).ignoresSafeArea()
                    .onTapGesture { session.dialog = nil }
                VStack(spacing: CheinSpace.side) {
                    if dialog.destructive {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.chein(.title2, weight: .semibold))
                            .foregroundStyle(CheinColor.warning)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    L13Text(copy: dialog.title, style: .title3, weight: .bold, alignment: .center)
                        .frame(maxWidth: .infinity)
                    L13Text(copy: dialog.message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                        .frame(maxWidth: .infinity)
                    Button(action: session.confirmDialog) {
                        Text(dialog.confirm.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(dialog.destructive ? CheinColor.destructive : CheinColor.primaryText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.primaryFill, in: Capsule())
                    }
                    .buttonStyle(L13PressButtonStyle())
                    Button {
                        session.dialog = nil
                        session.pulse(.selection)
                    } label: {
                        Text(dialog.cancel.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L13PressButtonStyle())
                }
                .padding(CheinSpace.side)
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.sheet))
                .padding(CheinSpace.side)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if let hold = session.holdMenu {
                CheinColor.primaryText.opacity(0.45).ignoresSafeArea()
                    .onTapGesture { session.closeHold() }
                VStack(spacing: 0) {
                    ForEach(hold) { item in
                        Button {
                            session.closeHold()
                            item.run()
                        } label: {
                            HStack(spacing: CheinSpace.side) {
                                Text(item.title.text(lang))
                                    .font(.chein(.body))
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: item.symbol)
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.fieldHeight)
                        }
                        .buttonStyle(L13PressButtonStyle())
                    }
                }
                .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
                .padding(CheinSpace.side)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            VStack {
                if let toast = session.toastText {
                    Text(toast)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.side)
                }
                Spacer()
                if let undo = session.undo {
                    HStack(spacing: CheinSpace.side) {
                        Text(undo.message)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        Button(action: session.takeUndo) {
                            Text(L13Copy.undo.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: Capsule())
                    .padding(.horizontal, CheinSpace.side)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
            .animation(CheinMotion.pop, value: session.toastText)
            .animation(CheinMotion.pop, value: session.undo?.message)
        }
        .animation(CheinMotion.pop, value: session.dialog?.title.zh)
        .animation(CheinMotion.pop, value: session.holdMenu?.count)
    }
}

extension L13Sheet {
    var isMenu: Bool {
        switch self {
        case .orderListMenu, .orderDetailMenu, .ticketWalletMenu, .ticketDetailMenu, .couponWalletMenu, .map:
            true
        default:
            false
        }
    }
}

struct L13PushSettle: ViewModifier {
    var zoom: Bool
    @State private var arrived = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(zoom ? (arrived ? 1 : 0.86) : 1)
            .offset(x: zoom || arrived ? 0 : CheinSpace.sectionTop)
            .onAppear {
                withAnimation(CheinMotion.push) { arrived = true }
            }
    }
}

struct L13SheetStack: View {
    @EnvironmentObject private var session: L13Session

    var body: some View {
        GeometryReader { geo in
            let stack = session.sheetStack
            ZStack(alignment: .bottom) {
                if !stack.isEmpty {
                    CheinColor.primaryText
                        .opacity(0.45 * (1 - min(1, max(0, session.sheetDrag) / max(geo.size.height, 1))))
                        .ignoresSafeArea()
                        .onTapGesture { session.sheet = nil }
                }
                ForEach(Array(stack.enumerated()), id: \.element.id) { index, layer in
                    let top = index == stack.count - 1
                    L13SheetCard(layer: layer, top: top, height: geo.size.height)
                        .scaleEffect(top ? 1 : 0.92)
                        .offset(y: top ? 0 : CheinRadius.xs)
                        .zIndex(Double(index))
                        .transition(layer.kind.isMenu ? .scale(scale: 0.6).combined(with: .opacity) : .move(edge: .bottom))
                }
            }
            .animation(CheinMotion.sheet, value: stack.filter { !$0.kind.isMenu }.map(\.id))
            .animation(CheinMotion.pop, value: stack.filter(\.kind.isMenu).map(\.id))
        }
        .ignoresSafeArea(edges: .bottom)
    }
}

struct L13SheetCard: View {
    let layer: L13Presented
    let top: Bool
    let height: CGFloat
    @EnvironmentObject private var session: L13Session
    @State private var drag: CGFloat = 0
    @State private var glass = false
    @State private var dragOrigin: CGFloat?
    @State private var inZone = false
    @State private var feltZone = false
    @State private var settle: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
            header
            L13SheetHost(kind: layer.kind)
        }
        .background {
            RoundedRectangle(cornerRadius: CheinRadius.sheet, style: .continuous)
                .fill(.ultraThinMaterial)
                .opacity(glass ? 1 : 0)
        }
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, layer.kind.isMenu ? CheinSpace.side : 0)
        .padding(.bottom, layer.kind.isMenu ? CheinSpace.side : 0)
        .offset(y: top ? drag : 0)
        .onAppear {
            withAnimation(CheinMotion.glass) { glass = true }
        }
    }

    private var header: some View {
        VStack(spacing: CheinRadius.s) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinRadius.l + CheinRadius.s, height: CheinRadius.xs / 2 + 1)
                .padding(.top, CheinRadius.s)
                .frame(maxWidth: .infinity)
                .frame(minHeight: CheinHit.minimum)
                .accessibilityLabel(Text(L13Copy.adjustHeight.text(session.lang)))
            if layer.kind == .map || !layer.kind.isMenu {
                L13SheetTitle(kind: layer.kind)
            }
        }
        .overlay(alignment: .topTrailing) {
            if !layer.kind.isMenu {
                CheinGlassClose { session.sheet = nil }
                    .padding(.trailing, CheinRadius.s)
            }
        }
        .contentShape(Rectangle())
        .gesture(top && !layer.kind.isMenu ? dragGesture : nil)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                settle?.cancel()
                settle = nil
                if dragOrigin == nil { dragOrigin = drag }
                let raw = (dragOrigin ?? 0) + value.translation.height
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L13Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                    session.sheetDrag = max(0, drag)
                }
                let inside = drag > height * 0.45
                if inside {
                    if inZone == false {
                        inZone = true
                        feltZone = true
                        session.pulse(.light)
                    }
                } else {
                    inZone = false
                }
            }
            .onEnded { value in
                let origin = dragOrigin ?? 0
                dragOrigin = nil
                let projected = origin + value.predictedEndTranslation.height
                let velocity = value.velocity.height
                let motion = velocity == 0 ? CheinMotion.sheet : L13Feel.spring(response: 0.33, dampingFraction: 1, velocity: velocity)
                if projected > height * 0.45 {
                    if feltZone == false { session.pulse(.light) }
                    withAnimation(motion) {
                        drag = height
                        session.sheetDrag = height
                    }
                    settle = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(340))
                        guard !Task.isCancelled else { return }
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            drag = 0
                            session.sheetDrag = 0
                            session.sheet = nil
                        }
                    }
                } else {
                    withAnimation(motion) {
                        drag = 0
                        session.sheetDrag = 0
                    }
                }
                inZone = false
                feltZone = false
            }
    }
}

struct L13SheetTitle: View {
    let kind: L13Sheet
    @EnvironmentObject private var session: L13Session

    var body: some View {
        L13Text(copy: title, style: .title3, weight: .semibold, alignment: .center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinHit.minimum)
            .padding(.bottom, CheinRadius.s)
    }

    private var title: CheinCopy {
        switch kind {
        case .customerService: L13Copy.contact
        case .map: session.mapAddress ?? L13Copy.meeting
        case .share: L13Copy.share
        case .refundRules: L13Copy.refundRules
        case .team: L13Copy.teamSize
        case .seats: L13Copy.seatTitle(session.order().qty)
        case .stamp: L13Copy.stamps
        case .couponRules: L13Copy.couponHelp
        case .couponInfo: session.currentCoupon.name
        case .walletPass: L13Copy.addWalletTitle
        case .companionSeats: L13Copy.companionSeats
        case .squadInvite: L13Copy.inviteFriends
        case .seatClaim: L13Copy.claimSeat
        default: L13Copy.more
        }
    }
}

struct L13SheetHost: View {
    let kind: L13Sheet
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                content
                if kind.isMenu {
                    Button {
                        session.sheet = nil
                    } label: {
                        Text(L13Copy.cancel.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight)
                    }
                    .buttonStyle(L13PressButtonStyle())
                }
            }
            .padding(CheinSpace.side)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .orderListMenu:
            menu([
                row(L13Copy.invoices) { session.go("invoice-list") },
                row(L13Copy.coupons) { session.go("coupon-wallet") },
                row(L13Copy.tickets) { session.go("ticket-wallet") },
                row(L13Copy.contact) { session.sheet = .customerService }
            ])
        case .orderDetailMenu:
            menu([
                row(L13Copy.copyOrder) {
                    session.copyOutcome(session.order().number, L13Copy.orderCopied)
                },
                row(L13Copy.viewTickets) { session.go("ticket-wallet") },
                row(L13Copy.contact) { session.sheet = .customerService }
            ])
        case .ticketWalletMenu:
            menu([
                row(L13Copy.orders) { session.go("order-list") },
                row(L13Copy.coupons) { session.go("coupon-wallet") },
                row(L13Copy.invoices) { session.go("invoice-list") },
                row(L13Copy.refreshWallet) { session.toast(L13Copy.walletFresh, haptic: .success) }
            ])
        case .ticketDetailMenu:
            menu([
                row(L13Copy.viewOrder) {
                    let ticket = session.currentTicket
                    session.orderID = ticket.orderID
                    session.go("order-detail")
                },
                row(L13Copy.requestTicketRefund) { confirmTicketRefund() },
                row(L13Copy.contact) { session.sheet = .customerService }
            ])
        case .couponWalletMenu:
            menu([
                row(L13Copy.couponPrefs) { session.go("settings") },
                row(L13Copy.couponHelp) { session.sheet = .couponRules }
            ])
        case .customerService:
            serviceRows
        case .map:
            menu([
                row(L13Copy.appleMaps) { session.toast(L13Copy.openingApple, haptic: .light) },
                row(L13Copy.amap) { session.toast(L13Copy.openingAmap, haptic: .light) },
                row(L13Copy.copyAddress) {
                    session.copyOutcome(session.text(session.mapAddress ?? L13Copy.meeting), L13Copy.addressCopied)
                }
            ])
        case .share:
            menu([
                row(L13Copy.wechatFriend) { session.toast(L13Copy.sentWechat, haptic: .success) },
                row(L13Copy.moments) { session.toast(L13Copy.sharedMoments, haptic: .success) },
                row(L13Copy.copyLink) { session.copyOutcome(CheinLink.to("share"), L13Copy.linkCopied) },
                row(L13Copy.poster) { session.toast(L13Copy.posterReady, haptic: .success) },
                row(L13Copy.saveImage) { session.toast(L13Copy.savedPhotos, haptic: .success) }
            ])
        case .refundRules:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                ruleLine(L13Copy.ruleEarly)
                ruleLine(L13Copy.ruleLate)
                ruleLine(L13Copy.rulePoints)
                ruleLine(L13Copy.ruleSeats)
                CheinButton(L13Copy.gotIt.text(lang)) { session.sheet = nil }
            }
        case .team:
            teamSheet
        case .seats:
            seatsSheet
        case .stamp:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L13Text(copy: L13Copy.stampGoal, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                CheinButton(L13Copy.badgeWall.text(lang)) { session.go("badges") }
            }
        case .couponRules:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L13Text(copy: L13Copy.helpShow, style: .subhead, color: CheinColor.textSecondary)
                L13Text(copy: L13Copy.helpRefresh, style: .subhead, color: CheinColor.textSecondary)
                L13Text(copy: L13Copy.helpKeep, style: .subhead, color: CheinColor.textSecondary)
                CheinButton(L13Copy.gotIt.text(lang)) { session.sheet = nil }
            }
        case .couponInfo:
            couponInfo
        case .walletPass:
            L13WalletPass()
        case .companionSeats:
            companionSeats
        case .squadInvite:
            squadInvite
        case .seatClaim:
            seatClaim
        }
    }

    private func row(_ title: CheinCopy, _ run: @escaping () -> Void) -> L13SheetRow {
        L13SheetRow(title: title, subtitle: nil, run: {
            if let current = session.sheet, current.isMenu || current == .share {
                session.sheet = nil
            }
            run()
        })
    }

    private func menu(_ rows: [L13SheetRow]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows) { item in
                Button {
                    item.run()
                } label: {
                    Text(item.title.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight)
                }
                .buttonStyle(L13PressButtonStyle())
            }
        }
    }

    private var serviceRows: some View {
        VStack(spacing: 0) {
            service(L13Copy.liveSupport, L13Copy.liveSupportHours, "bubble.left") {
                session.go("channel-chat", params: ["name": L13Copy.cheinSupport.zh])
            }
            service(L13Copy.phoneSupport, L13Copy.phoneNumber, "phone") {
                session.sheet = nil
                session.ask(L13Dialog(
                    title: L13Copy.callTitle,
                    message: L13Copy.callDetail,
                    confirm: L13Copy.call,
                    cancel: L13Copy.cancel,
                    destructive: false,
                    onConfirm: { session.toast(L13Copy.calling, haptic: .light) }
                ))
            }
            service(L13Copy.complaint, L13Copy.complaintDetail, "square.and.pencil") {
                session.go("complaint")
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func ruleLine(_ copy: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Text("·")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
            L13Text(copy: copy, style: .subhead, color: CheinColor.textSecondary)
        }
    }

    private func service(_ title: CheinCopy, _ detail: CheinCopy, _ symbol: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: symbol)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L13Text(copy: title, style: .body, weight: .semibold)
                    L13Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L13RowPressStyle())
    }

    private var teamSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L13Text(
                copy: session.inviteOnly ? L13Copy.teamInviteNote : L13Copy.teamOpenNote,
                style: .subhead,
                color: CheinColor.textSecondary,
                alignment: .center
            )
            .frame(maxWidth: .infinity)
            ForEach([2, 3, 4], id: \.self) { count in
                Button {
                    session.go("team-create", params: ["size": String(count), "order": session.orderID])
                } label: {
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: "person.2")
                            .font(.chein(.body))
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L13Text(copy: L13Copy.teamOf(count), style: .body, weight: .semibold)
                            L13Text(copy: teamFit(count), style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L13PressButtonStyle())
            }
        }
    }

    private func teamFit(_ count: Int) -> CheinCopy {
        if count == 2 { return L13Copy.duoFit }
        if count == 6 { return L13Copy.sixFit }
        return L13Copy.recommended
    }

    private var seatsSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13Group {
                Button { session.toast(L13Copy.mySeat, haptic: .selection) } label: {
                    seatRow(L13Copy.meExplorer, L13Copy.claimedSelf)
                }
                .buttonStyle(L13RowPressStyle())
                Button { session.openShare() } label: {
                    seatRow(L13Copy.seatTwo, L13Copy.seatTwoDetail, chevron: true)
                }
                .buttonStyle(L13RowPressStyle())
            }
            L13Pill(title: L13Copy.sendSeat.text(lang), symbol: "square.and.arrow.up") { session.openShare() }
        }
    }

    private func seatRow(_ title: CheinCopy, _ detail: CheinCopy, chevron: Bool = false) -> some View {
        HStack(spacing: CheinSpace.side) {
            Image(systemName: "person")
                .font(.chein(.body))
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L13Text(copy: title, style: .body, weight: .semibold)
                L13Text(copy: detail, style: .footnote, color: CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
        }
        .foregroundStyle(CheinColor.textPrimary)
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var couponInfo: some View {
        let coupon = session.currentCoupon
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13Group {
                L13KVRow(label: L13Copy.stores.text(lang), value: coupon.merchant.text(lang))
                L13KVRow(label: L13Copy.terms.text(lang), value: coupon.detail.text(lang))
                L13KVRow(label: L13Copy.validUntil.text(lang), value: coupon.date.text(lang))
            }
            L13Pill(title: L13Copy.navigateStore.text(lang), role: .secondary) {
                session.openMap(coupon.shop ?? coupon.merchant)
            }
            CheinButton(L13Copy.gotIt.text(lang)) { session.sheet = nil }
        }
    }

    private var companionSeats: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.side) {
                L13Avatar(path: L13Pictures.linAvatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L13Text(copy: L13Copy.linGift, style: .body, weight: .semibold)
                    L13Text(copy: L13Copy.linEvent, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                L13Pill(title: L13Copy.claim.text(lang), fills: false, tall: false) {
                    session.sheet = .seatClaim
                }
            }
            HStack(spacing: CheinSpace.side) {
                L13Avatar(path: L13Pictures.ayouAvatar)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    L13Text(copy: L13Copy.ayouGift, style: .body, weight: .semibold)
                    L13Text(copy: L13Copy.ayouEvent, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                L13Text(copy: L13Copy.claimed, style: .footnote, color: CheinColor.success)
            }
            L13Pill(title: L13Copy.inviteCompanion.text(lang), role: .secondary) {
                session.sheet = .squadInvite
            }
        }
    }

    private var squadInvite: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L13Text(copy: L13Copy.inviteBlurb, style: .subhead, color: CheinColor.textSecondary)
            ForEach([
                (L13Copy.ayou, L13Copy.walksOften),
                (L13Copy.laoZhou, L13Copy.clubMember),
                (L13Copy.kiki, L13Copy.mutuals)
            ], id: \.0.zh) { person in
                Button {
                    session.toast(L13Copy.sentTo(person.0.text(lang)), haptic: .success)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: CheinRadius.xs) {
                            L13Text(copy: person.0, style: .body, weight: .semibold)
                            L13Text(copy: person.1, style: .footnote, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L13PressButtonStyle())
            }
            L13Pill(title: L13Copy.copyInvite.text(lang)) {
                session.copyOutcome(CheinLink.to("ticket-wallet"), L13Copy.inviteCopied)
            }
        }
    }

    private var seatClaim: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L13Avatar(path: L13Pictures.linAvatar, size: 64)
                .frame(maxWidth: .infinity)
            L13Text(copy: L13Copy.linGift, style: .title3, weight: .bold, alignment: .center)
                .frame(maxWidth: .infinity)
            L13Text(copy: L13Copy.linEvent, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
            L13Pill(title: L13Copy.claimSeatButton.text(lang)) {
                session.toast(L13Copy.claimedTicket, haptic: .success)
            }
            L13Pill(title: L13Copy.decline.text(lang), role: .secondary) {
                session.toast(L13Copy.declined, haptic: .selection)
            }
        }
    }

    private func confirmTicketRefund() {
        let ticket = session.currentTicket
        session.sheet = nil
        session.ask(L13Dialog(
            title: L13Copy.refundAsk,
            message: L13Copy.refundAskDetail,
            confirm: L13Copy.requestRefund,
            cancel: L13Copy.notNow,
            destructive: true,
            onConfirm: {
                session.orderID = ticket.orderID
                session.go("refund")
            }
        ))
    }
}

struct L13SheetRow: Identifiable {
    let id = UUID()
    let title: CheinCopy
    let subtitle: CheinCopy?
    let run: () -> Void
}

struct L13WalletPass: View {
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang
    private var ticket: L13Ticket { session.currentTicket }

    var body: some View {
        if let reason = session.codeBlockReason(for: session.ticketID) {
            L13StatusBlock(title: reason)
        } else {
            pass
        }
    }

    private var pass: some View {
        VStack(spacing: CheinSpace.side) {
            ZStack {
                passFace
                    .opacity(session.passCheckedIn ? 0 : 1)
                checkedFace
                    .opacity(session.passCheckedIn ? 1 : 0)
            }
            .animation(CheinMotion.pop, value: session.passCheckedIn)
            L13Text(copy: L13Copy.passNote, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            L13Pill(title: L13Copy.addWalletTitle.text(lang)) {
                session.toast(L13Copy.addedWallet, haptic: .success)
            }
        }
    }

    private var passFace: some View {
        Button {
            session.passCheckedIn.toggle()
            session.pulse(.rigid)
        } label: {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    L13Text(copy: L13Copy.passBrand, style: .subhead, weight: .bold)
                    Spacer()
                    L13Text(copy: L13Copy.passDate, style: .footnote, color: CheinColor.textSecondary)
                }
                L13Text(copy: ticket.title, style: .title2, weight: .bold)
                HStack {
                    passField(L13Copy.meet, L13Copy.meetTime)
                    passField(L13Copy.place, L13Copy.oldDock)
                    passField(L13Copy.ticketType, L13Copy.standardTicket)
                }
                L13QRCode(seed: "wallet-pass")
                    .frame(maxWidth: CheinSpace.rowHeight * 3)
                    .frame(maxWidth: .infinity)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L13PressButtonStyle())
        .accessibilityLabel(Text(ticket.title.text(lang)))
    }

    private var checkedFace: some View {
        Button {
            session.passCheckedIn.toggle()
            session.pulse(.rigid)
        } label: {
            VStack(spacing: CheinSpace.side) {
                Image(systemName: "checkmark")
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.success, in: Circle())
                L13Text(copy: L13Copy.checkedIn, style: .title2, weight: .bold)
                L13Text(copy: L13Copy.checkedDetail, style: .subhead, color: CheinColor.textSecondary)
                L13Text(copy: L13Copy.haveFun, style: .subhead, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 4)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L13PressButtonStyle())
    }

    private func passField(_ label: CheinCopy, _ value: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L13Text(copy: label, style: .caption, color: CheinColor.textTertiary)
            L13Text(copy: value, style: .subhead, weight: .semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Orders") {
    L13OrdersRoot(pageID: "order-list", state: "normal")
}

#Preview("Orders English") {
    L13OrdersRoot(pageID: "order-list", state: "normal")
        .environment(\.cheinLang, .en)
}

extension ToolbarContent {
    /// Bare chevron on plain backgrounds (owner rule); iOS 26 would add its own glass behind it.
    @ToolbarContentBuilder
    func l13OwnGlass() -> some ToolbarContent {
        if #available(iOS 26.0, *) {
            self.sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
    }
}

extension View {
    /// `nav.clear` pages: the picture runs to the top edge, so iOS 26's top scroll-edge blur must not band it.
    @ViewBuilder
    func l13ClearTopEdge(_ clear: Bool) -> some View {
        if #available(iOS 26.0, *) {
            self.scrollEdgeEffectHidden(clear, for: .top)
        } else {
            self
        }
    }
}
