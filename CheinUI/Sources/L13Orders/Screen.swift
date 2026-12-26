import CheinRoute
import SwiftUI
import CheinDesign

public struct L13OrdersRoot: View {
    private let pageID: String
    private let state: String
    private let params: [String: String]
    @StateObject private var session: L13Session
    @Environment(\.cheinLocalBack) private var localBack
    @Environment(\.cheinLang) private var lang

    /// `params` are the prototype push params (`{ id }` for an order, ticket or coupon). DEBUG states `live`,
    /// `live-seat` and `live-seat-only`: the live page with scripted answers (`L13LiveSample`), opened in `normal` as
    /// Release opens it.
    public init(pageID: String, state: String = "normal", params: [String: String] = [:]) {
        self.pageID = pageID
        #if DEBUG
        if let variant = L13LiveSample.Variant(state: state) {
            self.state = "normal"
            self.params = L13LiveSample.params(for: pageID, params, variant: variant)
            _session = StateObject(wrappedValue: L13Session(data: L13LiveSample(variant: variant)))
            return
        }
        #endif
        self.state = state
        self.params = params
        _session = StateObject(wrappedValue: L13Session())
    }

    public var body: some View {
        CheinLaneStack(path: $session.path) {
            L13Page(id: pageID, state: state, params: params)
                .modifier(L13RootBack(page: pageID))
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
    let page: String
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLocalBack) private var localBack

    func body(content: Content) -> some View {
        content.onAppear {
            session.rootBack = localBack
            session.rootPage = page
        }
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
            L13TicketWalletView(state: state, focus: params["focusId"])
        case CheinLink.to("ticket-detail"):
            if state == "focus-missing" {
                L13TicketFocusMissing()
            } else if session.data != nil && session.liveTickets == nil {
                // Live deep link: read the wallet first, then show this ticket (or the focus-missing block).
                L13TicketDetailLoading()
            } else if let ref = ref ?? (session.data == nil ? session.tickets.first?.id : nil),
                      let ticket = session.tickets.first(where: { $0.id == ref }) {
                // Without a live provider (review host, previews) a bare link shows the first fixture ticket.
                if let reason = session.codeBlockReason(for: ref) {
                    if reason == L13Copy.focusMissing {
                        L13TicketFocusMissing()
                    } else {
                        L13TicketNoCode(reason: reason, ticketID: ref)
                    }
                } else {
                    L13TicketDetailView(state: state, ticket: ticket)
                }
            } else {
                L13TicketFocusMissing()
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

/// ticket-detail · focus-missing (ui-3, 12-24): the same words and block as ticket-wallet · focus-missing
/// (zzz-r2-1219f.js:355): 没找到这张票 · 回到参与记录再试一次 · 重试. Live, 重试 reads the wallet again.
struct L13TicketFocusMissing: View {
    @EnvironmentObject private var session: L13Session

    var body: some View {
        L13BusyStatus(title: L13Copy.walletTicketNotFound, detail: L13Copy.walletTicketNotFoundDetail, symbol: "ticket", actionTitle: L13StateCopy.tryAgain) {
            if session.data != nil {
                // The page above shows its loading block and reads the wallet again.
                session.liveTickets = nil
            } else {
                session.pulse(.selection)
            }
        }
        .modifier(L13Chrome(title: L13Copy.entryCode, inline: true))
    }
}

/// `ticket-detail` without a code to show: the ticket is not in the wallet, or it was refunded, cancelled or used.
/// The page keeps its bar and leads to the wallet, where the approved prototype sends this page.
struct L13TicketNoCode: View {
    let reason: CheinCopy
    let ticketID: String
    @EnvironmentObject private var session: L13Session

    var body: some View {
        L13StatusBlock(title: reason, detail: reason == L13Copy.focusMissing ? L13Copy.focusMissingDetail : nil,
                       actionTitle: L13Copy.goTickets) {
            session.goTickets(focus: ticketID)
        }
        .modifier(L13Chrome(title: L13Copy.entryCode, inline: true))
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
    /// `large: false` pages (入场码): the title sits inline in the bar.
    var inline = false
    @EnvironmentObject private var session: L13Session
    @Environment(\.cheinLang) private var lang

    func body(content: Content) -> some View {
        content
            // Prototype pushed pages: large title under the back chevron, gliding to 17 pt on scroll.
            .navigationTitle(showsHeading ? title.text(lang) : "")
            .navigationBarTitleDisplayMode(showsHeading && !inline ? .large : .inline)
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
                        .cheinMenuSource()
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
                CheinAlertHost(
                    dialog.title.text(lang),
                    message: dialog.message.text(lang),
                    actions: [
                        CheinPopupAction(dialog.confirm.text(lang), role: dialog.destructive ? .destructive : .standard, action: session.confirmDialog)
                    ],
                    cancel: dialog.cancel.text(lang),
                    onClose: {
                        session.dialog = nil
                        session.pulse(.selection)
                    }
                )
                .id(dialog.title.zh)
            }
            if let hold = session.holdMenu {
                CheinActionsHost(
                    nil,
                    actions: hold.map { item in
                        CheinPopupAction(item.title.text(lang)) {
                            session.closeHold()
                            item.run()
                        }
                    },
                    cancel: L13Copy.cancel.text(lang),
                    onClose: session.closeHold
                )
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

/// `session.sheetStack` as native presentations, each from inside the one below. Menus are action sheets.
struct L13SheetStack: View {
    var depth = 0
    @EnvironmentObject private var session: L13Session

    var body: some View {
        let stack = session.sheetStack
        if depth < stack.count {
            let layer = stack[depth]
            Group {
                if layer.kind.isMenu {
                    L13SheetHost(kind: layer.kind)
                } else {
                    CheinSheetHost(kind: .medium, onClose: { close(from: layer.id) }) {
                        L13SheetCard(layer: layer)
                            .overlay { L13SheetStack(depth: depth + 1) }
                            .environmentObject(session)
                    }
                }
            }
            .id(layer.id)
        }
    }

    private func close(from id: UUID) {
        guard let index = session.sheetStack.firstIndex(where: { $0.id == id }) else { return }
        session.sheetStack.removeSubrange(index...)
    }
}

struct L13SheetCard: View {
    let layer: L13Presented
    @EnvironmentObject private var session: L13Session

    var body: some View {
        // UI-STANDARD §4.2: a system bar with Close in `.cancellationAction` (leading), the title inline.
        CheinNavigationRoot {
            L13SheetHost(kind: layer.kind)
                .navigationTitle(L13SheetTitle.copy(for: layer.kind, session: session).text(session.lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L13Copy.close.text(session.lang)) { session.sheet = nil }
                            .foregroundStyle(CheinColor.textPrimary)
                    }
                }
                .background(CheinColor.sheet)
        }
        // A system sheet is a new presentation: it owns its bar (CheinLaneStack rule QA-015).
        .cheinOwnsNavigation()
    }
}

struct L13SheetTitle: View {
    let kind: L13Sheet
    @EnvironmentObject private var session: L13Session

    var body: some View {
        L13Text(copy: title, style: .title3, weight: .bold)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }

    private var title: CheinCopy { Self.copy(for: kind, session: session) }

    static func copy(for kind: L13Sheet, session: L13Session) -> CheinCopy {
        switch kind {
        case .customerService: L13Copy.contact
        case .map: session.mapAddress ?? L13Copy.meeting
        case .share: L13Copy.share
        case .refundRules: L13Copy.refundRules
        case .team: L13Copy.teamSize
        case .seats: session.order().map { L13Copy.seatTitle($0.qty) } ?? L13Copy.seats
        case .stamp: L13Copy.stamps
        case .couponRules: L13Copy.couponHelp
        case .couponInfo: session.currentCoupon?.name ?? L13Copy.coupons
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
        if kind.isMenu {
            CheinActionsHost(
                kind == .map ? session.text(session.mapAddress ?? L13Copy.meeting) : nil,
                actions: menuRows.map { item in CheinPopupAction(item.title.text(lang), action: item.run) },
                cancel: L13Copy.cancel.text(lang),
                onClose: { session.sheet = nil }
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    content
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private var menuRows: [L13SheetRow] {
        switch kind {
        case .orderListMenu:
            (session.invoicesOpen ? [row(L13Copy.invoices) { session.go("invoice-list") }] : []) + [
                row(L13Copy.coupons) { session.go("coupon-wallet") },
                row(L13Copy.tickets) { session.go("ticket-wallet") },
                row(L13Copy.contact) { session.sheet = .customerService }
            ]
        case .orderDetailMenu:
            [
                row(L13Copy.copyOrder) {
                    // QA-384: only the order the page shows; nothing when it is not in the session.
                    guard let order = session.order() else { return }
                    session.copyOutcome(order.number, L13Copy.orderCopied)
                },
                row(L13Copy.viewTickets) { session.go("ticket-wallet") },
                row(L13Copy.contact) { session.sheet = .customerService }
            ]
        case .ticketWalletMenu:
            [
                row(L13Copy.orders) { session.go("order-list") },
                row(L13Copy.coupons) { session.go("coupon-wallet") }
            ] + (session.invoicesOpen ? [row(L13Copy.invoices) { session.go("invoice-list") }] : []) + [
                row(L13Copy.refreshWallet) { session.refreshWalletFromMenu() }
            ]
        case .ticketDetailMenu:
            [
                row(L13Copy.viewOrder) {
                    guard let ticket = session.currentTicket, !ticket.seat else { return }
                    session.orderID = ticket.orderID
                    session.go("order-detail")
                },
                // O8: read-only ticket wallet (L13ReadOnlyRules.ticketMenu); refunds start from the order.
                row(L13Copy.contact) { session.sheet = .customerService }
            ]
        case .couponWalletMenu:
            [
                row(L13Copy.couponPrefs) { session.go("settings") },
                row(L13Copy.couponHelp) { session.sheet = .couponRules }
            ]
        case .map:
            [
                row(L13Copy.appleMaps) { session.openInMaps(session.text(session.mapAddress ?? L13Copy.meeting), amap: false) },
                row(L13Copy.amap) { session.openInMaps(session.text(session.mapAddress ?? L13Copy.meeting), amap: true) }
            ] + copyAddressRows(session.mapAddress.map { session.text($0) })
        default:
            []
        }
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .customerService:
            serviceRows
        case .share:
            if !CheinData.samplesAllowed {
                // Release and live sessions: the system share sheet and a real copy of a real link; the toast-only
                // rows (and the page id they copied as a link) stay in previews.
                let name = CheinCopy(zh: "城瘾", en: "Chein").text(lang)
                CheinShareTargets(title: name, text: name, link: CheinShareLink.link()) {
                    if session.sheet == .share { session.sheet = nil }
                    session.toast(CheinShareTargets.copied, haptic: .light)
                }
                .padding(.horizontal, CheinSpace.side)
            } else {
                menu([
                    row(L13Copy.wechatFriend) { session.toast(L13Copy.sentWechat, haptic: .success) },
                    row(L13Copy.moments) { session.toast(L13Copy.sharedMoments, haptic: .success) },
                    row(L13Copy.copyLink) { session.copyOutcome(CheinLink.to("share"), L13Copy.linkCopied) },
                    row(L13Copy.poster) { session.toast(L13Copy.posterReady, haptic: .success) },
                    row(L13Copy.saveImage) { session.toast(L13Copy.savedPhotos, haptic: .success) }
                ])
            }
        case .refundRules:
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                // Owner decision #40: the three refund tiers, as the server's refundInfo states them.
                VStack(spacing: 0) {
                    ForEach(Array(L13RefundTier.allCases.enumerated()), id: \.element) { index, tier in
                        HStack(alignment: .firstTextBaseline, spacing: CheinSpace.side) {
                            Text(tier.when.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CheinSpace.side)
                            // 不退 is a rule, not an error: the same ink as the other tiers (red is for errors only).
                            Text(tier.outcome.text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .overlay(alignment: .top) {
                            if index > 0 {
                                Rectangle()
                                    .fill(CheinColor.separator)
                                    .frame(height: 0.5)
                                    .padding(.leading, CheinSpace.side)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                ruleLine(L13Copy.ruleEarly)
                ruleLine(L13Copy.ruleLate)
                ruleLine(L13Copy.ruleAfter)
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
        default:
            EmptyView()
        }
    }

    /// 复制地址 only with a real address (none for no address or "—"), copied before 地址已复制 says so.
    private func copyAddressRows(_ address: String?) -> [L13SheetRow] {
        guard let address = address.flatMap(CheinMapApp.usable) else { return [] }
        return [row(L13Copy.copyAddress) {
            CheinShareTargets.copy(address)
            session.toast(L13Copy.addressCopied, haptic: .light)
        }]
    }

    private func row(_ title: CheinCopy, _ run: @escaping () -> Void) -> L13SheetRow {
        L13SheetRow(title: title, subtitle: nil, run: {
            let fromMenu: Bool = session.sheet?.isMenu == true
            if let current = session.sheet, current.isMenu || current == .share {
                session.sheet = nil
            }
            guard fromMenu else { return run() }
            // QA-575: the action sheet is still closing; a sheet a row opens now (联系客服, 使用说明) is dropped.
            Task { @MainActor in
                await CheinSystemPopupGate.closed()
                run()
            }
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
            ForEach(L13Support.rows) { item in
                switch item {
                case .chat:
                    service(L13Copy.liveSupport, L13Copy.liveSupportHours, "bubble.left") {
                        // Close the sheet first, so the pushed page is not left under it.
                        session.sheet = nil
                        session.go("channel-chat", params: ["name": L13Copy.cheinSupport.zh])
                    }
                case .phone:
                    service(L13Copy.phoneSupport, L13Copy.phoneNumber, "phone") {
                        session.sheet = nil
                        CheinSupportLine.call { session.copyOutcome(CheinSupportLine.digits, L13Copy.callUnavailable) }
                    }
                case .email(let address):
                    service(L13Copy.emailSupport, CheinCopy(zh: address, en: address), "envelope") {
                        session.sheet = nil
                        CheinSupportMail.open(address)
                    }
                case .complaint:
                    service(L13Copy.complaint, L13Copy.complaintDetail, "square.and.pencil") {
                        session.sheet = nil
                        session.go("complaint")
                    }
                }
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
                    // 仅邀请可加入 goes along (`inviteOnly`, the key team-create reads); the live page forces it for
                    // a session that has started, as MP `createActivityTeam` sends joinMode 1 then.
                    session.go("team-create", params: ["size": String(count), "inviteOnly": session.inviteOnly ? "1" : "0",
                                                       "order": session.orderID])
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
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            // QA-384: only the coupon the page shows; live without it the facts are left out.
            if let coupon = session.currentCoupon {
                L13Group {
                    L13KVRow(label: L13Copy.stores.text(lang), value: coupon.merchant.text(lang))
                    L13KVRow(label: L13Copy.terms.text(lang), value: coupon.detail.text(lang))
                    L13KVRow(label: L13Copy.validUntil.text(lang), value: L13ReadOnlyRules.validityValue(coupon.date).text(lang))
                }
                L13Pill(title: L13Copy.navigateStore.text(lang), role: .secondary) {
                    session.openMap(coupon.shop ?? coupon.merchant)
                }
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
            // The sample friends receive nothing, so the list (and its 已发送给) stays in previews only.
            if CheinData.samplesAllowed {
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
            }
            // The copied value is a page id, not an invite link, so the row stays in previews only.
            if CheinData.samplesAllowed {
                L13Pill(title: L13Copy.copyInvite.text(lang)) {
                    session.copyOutcome(CheinLink.to("ticket-wallet"), L13Copy.inviteCopied)
                }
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

    var body: some View {
        if let reason = session.codeBlockReason(for: session.ticketID) {
            L13StatusBlock(title: reason)
        } else if let ticket = session.currentTicket {
            pass(ticket)
        } else {
            L13StatusBlock(title: L13Copy.focusMissing)
        }
    }

    private func pass(_ ticket: L13Ticket) -> some View {
        VStack(spacing: CheinSpace.side) {
            ZStack {
                passFace(ticket)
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

    private func passFace(_ ticket: L13Ticket) -> some View {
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
        if #available(iOS 26.0, macOS 26.0, *) {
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
        if #available(iOS 26.0, macOS 26.0, *) {
            self.scrollEdgeEffectHidden(clear, for: .top)
        } else {
            self
        }
    }
}

/// 联系客服 on the order and the ticket: only the ways the player can use now (`CheinSupportLine.contact`).
enum L13Support {
    @MainActor static var rows: [CheinSupportContact.Row] { CheinSupportLine.contact.rows }
}
