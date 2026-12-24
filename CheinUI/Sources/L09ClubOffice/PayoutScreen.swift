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
    @State private var retrying = false
    @State private var reloaded = 0
    @State private var liveClubID: Int?
    @State private var liveStatus: L09PayoutStatus?
    @State private var liveRun = 0
    @State private var signingIn = false
    @State private var liveNotice: String?
    @State private var askUnbindFailed = false
    /// The club-creation check, read while the no-club box shows (nil until it answers).
    @State private var creation: L09ClubCreation?
    @Environment(\.office) private var office
    @Environment(\.officeParams) private var params
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
    }

    @MainActor private var live: L09PayoutData? { L09PayoutLive.data }
    @MainActor private var office09: L09ClubOfficeData? { L09Live.data }

    /// No club of one's own: 创建俱乐部 only where creating a club is open (`L09CreateEntry`, as the workbench).
    @MainActor private var noClubBody: some View {
        let creates: Bool = L09CreateEntry.shows(creation, live: live != nil)
        var create: (() -> Void)? = nil
        if creates { create = { office.open(CheinLink.to("club-create")) } }
        return OfficeStatus(
            symbol: "person.2",
            title: CheinCopy(zh: "还没有自己的俱乐部", en: "You don't have a club of your own yet"),
            actionTitle: creates ? CheinCopy(zh: "创建俱乐部", en: "Create club") : nil,
            hugAction: true,
            action: create
        )
        .task {
            guard live != nil, creation == nil else { return }
            if let office09 {
                creation = await office09.l09ClubCreation()
            } else {
                creation = .unknown
            }
        }
    }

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
                noClubBody
            default:
                statusBody
            }
        }
        .officeAlert(isPresented: $askBind) {
            OfficeDialog(
                title: CheinCopy(zh: "绑定个人收款", en: "Link personal payout"),
                message: CheinCopy(zh: "收入将分账到你本人的微信，绑定后可随时解除。", en: "Income is split to your own WeChat. You can unlink it anytime after linking."),
                confirm: CheinCopy(zh: "同意并绑定", en: "Agree and link"),
                onConfirm: {
                    mode = "binding"
                    if live != nil { Task { await liveBind() } }
                }
            )
        }
        .officeAlert(isPresented: $askUnbind) {
            OfficeDialog(
                title: CheinCopy(zh: "解除个人收款？", en: "Unlink personal payouts?"),
                message: CheinCopy(
                    zh: "解除后新的俱乐部收入会暂停，重新绑定后继续。",
                    en: "New club income pauses after unlinking and resumes when you link again."
                ),
                confirm: CheinCopy(zh: "解除绑定", en: "Unlink"),
                destructive: true,
                onConfirm: {
                    guard !unbinding else { return }
                    unbinding = true
                }
            )
        }
        .officeAlert(isPresented: $askUnbindFailed) {
            OfficeDialog(
                title: CheinCopy(zh: "没能完成", en: "That didn't finish"),
                message: CheinCopy(zh: "解除失败，请重试", en: "Couldn't unbind. Try again."),
                confirm: CheinCopy(zh: "重试", en: "Retry"),
                cancelTitle: CheinCopy(zh: "先不弄了", en: "Leave it"),
                onConfirm: {
                    office.report(CheinCopy(zh: "网络异常，请重试", en: "Network error. Please try again"), .warning)
                }
            )
        }
        .task(id: liveRun) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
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
            office.report(CheinCopy(zh: "已解除绑定", en: "Unlinked"), .success)
            liveRun += 1
        case .failed(let message):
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
            // `.clubs-b-note`: 8 pt under the card, 13 pt faint ink, inset to the row text.
            OfficeText(
                copy: CheinCopy(zh: "收入分账到你本人的微信", en: "Income goes to your own WeChat"),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side + CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            if liveStatus == nil || live?.l09PayoutWritesOpen == true {
                actions
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
            }
            if let liveNotice {
                Text(liveNotice)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.xsSpace)
            }
        }
    }

    /// The prototype's `.clubs-b-cta` is a column (`flex-direction:column`): 重新绑定 above 解除绑定 when paused.
    @ViewBuilder
    private var actions: some View {
        VStack(spacing: CheinRadius.s) {
            if mode == "binding" {
                ProgressView()
                    .tint(CheinColor.primaryText)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.primaryFill, in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(CheinCopy(zh: "正在绑定", en: "Linking").text(lang)))
                    .transition(.opacity)
            } else if mode != "bound" && mode != "unbind-failed", liveStatus == nil || live?.l09PayoutBindOpen == true {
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

#Preview("club-payout") {
    OfficeStateGallery(states: ["normal", "bound", "paused", "binding", "loading", "error", "missing-param", "no-club", "bind-failed", "unbind-failed"]) {
        PayoutScreen(state: $0)
    }
}
