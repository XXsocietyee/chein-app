import CheinRoute
import CheinDesign
import SwiftUI

struct L14SheetRouter: View {
    let sheet: L14Sheet
    @ObservedObject var session: L14Session
    var drag: Binding<CGFloat> = .constant(0)
    var panelHeight: CGFloat = 1
    var tracksDrag = false
    var onDragChange: (CGFloat) -> Void = { _ in }
    var onDragEnd: (CGFloat, CGFloat) -> Void = { _, _ in }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinHit.minimum, height: CheinRadius.xs)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
                .gesture(headerDrag)
            Group {
                if plainHead {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .gesture(headerDrag)
                } else {
                    HStack(alignment: .center, spacing: CheinRadius.s) {
                        Text(title)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                            .gesture(headerDrag)
                        CheinGlassClose { session.closeSheet() }
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content
                }
                .padding(CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
    }

    private var headerDrag: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard tracksDrag else { return }
                let raw = value.translation.height
                let next: CGFloat = raw < 0 ? -CGFloat(pow(Double(-raw), 0.7)) : raw
                drag.wrappedValue = next
                onDragChange(max(0, next))
            }
            .onEnded { value in
                guard tracksDrag else { return }
                onDragEnd(value.predictedEndTranslation.height, panelHeight)
            }
    }

    /// Sheets that open with an h4 draw a centred title and no close button.
    private var plainHead: Bool {
        switch sheet {
        case .pickTitle, .send: return true
        case .support: return invoicePage
        default: return false
        }
    }

    private var invoicePage: Bool {
        switch session.route.pageID {
        case "invoice-list", "invoice-apply", "invoice-detail", "invoice-titles", "invoice-title-edit": true
        default: false
        }
    }

    private var title: String {
        switch sheet {
        case .more: session.t(L14Copy.more)
        case .support: session.t(L14Copy.contactSupport)
        case .pickTitle: session.t(L14Copy.chooseTitle)
        case .send: session.t(L14Copy.sendSheet)
        case .rules: session.t(L14Copy.rules)
        case .point: session.t(L14Copy.pointDetail)
        case .withdrawal: session.t(L14Copy.withdrawDetail)
        case .stages: session.t(L14Copy.stageGuide)
        case .withdrawCS: session.t(L14Copy.contactPlatform)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .more:
            CheinButton(session.t(L14Copy.manageTitles), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
            CheinButton(session.t(L14Copy.contactInvoiceSupport), kind: .secondary) { session.present(.support) }
            CheinButton(session.t(L14Copy.cancel), kind: .secondary) { session.closeSheet() }
        case .support:
            supportRow(system: "bubble.left", title: session.t(L14Copy.liveSupport), detail: session.t(L14Copy.liveSupportDetail), chevron: !invoicePage) { session.go(CheinLink.to("channel-chat")) }
            supportRow(system: "phone", title: session.t(L14Copy.phoneSupport), detail: session.t(L14Copy.phoneNumber), chevron: !invoicePage) {
                session.dismissSheets()
                session.ask(.callSupport)
            }
            supportRow(system: "pencil", title: session.t(L14Copy.feedback), detail: session.t(L14Copy.feedbackDetail), chevron: !invoicePage) { session.go(CheinLink.to("complaint")) }
        case .pickTitle:
            if session.titles.isEmpty {
                L14StateBox(system: "doc.text", title: session.t(L14Copy.noTitles), detail: nil, framed: true)
            } else {
                L14Group(inset: false) {
                    ForEach(session.titles) { title in
                        Button { session.chooseTitle(title.id) } label: {
                            HStack(alignment: .center, spacing: CheinRadius.s) {
                                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                    Text(title.name(session.lang))
                                        .font(.chein(.body, weight: .medium))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    Text(session.titleLine(title))
                                        .font(.chein(.caption))
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Spacer(minLength: CheinRadius.xs)
                                if session.selectedTitleID == title.id {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.body, weight: .bold))
                                        .symbolRenderingMode(.monochrome)
                                        .foregroundStyle(CheinColor.success)
                                }
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L14Press())
                        .accessibilityAddTraits(session.selectedTitleID == title.id ? .isSelected : [])
                    }
                }
            }
            CheinButton(session.t(L14Copy.manageTitles), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
        case .send:
            L14FieldBlock(
                title: session.t(L14Copy.mailbox),
                required: false,
                text: $session.email,
                placeholder: session.t(L14Copy.mailbox),
                hint: "",
                counter: "",
                inset: false
            )
            L14MarkButton(title: session.t(L14Copy.send), busy: session.busyKey == "send") { session.sendEmail() }
        case .rules:
            rule(session.t(L14Copy.ruleEarn))
            rule(session.t(L14Copy.rulePay))
            rule(session.t(L14Copy.ruleRefund))
            CheinButton(session.t(L14Copy.earnInGrowth)) { session.go("growth") }
        case .point:
            if let point = session.pickedPoint() {
                L14Group {
                    L14KV(key: session.t(L14Copy.reason), value: session.t(point.reason))
                    L14KV(key: session.t(L14Copy.time), value: session.t(point.time))
                    L14KV(key: session.t(L14Copy.change), value: session.deltaText(point.delta), valueColor: point.delta > 0 ? CheinColor.success : CheinColor.textPrimary)
                    L14KV(key: session.t(L14Copy.balanceAfter), value: "\(point.after)")
                }
                switch point.link {
                case .order:
                    CheinButton(session.t(L14Copy.viewOrder), kind: .secondary) { session.go("order-detail") }
                case .coupon:
                    CheinButton(session.t(L14Copy.viewRedeem), kind: .secondary) { session.go("coupon-wallet") }
                case .dismiss:
                    CheinButton(session.t(L14Copy.ok), kind: .secondary) { session.closeSheet() }
                }
            }
        case .withdrawal:
            withdrawal
        case .stages:
            stageLine(session.t(L14Copy.pendingSettlement), session.t(L14Copy.stagePendingBody))
            stageLine(session.t(L14Copy.ready), session.t(L14Copy.stageReadyBody))
            stageLine(session.t(L14Copy.withdrawing), session.t(L14Copy.stageMovingBody))
            stageLine(session.t(L14Copy.received), session.t(L14Copy.stageDoneBody))
            CheinButton(session.t(L14Copy.gotIt)) { session.closeSheet() }
        case .withdrawCS:
            (Text(session.t(L14Copy.confirmInChat) + " ")
                + Text(session.t(L14Copy.noDirectPay)).bold()
                + Text(" " + session.t(L14Copy.supportOffline)))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(session.t(L14Copy.openChat)) { session.go(CheinLink.to("channel-chat")) }
            CheinButton(session.t(L14Copy.gotIt), kind: .secondary) { session.closeSheet() }
        }
    }

    private var withdrawal: some View {
        let item = session.pickedWithdrawal()
        let status = session.withdrawStatus(item.status)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.xs) {
                Text(L14Money.full(item.amount))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(session.t(status.0))
                    .font(.chein(.subhead))
                    .foregroundStyle(color(status.1))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            HStack(alignment: .top, spacing: CheinRadius.xs) {
                ForEach(Array(session.withdrawStages(item.status).enumerated()), id: \.offset) { _, stage in
                    Text(session.t(stage.0))
                        .font(.chein(.caption, weight: stage.1 ? .semibold : .regular))
                        .foregroundStyle(stage.1 ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
            }
            L14Group {
                L14KV(key: session.t(L14Copy.bankCard), value: session.t(L14Copy.bankValue))
                L14KV(key: session.t(L14Copy.fee), value: session.t(L14Copy.feeValue))
                L14KV(key: session.t(L14Copy.appliedAt), value: item.time)
                L14KV(key: session.t(L14Copy.serial), value: session.serial(for: item.id), showsCopy: true) {
                    session.copyText(session.serial(for: item.id), outcome: L14Copy.serialCopied)
                }
            }
            if item.status == 2 {
                L14FootNote(text: session.t(L14Copy.failReason))
            }
            if item.status == 2 {
                CheinButton(session.t(L14Copy.withdrawAgain)) { session.go("withdraw-apply") }
            }
            CheinButton(session.t(L14Copy.questionWithdraw), kind: .secondary) { session.present(.support) }
        }
    }

    private func supportRow(system: String, title: String, detail: String, chevron: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Image(systemName: system)
                    .font(.chein(.body))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background {
                        if chevron {
                            Circle().fill(CheinColor.secondaryFill)
                        } else {
                            CheinRadius.continuous(CheinRadius.s).fill(CheinColor.secondaryFill)
                        }
                    }
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: CheinRadius.xs)
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .frame(minHeight: chevron ? CheinSpace.rowHeight : CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }

    private func rule(_ text: String) -> some View {
        Text("· " + text)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stageLine(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(body)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func color(_ tone: L14Tone) -> Color {
        switch tone {
        case .ok: CheinColor.success
        case .warn: CheinColor.warning
        case .err: CheinColor.destructive
        case .mute: CheinColor.textTertiary
        }
    }
}

struct L14MoreMenu: View {
    @ObservedObject var session: L14Session

    var body: some View {
        ZStack(alignment: .topTrailing) {
            CheinColor.ground.opacity(0.08)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { session.closeSheet() }
            VStack(spacing: 0) {
                menuRow(session.t(L14Copy.manageTitles), tone: CheinColor.textPrimary) { session.go(CheinLink.to("invoice-titles")) }
                menuRow(session.t(L14Copy.contactInvoiceSupport), tone: CheinColor.textPrimary) { session.present(.support) }
                menuRow(session.t(L14Copy.cancel), tone: CheinColor.textSecondary) { session.closeSheet() }
            }
            .frame(width: CheinSpace.sectionTop * 8)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.top, CheinSpace.rowHeight + CheinRadius.xs)
            .padding(.trailing, CheinRadius.xs)
        }
        .transition(.scale(scale: 0.3, anchor: .topTrailing).combined(with: .opacity))
    }

    private func menuRow(_ title: String, tone: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(tone)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .padding(.horizontal, CheinSpace.side)
                .contentShape(Rectangle())
        }
        .buttonStyle(L14Press())
    }
}

/// Shared drag distance so the scrim can fade while a sheet follows the finger.
final class L14Lift: ObservableObject {
    @Published var offset: CGFloat = 0
    @Published var span: CGFloat = 1
}

struct L14SheetStack: View {
    @ObservedObject var session: L14Session
    @StateObject private var lift = L14Lift()

    private var layers: [L14Sheet] {
        var items = session.sheetBehind
        if let sheet = session.sheet, sheet != .more {
            items.append(sheet)
        }
        return items
    }

    var body: some View {
        GeometryReader { geo in
            let fade = max(0, 1 - max(0, lift.offset) / max(lift.span, 1))
            ZStack(alignment: .bottom) {
                if !layers.isEmpty {
                    CheinColor.ground.opacity(0.5 * fade)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { dismissFromScrim(in: geo.size.height) }
                        .transition(.opacity)
                        .zIndex(0)
                }
                ForEach(layers) { sheet in
                    L14SheetFace(sheet: sheet, front: sheet == session.sheet, session: session, lift: lift, screenHeight: geo.size.height)
                        .zIndex(sheet == session.sheet ? 2 : 1)
                }
            }
        }
        .allowsHitTesting(!layers.isEmpty)
        .onChange(of: session.sheet?.id) { _, new in
            guard new != nil else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { lift.offset = 0 }
        }
    }

    private func dismissFromScrim(in screenHeight: CGFloat) {
        session.chime(.light)
        let span = session.sheet == .send ? screenHeight - CheinSpace.rowHeight : screenHeight * 0.62
        withAnimation(CheinMotion.sheet) {
            if session.sheetBehind.isEmpty { lift.offset = span }
            session.closeSheet(animated: false)
        }
    }
}

struct L14SheetFace: View {
    let sheet: L14Sheet
    let front: Bool
    @ObservedObject var session: L14Session
    /// Written while the finger moves. The stack observes this; the face does not, so the drag stays live.
    var lift: L14Lift
    let screenHeight: CGFloat
    @State private var drag: CGFloat = 0

    private var full: Bool { sheet == .send }

    private var height: CGFloat {
        full ? screenHeight - CheinSpace.rowHeight : screenHeight * 0.62
    }

    var body: some View {
        L14SheetRouter(
            sheet: sheet,
            session: session,
            drag: $drag,
            panelHeight: height,
            tracksDrag: front,
            onDragChange: { offset in
                guard front else { return }
                lift.offset = offset
                lift.span = height
            },
            onDragEnd: { projected, span in
                guard front else { return }
                if projected > span * 0.5 {
                    session.chime(.light)
                    withAnimation(CheinMotion.sheet) {
                        drag = span
                        if session.sheetBehind.isEmpty { lift.offset = span }
                        session.closeSheet(animated: false)
                    }
                } else {
                    withAnimation(CheinMotion.sheet) {
                        drag = 0
                        lift.offset = 0
                    }
                }
            }
        )
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(CheinRadius.continuous(CheinRadius.sheet))
        .padding(.horizontal, full ? 0 : CheinRadius.xs)
        .padding(.bottom, full ? 0 : CheinRadius.xs)
        .offset(y: front ? drag : CheinRadius.xs)
        .scaleEffect(front ? 1 : 0.92, anchor: .bottom)
        .allowsHitTesting(front)
        .transition(.move(edge: .bottom))
        .onChange(of: front) { _, isFront in
            guard isFront else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { drag = 0 }
        }
    }
}

struct L14Host: View {
    @ObservedObject var session: L14Session
    @State private var collapsed = false
    @State private var backDrag: CGFloat = 0
    @State private var screenWidth: CGFloat = 1

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            screen
            L14SheetStack(session: session)
            if session.sheet == .more {
                L14MoreMenu(session: session)
            }
            L14DialogLayer(session: session)
            if let toast = session.toastText {
                VStack {
                    Text(toast)
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.s)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.rowHeight)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .coordinateSpace(name: "l14")
        .onPreferenceChange(L14TitleYKey.self) { y in
            let next = y < CheinSpace.hit && y != 0
            if next != collapsed { collapsed = next }
        }
        .task(id: session.toastID) {
            let token = session.toastID
            guard session.toastText != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if session.toastID == token { session.toastText = nil }
        }
        .cheinHaptic(.success, trigger: session.successTick)
        .cheinHaptic(.warning, trigger: session.warningTick)
        .cheinHaptic(.error, trigger: session.errorTick)
        .cheinHaptic(.selection, trigger: session.selectionTick)
        .cheinHaptic(.light, trigger: session.lightTick)
        .animation(CheinMotion.pop, value: session.toastID)
    }

    private var screen: some View {
        VStack(spacing: 0) {
            nav
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .id(session.route.token)
        .transition(.asymmetric(
            insertion: .move(edge: session.pushing ? .trailing : .leading),
            removal: .move(edge: session.pushing ? .leading : .trailing)
        ))
        .offset(x: backDrag)
        .animation(CheinMotion.push, value: session.route.token)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { screenWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, width in screenWidth = width }
            }
        }
        .simultaneousGesture(edgeSwipe)
    }

    private var edgeSwipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard canSwipe, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard dx > abs(dy), dx > 0 else { return }
                backDrag = dx
            }
            .onEnded { value in
                guard canSwipe, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else {
                    if backDrag != 0 {
                        withAnimation(CheinMotion.swipeBackCancel) { backDrag = 0 }
                    }
                    return
                }
                let projected = value.predictedEndTranslation.width
                if projected > screenWidth * 0.5 {
                    session.chime(.light)
                    withAnimation(CheinMotion.swipeBackFinish) {
                        backDrag = screenWidth
                    } completion: {
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            session.back(animation: nil)
                            backDrag = 0
                        }
                    }
                } else {
                    withAnimation(CheinMotion.swipeBackCancel) { backDrag = 0 }
                }
            }
    }

    private var canSwipe: Bool {
        session.routes.count > 1 && session.sheet == nil && session.dialog == nil && session.sheetBehind.isEmpty
    }

    private var pinsTitle: Bool { session.route.pageID == "invoice-apply" }

    private var nav: some View {
        ZStack {
            Text(session.largeTitle())
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.rowHeight)
                .opacity(collapsed || pinsTitle ? 1 : 0)
                .accessibilityHidden(!(collapsed || pinsTitle))
            HStack(spacing: 0) {
                CheinBackButton { session.back() }
                Spacer(minLength: 0)
                trailing
            }
        }
        .padding(.horizontal, CheinRadius.xs)
        .frame(minHeight: CheinSpace.rowHeight)
        .animation(CheinMotion.glass, value: collapsed)
    }

    @ViewBuilder
    private var trailing: some View {
        switch session.route.pageID {
        case "invoice-list":
            L14IconButton(system: "ellipsis", label: session.t(L14Copy.more)) { session.present(.more) }
        case "invoice-title-edit":
            if session.route.state == "edit" {
                L14IconButton(system: "trash", label: session.t(L14Copy.deleteTitle)) {
                    session.ask(.deleteTitle(session.route.titleID ?? "h1"))
                }
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        case "points-history":
            L14IconButton(system: "info.circle", label: session.t(L14Copy.rules)) { session.present(.rules) }
        case "withdraw-history":
            L14IconButton(system: "plus", label: session.t(L14Copy.startWithdraw)) { session.go("withdraw-apply") }
        case "withdraw-apply":
            L14TextNavButton(title: session.t(L14Copy.records)) { session.go("withdraw-history") }
        default:
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
    }

    @ViewBuilder
    private var page: some View {
        switch session.route.pageID {
        case "invoice-list":
            L14InvoiceList(session: session).id(session.route.token)
        case "invoice-apply":
            L14InvoiceApply(session: session).id(session.route.token)
        case "invoice-detail":
            L14InvoiceDetail(session: session).id(session.route.token)
        case "invoice-titles":
            L14InvoiceTitles(session: session).id(session.route.token)
        case "invoice-title-edit":
            L14InvoiceTitleEdit(session: session).id(session.route.token)
        case "points-history":
            L14PointsHistory(session: session).id(session.route.token)
        case "withdraw-history":
            L14WithdrawHistory(session: session).id(session.route.token)
        case "withdraw-apply":
            L14WithdrawApply(session: session).id(session.route.token)
        default:
            CheinRoutedPage(id: session.route.pageID, state: session.route.state).id(session.route.token)
        }
    }
}
