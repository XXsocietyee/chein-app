import CheinDesign
import CheinRoute
import SwiftUI

/// `club-payout` (个人收款): binding status card, the bind consent pop-up (Revolut card), the 1.1 s binding
/// spinner, and the unbind danger sheet with its busy confirm.
/// With a registered `L09PayoutData` (signed in) it reads the server's binding status for the link's `clubId` (or the
/// first club of `/api/club/settlement/mine`, as the old route), and bind / unbind go through the same Core service.
struct PayoutScreen: View {
    @State private var mode: String
    @State private var askBind = false
    @State private var askUnbind = false
    @State private var unbinding = false
    @State private var unbound = 0
    @State private var retrying = false
    @State private var reloaded = 0
    @State private var liveClubID: Int?
    @State private var liveStatus: L09PayoutStatus?
    @State private var liveRun = 0
    @State private var signingIn = false
    @State private var liveNotice: String?
    @State private var askUnbindFailed = false
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
    }

    @MainActor private var live: L09PayoutData? { L09PayoutLive.data }
    @MainActor private var office09: L09ClubOfficeData? { L09Live.data }

    var body: some View {
        OfficePage(title: CheinCopy(zh: "个人收款", en: "Personal payments")) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载个人收款", en: "Loading personal payouts"))
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "个人收款加载失败", en: "Personal payments failed to load"),
                    detail: CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"),
                    actionTitle: CheinCopy(zh: "重新加载", en: "Reload"),
                    busy: retrying,
                    hugAction: true,
                    action: {
                        guard !retrying else { return }
                        retrying = true
                    }
                )
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "登录后查看个人收款", en: "Sign in to view personal payments"),
                    onSignIn: { signingIn = true }
                )
            case "missing-param":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "没有找到这个俱乐部", en: "Couldn't find this club"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "no-club":
                OfficeStatus(
                    symbol: "person.2",
                    title: CheinCopy(zh: "还没有自己的俱乐部", en: "You don't have a club of your own yet"),
                    actionTitle: CheinCopy(zh: "创建俱乐部", en: "Create club"),
                    hugAction: true,
                    action: { office.open(CheinLink.to("club-create")) }
                )
            default:
                statusBody
            }
        }
        .overlay {
            if askBind {
                L09PayoutDialog(
                    title: CheinCopy(zh: "绑定个人收款", en: "Link personal payout"),
                    message: CheinCopy(zh: "收入将分账到你本人的微信，绑定后可随时解除。", en: "Income is split to your own WeChat. You can unlink it anytime after linking."),
                    confirm: CheinCopy(zh: "同意并绑定", en: "Agree and link"),
                    onConfirm: {
                        mode = "binding"
                        if live != nil { Task { await liveBind() } }
                    },
                    onDismiss: { askBind = false }
                )
            } else if askUnbind {
                OfficePresenter(onDismiss: { askUnbind = false }) {
                    L09PayoutUnbindSheet(busy: unbinding, finished: unbound) {
                        guard !unbinding else { return }
                        unbinding = true
                    }
                }
            } else if askUnbindFailed {
                L09PayoutDialog(
                    title: CheinCopy(zh: "没能完成", en: "That didn't finish"),
                    message: CheinCopy(zh: "解除失败，请重试", en: "Couldn't unbind. Try again."),
                    confirm: CheinCopy(zh: "重试", en: "Retry"),
                    cancel: CheinCopy(zh: "先不弄了", en: "Leave it"),
                    onConfirm: {
                        office.report(CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"), .warning)
                    },
                    onDismiss: { askUnbindFailed = false }
                )
            }
        }
        .task(id: liveRun) { await loadLive() }
        .sheet(isPresented: $signingIn, onDismiss: { liveRun += 1 }) {
            if let office09 { office09.l09SignInView() }
        }
        .task(id: mode) {
            guard live == nil else { return }
            if mode == "bind-failed" {
                try? await Task.sleep(nanoseconds: OfficeWait.search)
                guard !Task.isCancelled, mode == "bind-failed" else { return }
                office.report(CheinCopy(zh: "绑定失败，请重试", en: "Couldn't bind. Try again."), .warning)
            } else if mode == "unbind-failed" {
                try? await Task.sleep(nanoseconds: OfficeWait.search)
                guard !Task.isCancelled, mode == "unbind-failed" else { return }
                askUnbindFailed = true
            }
        }
        .task(id: mode) {
            guard live == nil, mode == "binding" else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.bind)
            guard !Task.isCancelled, mode == "binding" else { return }
            mode = "bound"
            office.report(CheinCopy(zh: "已绑定", en: "Linked"), .success)
        }
        .task(id: unbinding) {
            guard unbinding else { return }
            if live != nil {
                await liveUnbind()
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, unbinding else { return }
            unbinding = false
            unbound += 1
            mode = "normal"
            office.report(CheinCopy(zh: "已解除绑定", en: "Unlinked"), .success)
        }
        .task(id: retrying) {
            guard retrying else { return }
            if live != nil {
                retrying = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, retrying else { return }
            retrying = false
            reloaded += 1
            mode = "normal"
        }
        .cheinHaptic(.success, trigger: reloaded)
    }

    // MARK: live

    @MainActor private func loadLive() async {
        guard let live, let office09 else { return }
        guard office09.l09SignedIn else {
            mode = "signed-out"
            return
        }
        if liveStatus == nil { mode = "loading" }
        var club: Int? = liveClubID ?? L09Params.clubID(params)
        if club == nil {
            let fallback: CheinLoad<Int> = await live.l09PayoutDefaultClub()
            guard !Task.isCancelled else { return }
            switch fallback {
            case .loading:
                return
            case .empty:
                mode = "no-club"
                return
            case .failed(let message):
                mode = message == L09LoadMessage.missingParam ? "missing-param" : "error"
                return
            case .loaded(let id):
                club = id
            }
        }
        guard let clubID = club else { return }
        liveClubID = clubID
        let result: CheinLoad<L09PayoutStatus> = await live.l09PayoutStatus(clubID: clubID)
        guard !Task.isCancelled else { return }
        switch result {
        case .loading:
            return
        case .empty:
            mode = "error"
        case .failed(let message):
            mode = message == L09LoadMessage.missingParam ? "missing-param" : "error"
        case .loaded(let status):
            liveStatus = status
            mode = status.state
        }
    }

    @MainActor private func liveBind() async {
        guard let live, let clubID = liveClubID else { return }
        liveNotice = nil
        let result: L09PayoutWrite = await live.l09PayoutBind(clubID: clubID)
        switch result {
        case .done:
            office.report(CheinCopy(zh: "已绑定", en: "Linked"), .success)
        case .failed(let message):
            liveNotice = message.isEmpty ? CheinCopy(zh: "绑定失败，请重试", en: "Couldn't link. Please try again").text(lang) : message
            office.report(CheinCopy(zh: "绑定失败", en: "Couldn't link"), .warning)
        }
        mode = liveStatus?.state ?? "normal"
        liveRun += 1
    }

    @MainActor private func liveUnbind() async {
        guard let live, let clubID = liveClubID else {
            unbinding = false
            return
        }
        liveNotice = nil
        let result: L09PayoutWrite = await live.l09PayoutUnbind(clubID: clubID)
        unbinding = false
        switch result {
        case .done:
            unbound += 1
            office.report(CheinCopy(zh: "已解除绑定", en: "Unlinked"), .success)
            liveRun += 1
        case .failed(let message):
            unbound += 1
            liveNotice = message.isEmpty ? CheinCopy(zh: "解除失败，请重试", en: "Couldn't unlink. Please try again").text(lang) : message
            office.report(CheinCopy(zh: "解除失败", en: "Couldn't unlink"), .warning)
        }
    }

    private var statusCopy: CheinCopy {
        switch mode {
        case "bound", "unbind-failed": CheinCopy(zh: "已绑定", en: "Linked")
        case "paused": CheinCopy(zh: "已暂停", en: "Paused")
        default: CheinCopy(zh: "未绑定", en: "Not linked")
        }
    }

    /// `B.row` tones: ok = green, warn = orange, none = the faint ink.
    private var statusTint: Color {
        switch mode {
        case "bound", "unbind-failed": CheinColor.success
        case "paused": CheinColor.warning
        default: CheinColor.textTertiary
        }
    }

    private var statusBody: some View {
        VStack(alignment: .leading, spacing: 0) {
            OfficeCard {
                OfficeLine(title: CheinCopy(zh: "状态", en: "Status").text(lang), value: statusCopy.text(lang), valueColor: statusTint)
                    .animation(CheinMotion.glass, value: mode)
                if mode == "paused" {
                    Divider().padding(.leading, CheinSpace.side)
                    OfficeLine(
                        title: CheinCopy(zh: "原因", en: "Reason").text(lang),
                        value: CheinCopy(zh: "绑定尚未确认", en: "Link not confirmed yet").text(lang),
                        valueColor: CheinColor.textTertiary
                    )
                }
                if liveStatus == nil || liveStatus?.payoutPending == true {
                Divider().padding(.leading, CheinSpace.side)
                OfficeLine(
                    title: CheinCopy(zh: "收款", en: "Collect payment").text(lang),
                    value: CheinCopy(zh: "平台开通后开始", en: "Starts once the platform is activated").text(lang),
                    valueColor: CheinColor.textTertiary
                )
                }
            }
            if liveStatus == nil || live?.l09PayoutWritesOpen == true {
                actions
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.titleToContent)
            }
            if let liveNotice {
                Text(liveNotice)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.xsSpace)
            }
            OfficeText(
                copy: CheinCopy(zh: "只认服务端给的绑定状态，不在端上推断资金结果。", en: "Uses only the binding status from the server. Fund results aren't inferred on the device."),
                style: .caption,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    /// The prototype's `.clubs-b-cta` is a flex row: 重新绑定 and 解除绑定 sit side by side when paused.
    @ViewBuilder
    private var actions: some View {
        HStack(alignment: .top, spacing: CheinSpace.xsSpace) {
            if mode == "binding" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在绑定", en: "Linking").text(lang)))
                    .transition(.opacity)
            } else if mode != "bound" && mode != "unbind-failed" {
                CheinButton(
                    mode == "paused"
                        ? CheinCopy(zh: "重新绑定", en: "Link again").text(lang)
                        : CheinCopy(zh: "同意并绑定", en: "Agree and link").text(lang)
                ) { askBind = true }
                .transition(.opacity)
            }
            if mode == "bound" || mode == "paused" || mode == "unbind-failed", liveStatus?.canUnbind ?? true {
                CheinButton(CheinCopy(zh: "解除绑定", en: "Unlink").text(lang), kind: .secondary, haptic: .light) {
                    askUnbind = true
                }
                .transition(.opacity)
            }
        }
        .animation(CheinMotion.glass, value: mode)
    }
}

