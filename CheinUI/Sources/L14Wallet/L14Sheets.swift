import CheinDesign
import SwiftUI

struct L14SheetRouter: View {
    let sheet: L14Sheet
    @ObservedObject var session: L14Session

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    if plainHead {
                        Text(title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                    } else {
                        HStack(alignment: .center, spacing: CheinRadius.s) {
                            Text(title)
                                .font(.chein(.title3, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: CheinRadius.xs)
                            CheinGlassClose { session.closeSheet() }
                        }
                    }
                    content
                }
                .padding(CheinSpace.side)
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .cheinGround(.content)
            L14DialogLayer(session: session)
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
            supportRow(system: "phone", title: session.t(L14Copy.phoneSupport), detail: session.t(L14Copy.phoneNumber), chevron: !invoicePage) { session.dialog = .callSupport }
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
        ZStack(alignment: .bottom) {
            CheinColor.ground.opacity(0.72)
                .ignoresSafeArea()
                .onTapGesture { session.closeSheet() }
            VStack(spacing: CheinRadius.s) {
                Capsule()
                    .fill(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinRadius.xs)
                CheinButton(session.t(L14Copy.manageTitles), kind: .secondary) { session.go(CheinLink.to("invoice-titles")) }
                CheinButton(session.t(L14Copy.contactInvoiceSupport), kind: .secondary) { session.present(.support) }
                CheinButton(session.t(L14Copy.cancel), kind: .secondary) { session.closeSheet() }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(.horizontal, CheinRadius.s)
            .padding(.bottom, CheinRadius.s)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

struct L14Host: View {
    @ObservedObject var session: L14Session
    @State private var collapsed = false

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                page
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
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
            }
            if session.sheet == nil {
                L14DialogLayer(session: session)
            }
            if session.sheet == .more {
                L14MoreMenu(session: session)
            }
        }
        .coordinateSpace(name: "l14")
        .onPreferenceChange(L14TitleYKey.self) { y in
            let next = y < CheinSpace.hit && y != 0
            if next != collapsed { collapsed = next }
        }
        .sheet(item: presentedSheet) { sheet in
            L14SheetRouter(sheet: sheet, session: session)
                .l14Detents(full: sheet == .send)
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
        .animation(CheinMotion.pop, value: session.toastID)
        .animation(CheinMotion.sheet, value: session.dialog?.id)
        .animation(CheinMotion.sheet, value: session.sheet == .more)
    }

    private var pinsTitle: Bool { session.route.pageID == "invoice-apply" }

    private var presentedSheet: Binding<L14Sheet?> {
        Binding(
            get: { session.sheet == .more ? nil : session.sheet },
            set: { session.sheet = $0 }
        )
    }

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
                    session.dialog = .deleteTitle(session.route.titleID ?? "h1")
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
            EmptyView()
        }
    }
}
