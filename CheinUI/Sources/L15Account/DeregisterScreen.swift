import CheinRoute
import CheinDesign
import SwiftUI

struct DeregisterScreen: View {
    @EnvironmentObject private var hub: AccountHub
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

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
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

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
                .padding(.vertical, (CheinHit.minimum - CheinSpace.rowHeight) / 2)
            ScrollView {
                AccountLargeTitle(title: C("账号注销", "Account deletion"))
                    .padding(.bottom, -CheinRadius.xs)
                content
            }
            if showsConfirm {
                if phase == "submitting" {
                    AccountSpinner(color: CheinColor.destructive, size: CheinRadius.m + 2)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.sealInk.opacity(0.16), in: Capsule())
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, AccountMetrics.tight)
                } else {
                    VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                        Button {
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
                                hub.pulse(.warning)
                            }
                        } label: {
                            Text(hub.text(wechat ? (liveApple ? C("通过 Apple 确认并申请注销", "Confirm with Apple and request account deletion") : C("微信确认并申请注销", "Confirm with WeChat and request account deletion")) : C("确认申请注销", "Confirm account deletion request")))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.destructive)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                                .padding(.horizontal, CheinSpace.side)
                                // proto .btn.danger: rgba(255,69,58,.16) fill, #FF6961 label, 52 pt.
                                .background(CheinColor.sealInk.opacity(0.16), in: Capsule())
                                .opacity(complete ? 1 : AccountMetrics.dim)
                        }
                        .buttonStyle(LanePressStyle())
                        .disabled(phase == "verify-unavailable")
                        if let formNote {
                            Text(formNote)
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, AccountMetrics.tight)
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
            if phase == "submitting" { phase = formPhase }
            sending = false
            formBusy = false
            retrying = false
            refreshing = false
            rechecking = false
        }
        .task {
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
                    smsHint = hint.map { C($0, $0) } ?? C("验证码已发送至绑定的手机号", "Verification code sent to your linked phone")
                    cooldown = 60
                    hub.pulse(.success)
                case .noPhone:
                    formNote = hub.text(C("此账号未绑定手机号，请先绑定手机号", "This account has no linked phone number. Link one first"))
                    hub.pulse(.warning)
                case .moved(let stage):
                    apply(stage)
                case .failed(let message):
                    formNote = message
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
                    formNote = message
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

    private var showsConfirm: Bool {
        ["normal", "wechat", "submitting", "sms-error", "apply-error", "verify-unavailable"].contains(phase)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "loading":
            VStack(spacing: CheinSpace.side) {
                AccountSpinner(color: CheinColor.textSecondary, size: CheinSpace.titleToContent + 4, line: AccountMetrics.thumb)
                Text(hub.text(C("正在核验注销条件", "Checking deletion conditions")))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            .padding(.vertical, CheinSpace.side * 2)
            .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
            .padding(.horizontal, CheinSpace.side)
        case "error":
            VStack(spacing: CheinSpace.side) {
                requirementStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("注销条件核验失败", "Deletion condition check failed"),
                    detail: liveError.map { C($0, $0) } ?? C("网络异常，注销条件没有核验成功", "Network error, couldn't check deletion conditions"),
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
                actionTitle: nil
            ) {}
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
                ? C("冷静期已结束，账号将在随后的凌晨批次中完成注销；完成前仍可撤销。", "The cooling-off period has ended. Your account will be deleted in an upcoming early-morning batch. You can still cancel before then.")
                : C("账号功能已暂停，冷静期结束前可撤销申请", "Account features paused. You can withdraw the request before the cooling-off period ends")))
                .font(.chein(.subhead))
                .lineSpacing(AccountMetrics.stackGap + 3)
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            // proto .member-kv: 9 pt rows under a .5 pt --line, tabular semibold value.
            HStack {
                Text(hub.text(ended ? C("冷静期结束时间", "Cooling-off period ends") : C("预计执行时间", "Estimated run time")))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: AccountMetrics.tight)
                Text(liveExecuteAfter ?? (L15SettingsSource.data != nil ? "—" : ended ? "2026-12-11 00:00" : "2026-12-18 03:00"))
                    .font(.chein(.subhead, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .padding(.vertical, AccountMetrics.hair + 1)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(CheinColor.textPrimary.opacity(AccountMetrics.ruleAlpha * 1.5))
                    .frame(height: AccountMetrics.rule / 2)
            }
            .padding(.top, AccountMetrics.hair)
            if !ended && liveExecuteAfter == nil {
                Capsule()
                    .fill(CheinColor.secondaryFill)
                    .frame(height: AccountMetrics.hair)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(CheinColor.success)
                            .frame(maxWidth: .infinity)
                            .scaleEffect(x: max(meter, 0.001), anchor: .leading)
                    }
                    .onAppear {
                        withAnimation(CheinMotion.sheet.delay(0.2)) { meter = 1.0 / 7.0 }
                    }
                Text(hub.text(C("七日冷静期 · 第 1 天", "7-day cooling-off period · Day 1")))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            Color.clear.frame(height: CheinSpace.side - AccountMetrics.stackGap)
            if phase == "cancel-error" {
                AccountBanner(
                    tone: .failure,
                    text: C("撤销没有完成", "Withdrawal didn't finish"),
                    detail: C("网络异常，撤销申请没有完成", "Network error, the withdrawal didn't finish"),
                    actionTitle: C("重试", "Retry"),
                    busy: formBusy
                ) {
                    retryForm(to: "pending")
                }
                .padding(.horizontal, -CheinSpace.side)
            }
            Button {
                let fail: CheinCopy? = phase == "cancel-error"
                    ? C("网络异常，撤销申请没有完成", "Network error, the withdrawal didn't finish")
                    : nil
                deck.danger(.cancelDeletion(failOnce: fail) {
                    await self.performCancel()
                })
            } label: {
                Text(hub.text(C("撤销注销申请", "Cancel account deletion request")))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(LanePressStyle())
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accountRise(0)
    }

    private func requirementStatus(
        systemImage: String, title: CheinCopy, detail: CheinCopy? = nil,
        actionTitle: CheinCopy?, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.chein(.title2, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 56, height: 56)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            Text(hub.text(title))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let detail {
                Text(hub.text(detail))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let actionTitle {
                Button {
                    hub.pulse(.medium)
                    action()
                } label: {
                    Text(hub.text(actionTitle))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 22)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(LanePressStyle())
                .padding(.top, 10)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 22)
        .padding(.vertical, CheinSpace.side * 2)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.secondaryFill, lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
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
                    ForEach(liveBlockers.indices, id: \.self) { index in
                        blockedRow(title: C(liveBlockers[index], liveBlockers[index]), subtitle: nil, action: {
                            guard !rechecking else { return }
                            rechecking = true
                        })
                    }
                } else if L15SettingsSource.data == nil {
                blockedRow(title: C("账户还有 ¥36.50 余额", "You still have ¥36.50 in your account"), subtitle: C("提现后再申请", "Request after withdrawal"), action: { hub.go(CheinLink.to("withdraw-history")) })
                blockedRow(title: C("1 张未核销的报名", "1 unredeemed sign-up"), subtitle: C("外滩夜行 · 12月12日", "Bund Night Walk · Dec 12"), action: openTickets)
                blockedRow(title: C("你仍是「外滩夜行俱乐部」主理人", "You're still the manager of “Bund Night Walk Club”"), subtitle: C("先转让或解散俱乐部", "Transfer or disband the club first"), action: { hub.go(CheinLink.to("club-detail"), params: ["id": "c1"]) })
                }
            }
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.s + 2)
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
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.side + 2)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accountRise(0)
    }

    private func blockedRow(title: CheinCopy, subtitle: CheinCopy?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AccountMetrics.tight) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(hub.text(title))
                        .font(.chein(.body, weight: .semibold))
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
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(AccountPressStyle())
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                Text(hub.text(C("注销后账号无法恢复；公开内容将匿名化，依法需要留存的交易记录将停止用于其他目的。", "After deletion, the account can't be recovered. Public content will be anonymized, and transaction records that must be kept by law will no longer be used for other purposes.")))
                    .font(.chein(.subhead))
                    .lineSpacing(5)
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button { hub.go(CheinLink.to("legal"), params: ["type": "deregister"]) } label: {
                    Text(hub.text(C("查看《账号注销须知》", "View “Account Deletion Notice”")))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinColor.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(LanePressStyle())
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
            .accountRise(0)
            // Live has no read for these conditions (the server checks them on submit): unticked rows to verify.
            let mark = L15SettingsSource.data == nil ? "checkmark" : "circle"
            AccountGroup(rise: 1) {
                if L15SettingsSource.data != nil {
                    // The live status returns only "no blockers", not which conditions were checked.
                    AccountRow(
                        title: C("暂未发现阻止注销的事项", "Nothing is blocking deletion right now"),
                        subtitle: C("提交前会再次核验", "Checked again before you submit"),
                        systemImage: "checkmark",
                        showsChevron: false,
                        action: {}
                    )
                } else {
                    AccountRow(title: C("账户余额已结清", "Account balance settled"), systemImage: "checkmark", action: { hub.go(CheinLink.to("withdraw-history")) })
                    AccountRow(title: C("没有进行中的订单或退款", "No orders or refunds in progress"), systemImage: "checkmark", action: { hub.go(CheinLink.to("order-list")) })
                    AccountRow(title: C("不持有商家或俱乐部身份", "Does not hold a merchant or club identity"), systemImage: "checkmark", action: { hub.go(CheinLink.to("my-teams")) })
                }
            }
            AccountFoot(text: C("提交后进入七日冷静期，冷静期内可以撤销", "After submitting, a 7-day cooling-off period starts. You can cancel during it"))
            Button {
                withAnimation(CheinMotion.pop) { agreed.toggle() }
                if agreed { formNote = nil }
                hub.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: AccountMetrics.tight) {
                    AccountCheckRing(on: agreed)
                    Text(hub.text(C("我已阅读并理解注销后果", "I have read and understand the consequences of deleting my account")))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(LanePressStyle())
            .accessibilityAddTraits(.isToggle)
            .accessibilityValue(Text(hub.text(agreed ? C("已勾选", "Checked") : C("未勾选", "Not checked"))))
            .padding(.horizontal, CheinSpace.side)
            if phase == "verify-unavailable" {
                Text(hub.text(C("身份验证暂不可用，请重新核验注销条件。", "Identity check is unavailable, please re-check the deletion conditions.")))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
            } else if wechat {
                Text(hub.text(liveApple
                    ? C("此账号未绑定手机号，提交时将通过 Apple 重新确认本人。", "This account has no linked phone number. We'll reconfirm your identity with Apple on submit.")
                    : C("此账号未绑定手机号，提交时将通过微信重新确认本人。", "This account has no linked phone number. We'll reconfirm your identity through WeChat on submit.")))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CheinSpace.side)
            } else {
                if phase == "sms-error" {
                    AccountBanner(
                        tone: .failure,
                        text: C("验证码没有发送", "Code not sent"),
                        detail: C("网络异常，验证码没有发送", "Network error, the code wasn't sent"),
                        actionTitle: C("重试", "Retry"),
                        busy: formBusy
                    ) {
                        retryForm(to: "normal")
                    }
                }
                HStack(spacing: AccountMetrics.tight) {
                    TextField(hub.text(C("短信验证码", "SMS verification code")), text: $code)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(hub.text(C("短信验证码", "SMS verification code"))))
                        // proto .member-in: 50 pt, 12 pt corners, 7 % white fill, 14 pt inset.
                        .frame(minHeight: CheinSpace.cta - 2)
                        .padding(.horizontal, CheinRadius.s + 2)
                        .background(CheinColor.textPrimary.opacity(0.07), in: CheinRadius.continuous(CheinRadius.s))
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        #endif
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
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinSpace.cta - 2)
                        .padding(.horizontal, CheinRadius.s + 2)
                        .background(CheinColor.secondaryFill, in: Capsule())
                        .opacity(cooldown > 0 ? AccountMetrics.dim : 1)
                    }
                    .buttonStyle(LanePressStyle())
                    .disabled(cooldown > 0 || sending)
                }
                .padding(.horizontal, CheinSpace.side)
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
                    tone: .failure,
                    text: C("注销申请没有提交", "Deletion request not submitted"),
                    detail: C("网络异常，验证码和确认状态已保留，请重试", "Network error; your code and confirmation are kept, please retry"),
                    actionTitle: C("重试", "Retry"),
                    busy: formBusy
                ) {
                    retryForm(to: "normal")
                }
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

    private var codeButton: String {
        if cooldown > 0 { return "\(cooldown)s" }
        return hub.text(sent ? C("重新获取", "Fetch again") : C("获取验证码", "Get verification code"))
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
        apply(stage)
    }

    /// Danger confirm for 撤销注销申请. Nil lets the done card stand in for the old toast.
    @MainActor fileprivate func performCancel() async -> CheinCopy? {
        if let data = L15SettingsSource.data {
            let stage: L15SettingsDeregisterStage = await data.deregisterCancel()
            if case .failed(let message) = stage {
                return C(message, message)
            }
            if case .form = stage {
                agreed = false
                code = ""
                sent = false
                smsHint = nil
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
        switch stage {
        case .form(let viaApple):
            liveApple = viaApple
            liveBlockers = nil
            liveExecuteAfter = nil
            next = viaApple ? "wechat" : "normal"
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
            liveError = hub.text(C("当前设备暂不支持该账号的身份验证方式，请稍后重试", "This device can’t complete this account’s verification method yet. Try again later"))
            next = "error"
        case .failed(let message):
            liveError = message
            next = "error"
        }
        withAnimation(CheinMotion.pop) { phase = next }
    }
}