/// Revolut-style centred pop-up (`openDialog`): dark rounded card, bold title, grey explanation, a white
/// primary pill and a grey cancel pill. It springs in from 108 % and the scrim (72 % black) closes it.
fileprivate struct L09PayoutDialog: View {
    let title: CheinCopy
    let message: CheinCopy
    let confirm: CheinCopy
    var cancel: CheinCopy = CheinCopy(zh: "取消", en: "Cancel")
    let onConfirm: () -> Void
    let onDismiss: () -> Void
    @State private var shown = false
    @State private var leaving = false
    @Environment(\.cheinLang) private var lang

    private var visible: Bool { shown && !leaving }

    var body: some View {
        ZStack {
            CheinColor.ground
                .opacity(visible ? 0.72 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { close() }
                .accessibilityLabel(Text(CheinCopy(zh: "关闭", en: "Close").text(lang)))
                .accessibilityAddTraits(.isButton)
            VStack(spacing: 0) {
                OfficeText(copy: title, style: .title3, weight: .bold, alignment: .center)
                    .frame(maxWidth: .infinity)
                OfficeText(copy: message, style: .subhead, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.xsSpace)
                VStack(spacing: CheinSpace.xsSpace) {
                    CheinButton(confirm.text(lang)) {
                        guard !leaving else { return }
                        onConfirm()
                        close()
                    }
                    CheinButton(cancel.text(lang), kind: .secondary, haptic: .light) {
                        close()
                    }
                }
                .padding(.top, CheinSpace.titleToContent)
            }
            .padding(.horizontal, CheinSpace.titleToContent)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinSpace.titleToContent)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.sheet))
            .padding(.horizontal, CheinSpace.side)
            .scaleEffect(visible ? 1 : 1.08)
            .opacity(visible ? 1 : 0)
            .accessibilityAddTraits(.isModal)
        }
        .preference(key: OfficeSheetCoverKey.self, value: true)
        .onAppear {
            withAnimation(CheinMotion.pop) { shown = true }
        }
    }

    private func close() {
        guard !leaving else { return }
        withAnimation(CheinMotion.glass) {
            leaving = true
        } completion: {
            onDismiss()
        }
    }
}

