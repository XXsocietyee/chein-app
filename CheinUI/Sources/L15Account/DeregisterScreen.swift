import CheinRoute
import CheinDesign
import SwiftUI

/// 账号注销 as the approved page renders it (402 pt wide).
enum DeregisterMetrics {
    /// `.member-card`: 20 pt above and below, 18 at the sides.
    static let cardTop: CGFloat = 20
    static let cardSide: CGFloat = 18
    /// 15 pt lines on 24 pt.
    static let lineGap: CGFloat = 4
    /// `.member-cbox`: the 22 pt ring starts at the page margin, inside its 44 pt target.
    static let ringInset: CGFloat = 11
    /// The field stands 10 pt under the note.
    static let fieldTop: CGFloat = 10
}

struct DeregisterScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinRootTab) private var rootTab
    @StateObject private var deck = LaneDeck()
    let state: String
    @State private var phase: String
    @State private var formPhase = "normal"
    @State private var agreed = false
    @State private var code = ""
    @State private var sent = false
    @State private var cooldown = 0
    @State private var smsHint: CheinCopy?
    @State private var formNote: String?
    @State private var sending = false
    @State private var retrying = false
    @State private var refreshing = false
    @State private var rechecking = false
    @State private var showingTickets = false
    @State private var formBusy = false
    @State private var meter: CGFloat = 0
    /// Live facts; all nil / false while no live data is registered (prototype values).
    @State private var liveApple = false
    @State private var liveBlockers: [String]?
    @State private var liveExecuteAfter: String?
    @State private var liveError: String?
    /// Live: the form was drawn from an answer of the server, so coming back from 注销须知 can keep it.
    @State private var formRead = false

    init(state: String) {
        self.state = state
        // Live: checking from the first frame, not a form nobody has checked.
        _phase = State(initialValue: L15SettingsSource.data == nil ? state : "loading")
    }

    private var wechat: Bool { phase == "wechat" }
    private var codeOK: Bool { code.filter(\.isNumber).count == 6 }
    private var complete: Bool {
        if phase == "verify-unavailable" { return false }
        return agreed && (wechat || codeOK)
    }

    private var missing: CheinCopy {
        if !agreed { return C("请先勾选「我已阅读并理解注销后果」", "Confirm that you have read and understand what deletion means") }
        return C("请输入 6 位短信验证码", "Enter the 6-digit SMS code")
    }

    /// `.dock`: 我已阅读并理解注销后果 sits right above the confirm button.
    private var agreeRow: some View {
        Button {
            withAnimation(CheinMotion.pop) { agreed.toggle() }
            if agreed { formNote = nil }
            hub.pulse(.selection)
        } label: {
            HStack(alignment: .center, spacing: 0) {
                AccountCheckRing(on: agreed)
                Text(hub.text(C("我已阅读并理解注销后果", "I have read and understand the consequences of deleting my account")))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: CheinHit.minimum)
            .padding(.leading, -DeregisterMetrics.ringInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(LanePressStyle())
        // QA-117: the unchecked ring exposed selected = true. A conditional add alone can leave the trait set after a
        // state change, so the row adds or removes .isSelected explicitly and states its value (勾选 / 未勾选).
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(agreed ? .isSelected : [])
        .accessibilityRemoveTraits(agreed ? [] : .isSelected)
        .accessibilityValue(Text(hub.text(agreed ? C("已勾选", "Checked") : C("未勾选", "Not checked"))))
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
                .padding(.vertical, (CheinHit.minimum - CheinSpace.rowHeight) / 2)
            ScrollView {
                VStack(spacing: 0) {
                    AccountLargeTitle(title: C("账号注销", "Account deletion"))
                    content
                    // At the accessibility sizes the notice, the agreement and the button take half the screen: pinned,
                    // they covered the code field. There they end the page.
                    if showsConfirm && typeSize.isAccessibilitySize { confirmBar }
                }
            }
            // The code field uses the number pad, which has no return key: a scroll closes the keyboard.
            .scrollDismissesKeyboard(.interactively)
            // The bar is the scroll view's bottom inset with the kit fade: the content (and a focused code field) ends
            // above it instead of being cut by a straight edge.
            .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsConfirm && !typeSize.isAccessibilitySize {
                confirmBar
                    .cheinBottomFade(overlapping: CheinFormMetrics.buttonGap)
            }
            }
        }
        .modifier(LaneChrome())
        #if os(iOS)
        .fullScreenCover(isPresented: $showingTickets) { ticketWallet }
        #else
        .sheet(isPresented: $showingTickets) { ticketWallet }
        #endif
        .onDisappear {
            // st-wechat-reconfirm: stop a running WeChat confirmation; a later code is dropped.
            L15SettingsSource.data?.deregisterClosed()
            if phase == "submitting" { phase = formPhase }
            sending = false
            formBusy = false
            retrying = false
            refreshing = false
            rechecking = false
        }
        .task {
            // Back from 注销须知: the code, the agreement and what was typed stay.
            if formRead, phase == "normal" || phase == "wechat", L15SettingsSource.data?.deregisterResumed() == true { return }
            await loadLive()
        }
        .task(id: sending) {
            guard sending else { return }
            if let data = L15SettingsSource.data {
                let result: L15SettingsCodeResult = await data.deregisterSendCode()
                sending = false
                switch result {
                case .sent(let hint):
                    sent = true
                    // The hint is Chinese only.
                    smsHint = C(hint ?? "验证码已发送至绑定的手机号", "Verification code sent to your linked phone")
                    cooldown = 60
                    hub.pulse(.success)
                case .noPhone:
                    formNote = hub.text(C("此账号未绑定手机号，请先绑定手机号", "This account has no linked phone number. Link one first"))
                    hub.pulse(.warning)
                case .moved(let stage):
                    apply(stage)
                case .failed(let message):
                    formNote = hub.text(DeregisterRefusal.copy(message) ?? L15ALive.serverCopy(message, or: C("验证码没有发送", "The code wasn't sent")))
                    hub.pulse(.warning)
                }
                return
            }
            try? await Task.sleep(for: .seconds(0.7))
            guard !Task.isCancelled, sending else { return }
            sending = false
            sent = true
            smsHint = C("验证码已发送至尾号 8001 的手机号（演示：123456）", "Verification code sent to the phone ending in 8001 (demo: 123456)")
            cooldown = 60
            hub.pulse(.success)
        }
        .task(id: cooldown) {
            guard cooldown > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, cooldown > 0 else { return }
            cooldown -= 1
        }
        .task(id: phase) {
            guard phase == "submitting" else { return }
            if let data = L15SettingsSource.data {
                let stage: L15SettingsDeregisterStage = await data.deregisterSubmit(code: code)
                guard phase == "submitting" else { return }
                switch stage {
                case .pending, .signInAgain, .completed:
                    hub.say(C("注销申请已提交", "Account deletion request submitted"))
                    apply(stage)
                case .failed(let message):
                    // The form stays; the server's reason sits under the button.
                    withAnimation(CheinMotion.pop) { phase = formPhase }
                    // Not "not submitted": after a lost answer the reason can be that the status could not be read.
                    formNote = hub.text(DeregisterRefusal.copy(message) ?? L15ALive.serverCopy(message, or: C("操作未完成，请先查看状态再重试", "That didn't finish. Check the status before trying again.")))
                    dropCode()
                    hub.pulse(.warning)
                case .form:
                    // The server holds no application: nothing was submitted.
                    apply(stage)
                    formNote = hub.text(C("注销申请没有提交", "Deletion request not submitted"))
                    dropCode()
                    hub.pulse(.warning)
                default:
                    apply(stage)
                }
                return
            }
            // proto deregister bind: submitting → pending after 1.2 s.
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled, phase == "submitting" else { return }
            withAnimation(CheinMotion.pop) { phase = "pending" }
            hub.say(C("注销申请已提交", "Account deletion request submitted"))
        }
        .task(id: retrying) {
            guard retrying else { return }
            if L15SettingsSource.data != nil {
                await loadLive()
                retrying = false
                return
            }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard !Task.isCancelled, retrying else { return }
            retrying = false
            withAnimation(CheinMotion.pop) { phase = "normal" }
            hub.pulse(.success)
        }
        .task(id: refreshing) {
            guard refreshing else { return }
            if L15SettingsSource.data != nil {
                await loadLive()
                refreshing = false
                return
            }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard !Task.isCancelled, refreshing else { return }
            refreshing = false
            withAnimation(CheinMotion.pop) { phase = "normal" }
            hub.pulse(.success)
        }
        .task(id: rechecking) {
            guard rechecking else { return }
            if L15SettingsSource.data != nil {
                await loadLive()
                rechecking = false
                return
            }
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard !Task.isCancelled, rechecking else { return }
            rechecking = false
            withAnimation(CheinMotion.pop) { phase = "normal" }
            hub.say(C("已无阻断事项", "No blockers left"))
        }
        .environmentObject(deck)
        .animation(CheinMotion.push, value: phase)
    }

    private var confirmBar: some View {
        // proto `.btn.danger` docked under the agreement row; the kit capsule shows the spinner while submitting.
        VStack(alignment: .leading, spacing: CheinFormMetrics.buttonGap) {
            // `.dock-legal .legal-pin`: the notice link sits above the agreement row.
            Button { hub.go(CheinLink.to("legal"), params: ["type": "deregister"]) } label: {
                Text(hub.text(C("查看《账号注销须知》", "View “Account Deletion Notice”")))
                    .font(.chein(.caption))
                    .underline()
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(LanePressStyle())
            agreeRow
                .disabled(phase == "submitting")
            CheinCapsuleButton(
                hub.text(wechat ? (liveApple ? C("通过 Apple 确认并申请注销", "Confirm with Apple and request account deletion") : C("微信确认并申请注销", "Confirm with WeChat and request account deletion")) : C("确认申请注销", "Confirm account deletion request")),
                kind: .destructive,
                isLoading: phase == "submitting",
                haptic: .warning
            ) {
                guard deck.layers.isEmpty else { return }
                if complete {
                    formNote = nil
                    deck.dialog(
                        C("确认注销账号？", "Delete your account?"),
                        message: C("提交后进入七日冷静期，账号功能将暂停。冷静期结束后账号无法恢复。", "After submitting, a 7-day cooling-off period starts and account features are paused. After it ends, the account can't be recovered."),
                        confirm: C("确认注销", "Confirm deletion"),
                        destructive: true
                    ) {
                        guard ["normal", "wechat", "sms-error", "apply-error"].contains(phase), complete else { return }
                        formPhase = phase
                        withAnimation(CheinMotion.glass) { phase = "submitting" }
                    }
                } else {
                    formNote = hub.text(missing)
                }
            }
            .opacity(complete || phase == "submitting" || phase == "verify-unavailable" ? 1 : AccountMetrics.dim)
            .disabled(phase == "verify-unavailable")
            if let formNote {
                CheinFieldFooter(error: formNote)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinFormMetrics.buttonGap)
        .padding(.bottom, CheinFormMetrics.dockBottom)
    }

    private var showsConfirm: Bool {
        ["normal", "wechat", "submitting", "sms-error", "apply-error", "verify-unavailable"].contains(phase)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            // proto settings.js deregister@loading: `.state-box` with the .member-spin ring over the bold line.
            AccountStatus(
                systemImage: "hourglass",
                title: C("正在核验注销条件", "Checking deletion conditions"),
                busy: true
            )
        case "error":
            VStack(spacing: CheinSpace.side) {
                requirementStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("注销条件核验失败", "Deletion condition check failed"),
                    detail: liveError.map { C($0, $0) } ?? C("网络异常，注销条件没有核验成功", "Network error. Couldn't check deletion conditions"),
                    actionTitle: retrying ? nil : C("重试", "Retry")
                ) {
                    if !retrying { retrying = true }
                }
                if retrying {
                    AccountSpinner()
                        .frame(maxWidth: .infinity)
                }
            }
        case "signed-out":
            requirementStatus(
                systemImage: "person",
                title: C("登录后查看账号注销条件", "Sign in to view account deletion requirements"),
                actionTitle: C("登录", "Sign in")
            ) { hub.go(CheinLink.to("login")) }
        case "no-permission":
            VStack(spacing: CheinSpace.side) {
                requirementStatus(
                    systemImage: "lock",
                    title: C("当前身份不能查看注销条件", "Your current role can't view account deletion conditions"),
                    detail: C("请切换到本人账号", "Switch to your own account"),
                    actionTitle: refreshing ? nil : C("刷新", "Refresh")
                ) {
                    if !refreshing { refreshing = true }
                }
                if refreshing {
                    AccountSpinner()
                        .frame(maxWidth: .infinity)
                }
            }
        case "unknown":
            VStack(spacing: CheinSpace.side) {
                requirementStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("账号状态待确认", "Account status unconfirmed"),
                    actionTitle: retrying ? nil : C("重试", "Retry")
                ) {
                    if !retrying { retrying = true }
                }
                if retrying {
                    AccountSpinner()
                        .frame(maxWidth: .infinity)
                }
            }
        case "pending", "cooling-ended", "cancel-error":
            cooling
        case "blocked":
            blocked
        case "normal", "wechat", "submitting", "sms-error", "apply-error", "verify-unavailable":
            form
        case "completed":
            requirementStatus(
                systemImage: "checkmark.circle",
                title: C("账号已注销", "Account deleted"),
                actionTitle: C("完成", "Done")
            ) {
                // The account is gone: leave to 我的, signed out, as 退出登录 does.
                if let rootTab { rootTab("me", "signed-out", nil) }
                else { hub.go(CheinLink.to("me"), state: "signed-out") }
            }
        default:
            EmptyView()
        }
    }

    private var cooling: some View {
        let ended = phase == "cooling-ended"
        // proto .member-card: 18/16 padding, 17 pt bold h4 6 pt over 15 pt --ink2 copy at 1.6.
        return VStack(alignment: .leading, spacing: AccountMetrics.stackGap) {
            Text(hub.text(C("注销申请已提交", "Account deletion request submitted")))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(hub.text(ended
                ? C("冷静期已结束，账号将在随后的凌晨批次中完成注销；完成前仍可撤销。", "The cooling-off period has ended. Your account will be deleted early in the morning. You can still cancel before then.")
                : C("账号功能已暂停，冷静期结束前可撤销申请", "Account features paused. You can cancel the request before the cooling-off period ends")))
                .font(.chein(.subhead))
                .lineSpacing(DeregisterMetrics.lineGap)
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            // proto .member-kv: 9 pt rows under a .5 pt --line, tabular semibold value.
            // At accessibility sizes the time stands under its name; beside it both had a few characters per line.
            AccountRowLayout.line(typeSize, spacing: AccountMetrics.tight).callAsFunction {
                Text(hub.text(ended ? C("冷静期结束时间", "Cooling-off period ends") : C("预计执行时间", "Estimated deletion time")))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(liveExecuteAfter ?? (L15SettingsSource.data != nil ? "—" : ended ? "2026-12-11 00:00" : "2026-12-18 03:00"))
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, AccountMetrics.hair + 1)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha * 1.5))
                    .frame(height: AccountMetrics.rule / 2)
            }
            .padding(.top, 4)
            // Live has no start of the seven days, only their end: no day is counted.
            if !ended && L15SettingsSource.data == nil {
                Capsule()
                    .fill(CheinColor.secondaryFill)
                    .frame(height: AccountMetrics.hair)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(CheinColor.success)
                            .frame(maxWidth: .infinity)
                            .scaleEffect(x: max(meter, 0.001), anchor: .leading)
                    }
                    .padding(.top, 4)
                    .onAppear {
                        withAnimation(CheinMotion.sheet.delay(0.2)) { meter = 1.0 / 7.0 }
                    }
                Text(hub.text(C("七日冷静期 · 第 1 天", "7-day cooling-off period · Day 1")))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            // 16 pt over the button or the message.
            Color.clear.frame(height: CheinSpace.side - AccountMetrics.stackGap * 2)
            if phase == "cancel-error" {
                AccountBanner(
                    tone: .plain,
                    text: C("撤销没有完成", "Cancellation didn't finish"),
                    detail: C("网络异常，撤销申请没有完成", "Network error. The request wasn't canceled"),
                    actionTitle: C("重试", "Retry"),
                    busy: formBusy,
                    glyph: "exclamationmark.triangle"
                ) {
                    retryForm(to: "pending")
                }
                .padding(.bottom, AccountMetrics.hair)
            }
            Button {
                let fail: CheinCopy? = phase == "cancel-error"
                    ? C("网络异常，撤销申请没有完成", "Network error. The request wasn't canceled")
                    : nil
                deck.danger(.cancelDeletion(failOnce: fail) {
                    await self.performCancel()
                })
            } label: {
                Text(hub.text(C("撤销注销申请", "Cancel account deletion request")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(LanePressStyle())
        }
        .padding(.horizontal, DeregisterMetrics.cardSide)
        .padding(.vertical, DeregisterMetrics.cardTop)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accountRise(0)
    }

    /// Member state box (AccountStatus): tile on rings, title, one line, the white capsule.
    private func requirementStatus(
        systemImage: String, title: CheinCopy, detail: CheinCopy? = nil,
        actionTitle: CheinCopy?, action: @escaping () -> Void
    ) -> some View {
        AccountStatus(systemImage: systemImage, title: title, detail: detail, actionTitle: actionTitle, action: action)
    }

    // The ticket wallet owns a NavigationStack, so present it outside the account stack.
    private var ticketWallet: some View {
        CheinRoutedPage(id: CheinLink.to("ticket-wallet"))
            .environment(\.cheinLocalBack, { @MainActor @Sendable in showingTickets = false })
            .cheinOwnsNavigation()
    }

    private func openTickets() {
        let id = CheinLink.to("ticket-wallet")
        guard CheinRoute.canOpen(id) else { hub.go(id); return }
        hub.pulse(.selection)
        showingTickets = true
    }

    private var blocked: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.stackGap) {
            Text(hub.text(C("暂时无法注销", "Can't delete account right now")))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.destructive)
            Text(hub.text(C("请先处理以下事项：", "Fix these first:")))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                if let liveBlockers {
                    // The server names the reason, not a page: a line without an arrow. 我已处理，重新检查 checks again.
                    ForEach(liveBlockers.indices, id: \.self) { index in
                        blockedRow(title: DeregisterReason.copy(liveBlockers[index]), subtitle: nil, action: nil)
                    }
                } else if L15SettingsSource.data == nil {
                blockedRow(title: C("账户还有 ¥36.50 余额", "You still have ¥36.50 in your account"), subtitle: C("提现后再申请", "Withdraw it, then apply"), action: { hub.go(CheinLink.to("withdraw-history")) })
                blockedRow(title: C("1 张未核销的报名", "1 unredeemed sign-up"), subtitle: C("外滩夜行 · 12月12日", "Bund Night Walk · Dec 12"), action: openTickets)
                blockedRow(title: C("你仍是「外滩夜行俱乐部」主理人", "You're still the host of “Bund Night Walk Club”"), subtitle: C("先转让或解散俱乐部", "Transfer or disband the club first"), action: { hub.go(CheinLink.to("club-detail"), params: ["id": "c1"]) })
                }
            }
            // The rows start at the edge of the heading, as in the HTML; the card has the side margin.
            .padding(.top, 10)
            .padding(.bottom, CheinSpace.side)
            Button {
                guard !rechecking else { return }
                rechecking = true
            } label: {
                HStack(spacing: AccountMetrics.tight) {
                    Text(hub.text(C("我已处理，重新检查", "I fixed it, check again")))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if rechecking {
                        AccountSpinner(color: CheinColor.textPrimary, size: CheinRadius.m + 2)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(LanePressStyle())
            .disabled(rechecking)
        }
        .padding(.horizontal, DeregisterMetrics.cardSide)
        .padding(.vertical, DeregisterMetrics.cardTop)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accountRise(0)
    }

    /// `action` nil: a line that says what to do and opens nothing.
    @ViewBuilder private func blockedRow(title: CheinCopy, subtitle: CheinCopy?, action: (() -> Void)?) -> some View {
        if let action {
            Button(action: action) { blockedLine(title: title, subtitle: subtitle, opens: true) }
                .buttonStyle(AccountPressStyle())
        } else {
            blockedLine(title: title, subtitle: subtitle, opens: false)
                .accessibilityElement(children: .combine)
        }
    }

    private func blockedLine(title: CheinCopy, subtitle: CheinCopy?, opens: Bool) -> some View {
        HStack(spacing: AccountMetrics.tight) {
            VStack(alignment: .leading, spacing: 3) {
                Text(hub.text(title))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                if let subtitle {
                    Text(hub.text(subtitle))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                }
            }
            .lineSpacing(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            if opens {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, AccountMetrics.tight)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            // `.r5-dr-h`: centred hero — 30 pt person-x in the soft red, 22 pt bold line, 注销须知 › link.
            VStack(spacing: 8) {
                Image(systemName: "person.crop.circle.badge.xmark")
                    .font(.chein(.title1, weight: .semibold))
                    .foregroundStyle(CheinColor.destructive)
                    .accessibilityHidden(true)
                Text(hub.text(C("注销后无法恢复", "This cannot be undone")))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Button { hub.go(CheinLink.to("legal"), params: ["type": "deregister"]) } label: {
                    HStack(spacing: AccountMetrics.hair) {
                        Text(hub.text(C("注销须知", "What happens")))
                            .font(.chein(.subhead))
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(CheinPaper.ink2)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(LanePressStyle())
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinPaper.side)
            .accountRise(0)
            AccountSectionTitle(title: C("注销条件", "Before you delete"))
                .padding(.top, -CheinSpace.side)
                .padding(.bottom, -CheinSpace.side)
            // Live has no read for these conditions (the server checks them on submit): unticked rows to verify.
            let mark = L15SettingsSource.data == nil ? "checkmark" : "circle"
            AccountGroup(rise: 1) {
                if L15SettingsSource.data != nil {
                    // The live status returns only "no blockers", not which conditions were checked.
                    AccountRow(
                        title: C("暂未发现阻止注销的事项", "Nothing is blocking deletion right now"),
                        subtitle: C("提交前会再次核验", "Checked again before you submit"),
                        systemImage: "checkmark",
                        showsChevron: false
                    )
                } else {
                    AccountRow(title: C("账户余额已结清", "Account balance settled"), systemImage: "checkmark", tint: CheinPaper.tileGreen, action: { hub.go(CheinLink.to("withdraw-history")) })
                    AccountRow(title: C("没有进行中的订单或退款", "No orders or refunds in progress"), systemImage: "checkmark", tint: CheinPaper.tileGreen, action: { hub.go(CheinLink.to("order-list")) })
                    AccountRow(title: C("不持有商家或俱乐部身份", "No merchant or club role"), systemImage: "checkmark", tint: CheinPaper.tileGreen, action: { hub.go(CheinLink.to("my-teams")) })
                }
            }
            AccountFoot(text: C("提交后进入七日冷静期，冷静期内可以撤销", "After submitting, a 7-day cooling-off period starts. You can cancel during it"))
                .padding(.top, -CheinSpace.side)
            if phase == "verify-unavailable" {
                Text(hub.text(C("身份验证暂不可用，请重新核验注销条件。", "Identity check unavailable. Check the deletion conditions again")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, -CheinSpace.side)
            } else if wechat {
                Text(hub.text(liveApple
                    ? C("此账号未绑定手机号，提交时将通过 Apple 重新确认本人。", "This account has no linked phone number. We'll reconfirm your identity with Apple on submit.")
                    : C("此账号未绑定手机号，提交时将通过微信重新确认本人。", "This account has no linked phone number. We'll reconfirm your identity through WeChat on submit.")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, -CheinSpace.side)
            } else {
                if phase == "sms-error" {
                    AccountBanner(
                        tone: .plain,
                        text: C("验证码没有发送", "Code not sent"),
                        detail: C("网络异常，验证码没有发送", "Network error. The code wasn't sent"),
                        actionTitle: C("重试", "Retry"),
                        busy: formBusy,
                        glyph: "exclamationmark.triangle"
                    ) {
                        retryForm(to: "normal")
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, -CheinSpace.side)
                }
                // At the accessibility sizes 获取验证码 goes under the field, as on 登录密码.
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: AccountMetrics.tight))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: AccountMetrics.tight))) {
                    // Kit field (capsule, floating label, ⓧ clear) beside the 获取验证码 pill, as the prototype draws it.
                    CheinTextField(hub.text(C("短信验证码", "SMS verification code")), text: $code, keyboard: .oneTimeCode, submitLabel: .done)
                        .onChange(of: code) { _, newValue in
                            let digits = newValue.filter(\.isNumber)
                            if digits != newValue || digits.count > 6 {
                                code = String(digits.prefix(6))
                            } else if agreed && digits.count == 6 {
                                formNote = nil
                            }
                        }
                    Button(action: sendCode) {
                        HStack(spacing: AccountMetrics.hair) {
                            if sending {
                                AccountSpinner(color: CheinColor.textPrimary, size: CheinRadius.s + 2)
                            }
                            Text(codeButton)
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinFormMetrics.fieldHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.raised, in: Capsule())
                        .opacity(cooldown > 0 ? AccountMetrics.dim : 1)
                    }
                    .buttonStyle(LanePressStyle())
                    .disabled(cooldown > 0 || sending)
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, phase == "sms-error" ? 0 : DeregisterMetrics.fieldTop - CheinSpace.side)
                if let smsHint {
                    Text(hub.text(smsHint))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.success)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
            }
            if phase == "apply-error" {
                AccountBanner(
                    tone: .plain,
                    text: C("注销申请没有提交", "Deletion request not submitted"),
                    detail: C("网络异常，验证码和确认状态已保留，请重试", "Network error. Your code and confirmation are saved. Try again"),
                    actionTitle: C("重试", "Retry"),
                    busy: formBusy,
                    glyph: "exclamationmark.triangle"
                ) {
                    retryForm(to: "normal")
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    /// Audit banners: a short wait, then the page returns to the state the HTML busy-then names.
    private func retryForm(to next: String) {
        guard !formBusy else { return }
        formBusy = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AccountMetrics.busy))
            guard !Task.isCancelled, formBusy else { return }
            formBusy = false
            withAnimation(CheinMotion.pop) { phase = next }
            hub.pulse(.success)
        }
    }

    /// Every try needs its own code, so a used one and its 已发送 line go; the button says 重新获取.
    private func dropCode() {
        code = ""
        smsHint = nil
    }

    private var codeButton: String {
        if cooldown > 0 { return "\(cooldown)s" }
        return hub.text(sent ? C("重新获取", "Resend code") : C("获取验证码", "Get code"))
    }

    private func sendCode() {
        guard cooldown == 0, !sending else { return }
        if L15SettingsSource.data != nil && !agreed {
            // The live precheck runs only after 我已阅读并理解注销后果.
            formNote = hub.text(missing)
            hub.pulse(.warning)
            return
        }
        sending = true
        hub.pulse(.light)
    }
}

extension DeregisterScreen {
    fileprivate func loadLive() async {
        guard let data = L15SettingsSource.data else { return }
        guard data.isSignedIn else {
            withAnimation(CheinMotion.pop) { phase = "signed-out" }
            return
        }
        if !["blocked", "pending", "cooling-ended"].contains(phase) { phase = "loading" }
        let stage: L15SettingsDeregisterStage = await data.deregisterStatus()
        // Left while it was read: the next appearance reads again.
        guard !Task.isCancelled else { return }
        dropCode()
        apply(stage)
        // QA-572: opening the page sends nothing, so a read that broke off says so (the page's own connection line) and
        // not that an action did not finish. Every other reason stays, above all that an earlier request is unconfirmed.
        if case .failed(let message) = stage, Self.brokenOff.contains(message) { liveError = nil }
    }

    /// `compliance.failed`, the line App has for any request without an answer, in both languages.
    private static let brokenOff: Set<String> = [
        "操作未完成，请先查看状态再重试。",
        "That didn't finish. Check the status before trying again."
    ]

    /// Danger confirm for 撤销注销申请. Nil lets the done card stand in for the old toast.
    @MainActor fileprivate func performCancel() async -> CheinCopy? {
        if let data = L15SettingsSource.data {
            let stage: L15SettingsDeregisterStage = await data.deregisterCancel()
            if case .failed(let message) = stage {
                return DeregisterRefusal.copy(message) ?? L15ALive.serverCopy(message, or: C("操作未完成，请先查看状态再重试", "That didn't finish. Check the status before trying again."))
            }
            switch stage {
            case .form, .formViaWeChat:
                agreed = false
                code = ""
                sent = false
                smsHint = nil
            default:
                break
            }
            apply(stage)
            return nil
        }
        withAnimation(CheinMotion.pop) { phase = "normal" }
        return nil
    }

    fileprivate func apply(_ stage: L15SettingsDeregisterStage) {
        var next = phase
        liveError = nil
        if L15SettingsSource.data != nil { formRead = false }
        switch stage {
        case .form(let viaApple):
            liveApple = viaApple
            liveBlockers = nil
            liveExecuteAfter = nil
            next = viaApple ? "wechat" : "normal"
            formRead = true
        case .formViaWeChat:
            // st-wechat-reconfirm: the page's existing WeChat form (微信确认并申请注销).
            liveApple = false
            liveBlockers = nil
            liveExecuteAfter = nil
            next = "wechat"
            formRead = true
        case .blocked(let reasons):
            liveBlockers = reasons
            next = "blocked"
        case .pending(let executeAfter, let ended):
            liveExecuteAfter = executeAfter
            next = ended ? "cooling-ended" : "pending"
        case .completed:
            next = "completed"
        case .signInAgain, .signedOut:
            next = "signed-out"
        case .noPermission:
            next = "no-permission"
        case .verificationUnavailable:
            // st-account-delete: no offered method works on this phone. Say where the account can be deleted instead.
            liveError = hub.text(C("本机无法完成此账号的身份验证。请在微信小程序中申请注销，或联系客服。", "This phone can’t verify this account. Request deletion in the WeChat mini-program, or contact support."))
            next = "error"
        case .failed(let message):
            liveError = hub.text(DeregisterRefusal.copy(message) ?? L15ALive.serverCopy(message, or: C("注销条件没有核验成功，请重试", "Couldn't check deletion conditions. Try again.")))
            next = "error"
        }
        withAnimation(CheinMotion.pop) { phase = next }
    }
}

/// The reasons why an account cannot be deleted yet: the server's fixed Chinese sentences
/// (`AccountDeregistrationServiceImpl.collectBlockers`), with their English for the English page.
enum DeregisterReason {
    static let english: [String: String] = [
        "账户余额未处理": "Your account still has a balance",
        "存在处理中的提现，请等到账后再申请注销": "A withdrawal is in progress. Apply again once it has arrived",
        "存在待审核的银行提现，请等到账后再申请注销": "A bank withdrawal is waiting for review. Apply again once it has arrived",
        "持有商家身份，请先处理商家业务": "You hold a merchant role. Close the merchant business first",
        "持有俱乐部身份，请先处理俱乐部业务": "You hold a club role. Close the club business first",
        "存在处理中的退款，请等到账后再申请注销": "A refund is in progress. Apply again once it has arrived",
        "存在待支付或退款处理中的通行证订单，请完成后再申请注销": "A pass order is unpaid or being refunded. Finish it first",
        "存在进行中订单或退款": "An order or refund is in progress",
        "存在待支付或未核销的有效报名": "A sign-up is unpaid or unredeemed",
        "账号已并入另一个仍在使用的账号": "This account was merged into another account in use",
        "账号不存在或已注销": "This account doesn't exist or was already deleted"
    ]

    /// A sentence that is not in the list stays as sent: the reason is never left out.
    static func copy(_ reason: String) -> CheinCopy {
        C(reason, english[reason] ?? reason)
    }
}

/// Why the server refused the request or its cancellation (`ApiAccountDeregistrationController`,
/// `AccountDeregistrationServiceImpl.cancel`, `ApiComplianceController`): its fixed Chinese sentence, with its English.
/// Any other message keeps the page's own line.
enum DeregisterRefusal {
    static let english: [String: String] = [
        "验证码输入有误": "Incorrect or expired code",
        "请先同意账号注销须知": "Agree to the account deletion notice first",
        "协议版本不受支持，请更新后重新阅读": "The notice has changed. Update the app and read it again",
        "该确认方式不适用于当前账号，请重新进入注销页": "This account can't be confirmed this way. Open this page again",
        "账号不存在": "This account doesn't exist",
        "当前没有可撤销的注销申请": "There is no deletion request to cancel",
        "注销申请状态已变化，请刷新后重试": "The request has changed. Refresh and try again"
    ]

    static func copy(_ message: String) -> CheinCopy? {
        english[message].map { C(message, $0) }
    }
}
