import CheinRoute
import CheinDesign
import SwiftUI

struct L14SheetRouter: View {
    let sheet: L14Sheet
    @ObservedObject var session: L14Session

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: CheinRadius.xs) {
                // UI standard §4.2: Close sits leading; the confirm (when the sheet has one) trails.
                CheinRoundButton(systemName: "xmark", label: session.t(CheinCopy(zh: "关闭", en: "Close"))) {
                    guard session.sheet == sheet else { return }
                    session.closeSheet()
                }
                Text(title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if let primary {
                    L14IconButton(system: "checkmark", label: session.t(primary.label), tint: CheinColor.primaryText) {
                        guard session.sheet == sheet else { return }
                        primary.run()
                    }
                    .background(CheinColor.accent, in: Circle())
                    .disabled(sheet == .send && session.busyKey == "send")
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    content
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var title: String {
        switch sheet {
        case .more: session.t(L14Copy.more)
        case .support: session.t(L14Copy.contactSupport)
        case .pickTitle: session.t(L14Copy.chooseTitle)
        case .send: session.t(L14Copy.sendSheet)
        case .point: session.t(L14Copy.pointDetail)
        case .withdrawal: session.t(L14Copy.withdrawDetail)
        case .stages: session.t(L14Copy.stageGuide)
        }
    }

    // v36 mirrors the sheet's primary button in its header. Secondary actions stay in the body.
    private var primary: (label: CheinCopy, run: () -> Void)? {
        switch sheet {
        case .send: (L14Copy.send, { session.sendEmail() })
        case .stages: (L14Copy.gotIt, { session.closeSheet() })
        case .withdrawal where session.pickedWithdrawal()?.status == 2:
            (L14Copy.withdrawAgain, { session.showContact = true })
        case .more, .support, .pickTitle, .point, .withdrawal: nil
        }
    }

    @ViewBuilder
    private var primaryButton: some View {
        if let primary {
            if sheet == .send {
                L14MarkButton(title: session.t(primary.label), busy: session.busyKey == "send", action: primary.run)
            } else {
                CheinButton(session.t(primary.label), action: primary.run)
            }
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
            ForEach(L14Support.rows) { item in
                switch item {
                case .chat:
                    supportRow(system: "bubble.left", title: session.t(L14Copy.liveSupport), detail: session.t(L14Copy.liveSupportDetail), chevron: false) { session.go(CheinLink.to("channel-chat"), params: ["name": L14Fixture.supportName]) }
                case .phone:
                    supportRow(system: "phone", title: session.t(L14Copy.phoneSupport), detail: session.t(L14Copy.phoneNumber), chevron: false) { session.callSupport() }
                case .email(let address):
                    supportRow(system: "envelope", title: session.t(L14Copy.emailSupport), detail: address, chevron: false) { session.mailSupport(address) }
                case .complaint:
                    supportRow(system: "pencil", title: session.t(L14Copy.feedback), detail: session.t(L14Copy.feedbackDetail), chevron: false) { session.go(CheinLink.to("complaint")) }
                }
            }
        case .pickTitle:
            if session.titles.isEmpty {
                L14StateBox(system: "doc.text.fill", title: session.t(L14Copy.noTitles))
            } else {
                L14Group(inset: false) {
                    ForEach(Array(session.titles.enumerated()), id: \.element.id) { index, title in
                        if index > 0 { L14Rule() }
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
            primaryButton
        case .point:
            if let point = session.pickedPoint() {
                L14Group(inset: false) {
                    L14KV(key: session.t(L14Copy.reason), value: session.t(point.reason))
                    L14KV(key: session.t(L14Copy.time), value: session.t(point.time), rule: true)
                    L14KV(key: session.t(L14Copy.change), value: session.pointDeltaText(point), valueColor: point.delta > 0 ? CheinColor.success : CheinColor.textPrimary, rule: true)
                    L14KV(key: session.t(L14Copy.balanceAfter), value: session.pointAfterText(point), rule: true)
                }
                switch point.link {
                case .order(let orderID):
                    CheinButton(session.t(L14Copy.viewOrder), kind: .secondary) { session.go("order-detail", params: ["id": orderID]) }
                case .coupon:
                    CheinButton(session.t(L14Copy.viewRedeem), kind: .secondary) { session.go("coupon-wallet") }
                case .dismiss:
                    CheinButton(session.t(L14Copy.ok), kind: .secondary) { session.closeSheet() }
                }
            }
        case .withdrawal:
            // Live, only the tapped row: a row the last read no longer has shows nothing (the sheet closes).
            if let item = session.pickedWithdrawal() {
                withdrawal(item)
            }
        case .stages:
            stageLine(session.t(L14Copy.pendingSettlement), session.t(L14Copy.stagePendingBody))
            stageLine(session.t(L14Copy.ready), session.t(L14Copy.stageReadyBody))
            stageLine(session.t(L14Copy.withdrawing), session.t(L14Copy.stageMovingBody))
            stageLine(session.t(L14Copy.received), session.t(L14Copy.stageDoneBody))
            primaryButton
        }
    }

    private func withdrawal(_ item: L14Withdrawal) -> some View {
        let status = session.withdrawStatus(item.status)
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(spacing: CheinRadius.xs) {
                Text(session.withdrawAmountText(item))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(session.t(status.0))
                    .font(.chein(.subhead))
                    .foregroundStyle(color(status.1))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            L14StageTrack(stages: session.withdrawStages(item.status).map { (session.t($0.0), $0.1) })
            L14Group(inset: false) {
                // Live rows carry no fee, so the sample ¥0.00 row is prototype-only.
                if !session.isLive {
                    L14KV(key: session.t(L14Copy.fee), value: session.t(L14Copy.feeValue))
                }
                // The row's own form (`12月8日 14:22` / `Dec 8 14:22`), never the server's raw `createTime`.
                L14KV(key: session.t(L14Copy.appliedAt), value: L14FundsMoney.day(item.time, lang: session.lang), rule: !session.isLive)
                // Live rows carry only the record's own number, never a 流水号 (the server's `payoutReference` is not
                // read), so the sample serial row is prototype-only.
                if !session.isLive {
                    L14KV(key: session.t(L14Copy.serial), value: session.serial(for: item.id), showsCopy: true, rule: true) {
                        session.copyText(session.serial(for: item.id), outcome: L14Copy.serialCopied)
                    }
                }
            }
            // The sample reason is prototype copy; live rows carry no failure reason.
            if item.status == 2, !session.isLive {
                L14FootNote(text: session.t(L14Copy.failReason))
            }
            primaryButton
            CheinButton(session.t(L14Copy.questionWithdraw), kind: .secondary) { session.replaceSheets(with: .support) }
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

/// `P.openActionSheet` from a nav button (zz-ix.js §6): the menu grows out of the ellipsis (popIn: from 0.3 scale
/// and 10pt blur), rows fade down in one after another (140ms + 28ms each), the button itself fades while the
/// menu is open, and the near-clear scrim closes it.
struct L14MoreMenu: View {
    @ObservedObject var session: L14Session

    var body: some View {
        CheinActionsHost(
            nil,
            actions: [
                CheinPopupAction(session.t(L14Copy.manageTitles)) { session.go(CheinLink.to("invoice-titles")) },
                CheinPopupAction(session.t(L14Copy.contactInvoiceSupport)) { session.present(.support) }
            ],
            cancel: session.t(L14Copy.cancel),
            onClose: { session.closeSheet(animated: false) }
        )
    }
}

/// `.ticketing-b-stage`: dots joined by a grey line; only reached dots turn green (the line never lights).
struct L14StageTrack: View {
    let stages: [(String, Bool)]
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            stacked
        } else {
            track
        }
    }

    /// AX sizes: four caption columns break their words mid-letter, so each stage is its own row (dot, then label).
    private var stacked: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            ForEach(stages.indices, id: \.self) { index in
                let on: Bool = stages[index].1
                HStack(alignment: .firstTextBaseline, spacing: CheinRadius.xs) {
                    Circle()
                        .fill(on ? CheinColor.success : CheinColor.secondaryFill)
                        .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                        .accessibilityHidden(true)
                    Text(stages[index].0)
                        .font(.chein(.caption, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, CheinRadius.xs)
    }

    private var track: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(stages.indices, id: \.self) { index in
                let on = stages[index].1
                VStack(spacing: CheinRadius.xs) {
                    ZStack {
                        HStack(spacing: 0) {
                            segment(visible: index > 0)
                            segment(visible: index + 1 < stages.count)
                        }
                        Circle()
                            .fill(on ? CheinColor.success : CheinColor.secondaryFill)
                            .frame(width: CheinRadius.s - 2, height: CheinRadius.s - 2)
                    }
                    .frame(height: CheinRadius.s)
                    Text(stages[index].0)
                        .font(.chein(.caption, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinRadius.xs / 4)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.vertical, CheinRadius.xs)
    }

    private func segment(visible: Bool) -> some View {
        Rectangle()
            .fill(CheinColor.secondaryFill)
            .frame(maxWidth: .infinity)
            .frame(height: 2)
            .opacity(visible ? 1 : 0)
    }
}

/// `sheetBehind` + `sheet` as native sheets, each presented from inside the one below.
struct L14SheetStack: View {
    @ObservedObject var session: L14Session
    var depth = 0

    private var layers: [L14Sheet] {
        var items = session.sheetBehind
        if let sheet = session.sheet, sheet != .more {
            items.append(sheet)
        }
        return items
    }

    var body: some View {
        let layers = layers
        if depth < layers.count {
            let sheet = layers[depth]
            let top = depth == layers.count - 1
            CheinSheetHost(kind: sheet == .send ? .tall : .medium, onClose: {
                if top { session.closeSheet(animated: false) }
            }) {
                L14SheetRouter(sheet: sheet, session: session)
                    .overlay { L14SheetStack(session: session, depth: depth + 1) }
                    .l14CounterpartContact(session: session, isPresented: top ? $session.showContact : .constant(false))
            }
            .id(sheet)
        }
    }
}

struct L14Host: View {
    @ObservedObject var session: L14Session
    /// QA-111: the host stack's bar shows the system back for this page (`L14SystemStack`); no back or edge swipe here.
    var systemBack = false
    @State private var collapsed = false
    @State private var backDrag: CGFloat = 0
    @State private var screenWidth: CGFloat = 1
    @State private var peek: L14Session?
    @State private var innerNavigation = false
    @State private var titleHelp = false

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            if let peek, backDrag > 0 {
                let progress = min(1, backDrag / max(screenWidth, 1))
                L14PeekScreen(session: peek)
                    .offset(x: -screenWidth * 0.3 * (1 - progress))
                    .brightness(-0.2 * (1 - progress))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // Keep the route's transition z-index local so it never covers a sheet or alert.
            ZStack { screen }
                .onPreferenceChange(CheinInnerNavigation.self) { innerNavigation = $0 }
            L14SheetStack(session: session)
            if session.sheet == .more {
                L14MoreMenu(session: session)
            }
            L14DialogLayer(session: session)
            if let toast = session.toastText {
                VStack {
                    Text(toast)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side + 2)
                        .frame(minWidth: CheinSpace.rowHeight * 2, minHeight: CheinSpace.cta - CheinSpace.side)
                        .background(CheinColor.settingsGround, in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs)
                        .id(session.toastID)
                        .transition(.modifier(
                            active: L14ToastModifier(shown: false),
                            identity: L14ToastModifier(shown: true)
                        ))
                    Spacer()
                }
                .allowsHitTesting(false)
                .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .l14CounterpartContact(session: session, isPresented: session.sheet == nil || session.sheet == .more ? $session.showContact : .constant(false))
        .background { Color.clear.preference(key: CheinInnerNavigation.self, value: session.routes.count > 1) }
        // Under `L14SystemStack` this host leaves whenever a page is pushed over it (the new-title draft must survive);
        // the session, and its draft, end with the wallet page there.
        .onDisappear { if !systemBack { session.newTitleDraft = nil } }
        // Live data: each time a page comes to the top (push, back, first show) it re-reads its data.
        .task(id: session.route.token) { await session.liveLoad() }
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
        .animation(CheinMotion.pop, value: session.toastText)
    }

    private var screen: some View {
        VStack(spacing: 0) {
            if !session.route.hasGrowthNavigation { nav }
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background { session.route.pageGround }
        .shadow(color: CheinColor.settingsGround.opacity(backDrag > 0 ? 0.5 : 0), radius: CheinSpace.titleToContent, x: -CheinRadius.s)
        .id(session.route.token)
        .zIndex(Double(session.routes.count))
        .transition(.asymmetric(
            insertion: session.pushing ? .move(edge: .trailing) : parallax,
            removal: session.pushing ? parallax : .move(edge: .trailing)
        ))
        .offset(x: backDrag)
        .animation(CheinMotion.push, value: session.route.token)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
        .simultaneousGesture(edgeSwipe)
    }

    /// The page under a push sits 30% to the left and a little darker (proto.js `.under`).
    private var parallax: AnyTransition {
        .modifier(
            active: L14ParallaxModifier(shift: -screenWidth * 0.3, dim: 0.2),
            identity: L14ParallaxModifier(shift: 0, dim: 0)
        )
    }

    private var edgeSwipe: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .global)
            .onChanged { value in
                guard canSwipe, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard dx > abs(dy), dx > 0 else { return }
                if peek == nil { peek = session.peek() }
                backDrag = dx
            }
            .onEnded { value in
                let velocity = value.velocity.width
                guard canSwipe, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else {
                    if backDrag != 0 {
                        let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L14Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                        withAnimation(motion) { backDrag = 0 }
                    }
                    return
                }
                let projected = value.predictedEndTranslation.width
                if projected > screenWidth * 0.5 {
                    session.chime(.light)
                    let motion = velocity == 0 ? CheinMotion.swipeBackFinish : L14Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity)
                    withAnimation(motion) {
                        backDrag = screenWidth
                    } completion: {
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) {
                            if canSwipe { session.back(animation: nil) }
                            backDrag = 0
                            peek = nil
                        }
                    }
                } else {
                    session.chime(.selection)
                    let motion = velocity == 0 ? CheinMotion.swipeBackCancel : L14Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity)
                    withAnimation(motion) { backDrag = 0 } completion: { peek = nil }
                }
            }
    }

    private var canSwipe: Bool {
        !systemBack && session.routes.count > 1 && session.sheet == nil && session.dialog == nil && session.sheetBehind.isEmpty
            && !session.showContact && !innerNavigation
    }

    private var nav: some View {
        CheinPageRow(title: collapsed || session.route.hasInlineTitle ? session.largeTitle() : "", inBar: systemBack,
                     showsTrailing: hasTrailing) {
            trailing(glass: false)
        } row: {
            navRow
        }
    }

    private var hasTrailing: Bool {
        switch session.route.pageID {
        case "invoice-list", "withdraw-apply": true
        case "invoice-title-edit": L14InvoiceTitleEdit.formStates.contains(session.route.state)
        default: false
        }
    }

    private var navRow: some View {
        ZStack {
            Text(session.largeTitle())
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.rowHeight)
                .opacity(collapsed || session.route.hasInlineTitle ? 1 : 0)
                .accessibilityHidden(!(collapsed || session.route.hasInlineTitle))
            HStack(spacing: 0) {
                CheinBackButton { session.back() }
                Spacer(minLength: 0)
                trailing(glass: true)
            }
        }
        .padding(.horizontal, session.route.hasCompactInvoiceLayout ? CheinSpace.side : CheinRadius.xs)
        .frame(minHeight: session.route.navigationHeight)
        .animation(CheinMotion.glass, value: collapsed)
    }

    /// `glass`: the drawn row's own circle; in the system bar the system draws the glass.
    @ViewBuilder
    private func trailing(glass: Bool) -> some View {
        switch session.route.pageID {
        case "invoice-list":
            // proto r2 `nav.right`: a glass 抬头 capsule that opens 发票抬头.
            Group {
                if glass {
                    L14TextNavButton(title: session.t(L14Copy.titlesShort)) { session.go(CheinLink.to("invoice-titles")) }
                } else {
                    Button(session.t(L14Copy.titlesShort)) { session.go(CheinLink.to("invoice-titles")) }
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .accessibilityLabel(Text(session.t(L14Copy.invoiceTitles)))
        case "withdraw-apply":
            L14IconButton(system: "clock", label: session.t(L14Copy.withdrawHistory), glass: glass) { session.go("withdraw-history") }
        case "invoice-title-edit" where L14InvoiceTitleEdit.formStates.contains(session.route.state):
            // Ref: round glass Help circle top-right (FORMS-REVOLUT §5); proto forms-1219g help → 抬头怎么填 info sheet.
            L14IconButton(system: "questionmark.circle", label: session.t(L14Copy.help), glass: glass) { titleHelp = true }
                .cheinInfoSheet(isPresented: $titleHelp, title: session.t(L14Copy.titleHelpTitle), message: session.t(L14Copy.titleHelpBody), button: session.t(L14Copy.gotIt))
        default:
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
    }

    private var localBack: (@MainActor @Sendable () -> Void)? {
        guard session.route.hasGrowthNavigation, session.routes.count > 1 else { return nil }
        let token = session.route.token
        return { [weak session] in
            guard session?.route.token == token, (session?.routes.count ?? 0) > 1 else { return }
            session?.back()
        }
    }

    private var page: some View {
        L14PageSwitch(session: session, rowBack: !systemBack)
            .environment(\.cheinLocalBack, localBack.map { back in { @MainActor @Sendable in back() } })
    }
}

/// `.under` / swipe-back painting for the page below the top one.
struct L14ParallaxModifier: ViewModifier {
    let shift: CGFloat
    let dim: Double

    func body(content: Content) -> some View {
        content
            .offset(x: shift)
            .brightness(-dim)
    }
}

/// The previous page, drawn still under an edge swipe.
struct L14PeekScreen: View {
    @ObservedObject var session: L14Session
    var systemBack = false

    var body: some View {
        VStack(spacing: 0) {
            if !session.route.hasGrowthNavigation {
                CheinPageRow(title: session.route.hasInlineTitle ? session.largeTitle() : "", inBar: systemBack) {
                    HStack(spacing: 0) {
                        if session.routes.count > 1 {
                            CheinBackButton {}
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, session.route.hasCompactInvoiceLayout ? CheinSpace.side : CheinRadius.xs)
                    .frame(minHeight: session.route.navigationHeight)
                }
            }
            L14PageSwitch(session: session)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background { session.route.pageGround }
    }
}

/// QA-111 (NATIVE-RULES R1): the wallet pushed onto another lane's stack. That bar has the system back, so each
/// wallet page (`routes[index]`) is its own system push: the system back and edge swipe pop exactly one page and
/// trim `routes`, and the wallet draws no back of its own. A page under the top one is drawn from a copy of the
/// session cut at that page, like the page under the frame's edge swipe (`L14PeekScreen`).
struct L14SystemStack: View {
    @ObservedObject var session: L14Session
    let index: Int
    @State private var below: L14Session?

    var body: some View {
        page
            .navigationDestination(isPresented: shown) {
                AnyView(L14SystemStack(session: session, index: index + 1))
            }
            .onChange(of: session.routes.count) { _, _ in below = covered ? snapshot : nil }
    }

    private var covered: Bool { index < session.routes.count - 1 }

    @ViewBuilder private var page: some View {
        if index < session.routes.count {
            if covered {
                L14PeekScreen(session: snapshot, systemBack: true)
                    .allowsHitTesting(false)
            } else {
                L14Host(session: session, systemBack: true)
            }
        } else {
            // Popped: only the ground is left while the system slide takes the page away.
            session.route.pageGround.ignoresSafeArea()
        }
    }

    /// The cached copy while it still shows this page; a fresh one for the frame the page is first covered.
    private var snapshot: L14Session {
        if let below, below.routes.count == index + 1, below.route.token == session.routes[index].token { return below }
        return session.peek(keeping: index + 1) ?? session
    }

    private var shown: Binding<Bool> {
        let session = session, index = index
        return Binding(
            get: { session.routes.count > index + 1 },
            set: { if !$0 { session.popSystem(toCount: index + 1) } }
        )
    }
}

struct L14PageSwitch: View {
    @ObservedObject var session: L14Session
    /// The wallet's own nav row draws the back (`L14Host` without `systemBack`).
    var rowBack = false
    @Environment(\.cheinPushedPage) private var pushed

    var body: some View {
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
            // QA-349: in the wallet's own host (nav row, no system bar) another lane's page is swapped in place (登录 from
            // the wallet): it pops one wallet page, and the row's back is the only one (`cheinPushedPage` true). Under the
            // system bar (`L14SystemStack`) every wallet page is a real push, so `dismiss` already pops one page there.
            CheinRoutedPage(id: session.route.pageID, state: session.route.state, params: session.route.params).id(session.route.token)
                .environment(\.cheinInPlacePage, rowBack ? inPlaceBack.map { CheinInPlacePage(id: session.route.pageID, back: $0) } : nil)
                .environment(\.cheinPushedPage, rowBack || pushed)
        }
    }

    private var inPlaceBack: (@MainActor @Sendable () -> Void)? {
        guard session.routes.count > 1 else { return nil }
        let token = session.route.token
        return { [weak session] in
            guard session?.route.token == token, (session?.routes.count ?? 0) > 1 else { return }
            session?.back()
        }
    }
}

/// `.toast`: a black capsule that drops from the island, growing from 0.6 × 0.5 while it fades in.
struct L14ToastModifier: ViewModifier {
    let shown: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: shown ? 1 : 0.6, y: shown ? 1 : 0.5, anchor: .top)
            .offset(y: shown ? 0 : -CheinSpace.titleToContent * 2)
            .opacity(shown ? 1 : 0)
    }
}

extension L14Route {
    /// Every wallet page uses the same 44 pt nav row and large-title inset (proto r2: one header for all eight).
    var hasCompactInvoiceLayout: Bool {
        ["invoice-list", "invoice-apply", "invoice-detail", "invoice-titles", "invoice-title-edit",
         "points-history", "withdraw-history", "withdraw-apply"].contains(pageID)
    }

    /// proto r2 `large: false`: these pages show a centred inline title instead of the large title.
    var hasInlineTitle: Bool {
        pageID == "invoice-apply" || pageID == "invoice-detail"
    }

    private var hasCompactNavigation: Bool { hasCompactInvoiceLayout }

    fileprivate var navigationHeight: CGFloat {
        hasCompactNavigation ? CheinHit.minimum : CheinSpace.rowHeight
    }

    @MainActor @ViewBuilder
    fileprivate var pageGround: some View {
        if hasCompactNavigation { CheinAmbientGround() } else { CheinColor.ground }
    }

    fileprivate var hasGrowthNavigation: Bool { pageID == "complaint" || pageID == "growth" }
}

/// 联系客服 on invoices: only the ways the player can use now (`CheinSupportLine.contact`).
enum L14Support {
    @MainActor static var rows: [CheinSupportContact.Row] { CheinSupportLine.contact.rows }
}