/// `B.dangerSheet` for 解除绑定: centred title, consequence rows (the warning row in red), the tinted danger
/// pill (warning haptic, busy spinner) and a plain 取消. It closes itself once the unbind has gone through.
fileprivate struct L09PayoutUnbindSheet: View {
    let busy: Bool
    let finished: Int
    let onConfirm: () -> Void
    @Environment(\.officeSheetDismiss) private var dismiss
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: CheinHit.minimum - CheinRadius.xs, height: CheinRadius.xs / 2)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            OfficeText(copy: CheinCopy(zh: "解除个人收款？", en: "Unlink personal payouts?"), style: .body, weight: .semibold, alignment: .center)
                .frame(maxWidth: .infinity)
                .padding(.top, CheinSpace.side)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                row(symbol: "info.circle", tint: CheinColor.textTertiary, copy: CheinCopy(zh: "解除后新的俱乐部收入会暂停，重新绑定后继续", en: "New club income will pause after unlinking. It resumes once you link again."))
                row(symbol: "ticket", tint: CheinColor.textTertiary, copy: CheinCopy(zh: "已经入账的收入不受影响", en: "Income already credited is not affected"))
                row(symbol: "exclamationmark.triangle", tint: CheinColor.destructive, copy: CheinCopy(zh: "需要时可以重新绑定", en: "You can link again when needed"))
            }
            .padding(.top, CheinSpace.side)
            VStack(spacing: CheinSpace.xsSpace) {
                OfficeDangerButton(title: CheinCopy(zh: "解除绑定", en: "Unlink").text(lang), busy: busy, action: onConfirm)
                    .accessibilityValue(Text(busy ? CheinCopy(zh: "正在解除", en: "Unlinking").text(lang) : ""))
                OfficeSheetCancel()
            }
            .padding(.top, CheinSpace.titleToContent)
        }
        .onChange(of: finished) { _, _ in
            dismiss()
        }
    }

    private func row(symbol: String, tint: Color, copy: CheinCopy) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.footnote))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            OfficeText(copy: copy, style: .footnote, color: CheinColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview("club-payout") {
    OfficeStateGallery(states: ["normal", "bound", "paused", "binding", "loading", "error", "missing-param", "no-club", "bind-failed", "unbind-failed"]) {
        PayoutScreen(state: $0)
    }
}
