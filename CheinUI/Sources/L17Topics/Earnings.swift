import SwiftUI
import CheinDesign

// MARK: - earnings (账户收益)

struct L17Earnings: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var empty: Bool { session.pageState == "empty" }

    /// `BAL` in projects.js. L17Data keeps it as display text.
    private var balance: Double {
        Double(L17Data.balance.replacingOccurrences(of: ",", with: "")) ?? 0
    }

    var body: some View {
        L17Screen(title: L17Copy("账户收益", "Account earnings")) {
            switch session.pageState {
            case "loading":
                loading
            case "error":
                L17ErrorState(title: L17Copy("收益加载失败", "Couldn't load earnings")) { session.pageState = "normal" }
            case "signed-out":
                L17SignedOut(title: L17Copy("登录后查看账户收益", "Log in to view account earnings")) { session.go("login") }
            default:
                content
            }
        }
    }

    // Hero skeleton (label, amount, four round actions) above the list skeleton, with the `.sk` sweep.
    private var loading: some View {
        VStack(spacing: 0) {
            VStack(spacing: L17Metric.stack) {
                CheinColor.secondaryFill
                    .frame(width: L17Metric.cover + CheinSpace.titleToContent, height: L17Metric.stack)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                CheinColor.secondaryFill
                    .frame(width: L17Metric.hero - CheinSpace.titleToContent, height: CheinSpace.cta)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                HStack(spacing: CheinSpace.sectionTop) {
                    ForEach(0..<4, id: \.self) { _ in
                        CheinColor.secondaryFill
                            .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                            .clipShape(Circle())
                    }
                }
                .padding(.top, L17Metric.block)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, CheinSpace.sectionTop)
            L17Skeleton()
        }
        .l17EarnShimmer()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private var content: some View {
        VStack(spacing: 0) {
            hero
            if empty {
                L17EmptyState(symbol: "dollarsign.circle", title: L17Copy("还没有收益", "No earnings yet"), actionTitle: L17Copy("去发布路线", "Publish route")) { session.go("publish") }
            } else {
                month
                assets
            }
        }
        .padding(.bottom, CheinSpace.sectionTop)
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "earn-club": session.go("club-settlement", params: ["mine": "1"])
            case "earn-receiver": session.show(.receiver)
            case "earn-history": session.go("withdraw-history")
            case "earn-invite": session.go("invite")
            default: break
            }
        }
        .onChange(of: session.dialogTick) { _, _ in
            switch session.dialogPick {
            case "unlink-payee":
                session.report(L17Copy("已解除绑定", "Unlinked"))
            case "earn-got-it", "pending-ok":
                session.report(L17Copy("知道了", "Got it"))
            default:
                break
            }
        }
    }

    // `.topic-template-er-hero`: centred label, 51 pt tabular amount that counts up, four round actions.
    private var hero: some View {
        VStack(spacing: 0) {
            L17Text(L17Copy("账户收益（元）", "Account earnings (CNY)"), style: .footnote, weight: .medium, color: CheinColor.textTertiary, alignment: .center)
            L17EarnCountUp(target: empty ? 0 : balance, animated: session.pageState == "normal")
                .padding(.top, L17Metric.tight)
            HStack(alignment: .top, spacing: CheinSpace.titleToContent) {
                action("arrow.right", L17Copy("提现", "Withdraw"), primary: true) {
                    if empty {
                        session.ask(L17Dialog(
                            title: L17Copy("联系平台客服提现", "Contact platform support to withdraw"),
                            message: L17Copy("还没有可提现的收益。请在小程序客服会话里确认金额。平台不直接打款。", "No withdrawable earnings yet. Confirm the amount in the mini program's support chat. The platform doesn't send payouts directly."),
                            confirmTitle: L17Copy("知道了", "Got it"),
                            cancelTitle: nil,
                            confirmID: "earn-got-it"
                        ))
                    } else {
                        session.show(.withdraw)
                    }
                }
                action("list.bullet", L17Copy("明细", "Details"), primary: false) { session.go("income-detail") }
                action("chart.bar", L17Copy("分析", "Analytics"), primary: false) { session.go("earnings-analysis") }
                action("ellipsis", L17Copy("更多", "More"), primary: false) {
                    session.show(.menu(L17Menu(id: "earn-more", title: nil, items: [
                        L17MenuItem(id: "earn-club", title: L17Copy("本人俱乐部结算", "Your club settlement")),
                        L17MenuItem(id: "earn-receiver", title: L17Copy("个人收款", "Personal payments")),
                        L17MenuItem(id: "earn-history", title: L17Copy("提现记录", "Withdrawal history")),
                        L17MenuItem(id: "earn-invite", title: L17Copy("邀请记录", "Invite history"))
                    ])))
                }
            }
            .padding(.top, L17Metric.block)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, CheinSpace.sectionTop)
    }

    private func action(_ symbol: String, _ title: CheinCopy, primary: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: L17Metric.tight) {
                L17Icon(name: symbol, style: .title3, color: primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    // `.pri svg{rotate(-45deg)}`: the withdraw arrow points up-right.
                    .rotationEffect(primary ? .degrees(-45) : .zero)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                L17Text(title, style: .caption, weight: .medium, alignment: .center)
            }
            .frame(minWidth: CheinSpace.fieldHeight, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17EarnCirclePress())
        .accessibilityLabel(Text(title.text(lang)))
    }

    private struct MonthRow: Identifiable {
        let id: String
        let symbol: String
        let title: CheinCopy
        let tag: CheinCopy
        let date: CheinCopy
        let value: String
        let club: Bool
    }

    private var monthRows: [MonthRow] {
        var rows = L17Data.income.filter(\.income).prefix(4).map { row in
            MonthRow(id: row.id, symbol: icon(row.event), title: row.title, tag: tag(row.event), date: row.date, value: "+\(row.amount)", club: false)
        }
        rows.append(MonthRow(id: "club-20481", symbol: "person.2", title: L17Copy("核销 #20481", "Redeem #20481"), tag: L17Copy("俱乐部计酬 · 待结清", "Club pay · Pending settlement"), date: L17Copy("12月3日", "Dec 3"), value: "+18.00", club: true))
        return rows
    }

    private var month: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                L17Text(L17Copy("本月收入明细", "This month's income details"), style: .title3, weight: .bold)
                Spacer(minLength: L17Metric.tight)
                Button(action: { session.go("income-detail") }) {
                    HStack(spacing: CheinRadius.xs / 4) {
                        L17Text(L17Copy("12月 全部", "Dec, all"), style: .footnote, color: CheinColor.textTertiary)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("查看全部收益明细", "View all earnings details").text(lang)))
            }
            VStack(spacing: 0) {
                let rows = monthRows
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { L17EarnHairline() }
                    Button(action: {
                        if item.club {
                            session.go("club-settlement", params: ["mine": "1"])
                        } else {
                            session.go("income-detail", params: ["id": item.id])
                        }
                    }) {
                        row(symbol: item.symbol, title: item.title, tag: item.tag, date: item.date, value: item.value)
                    }
                    .buttonStyle(L17EarnRowPress())
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.bottom, L17Metric.block)
    }

    private func row(symbol: String, title: CheinCopy, tag: CheinCopy, date: CheinCopy, value: String) -> some View {
        HStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .subhead)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L17Text(title, style: .body, weight: .medium)
                HStack(spacing: L17Metric.tight) {
                    L17Text(tag, style: .caption, color: CheinColor.textSecondary)
                        .padding(.horizontal, L17Metric.tight)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    L17Text(date, style: .caption, color: CheinColor.textTertiary)
                }
            }
            Spacer(minLength: L17Metric.tight)
            L17Text(L17Copy(value, value), style: .body, weight: .semibold, color: CheinColor.success)
                .monospacedDigit()
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private var assets: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(L17Copy("我的资产", "My assets"), style: .title3, weight: .bold)
            VStack(spacing: 0) {
                Button(action: { session.show(.withdraw) }) {
                    asset(L17Copy("可提现", "Withdrawable"), L17Data.money(L17Data.withdrawable), "dollarsign.circle")
                }
                .buttonStyle(L17EarnRowPress())
                L17EarnHairline()
                Button(action: {
                    session.ask(L17Dialog(
                        title: L17Copy("待结算", "Awaiting settlement"),
                        message: L17Copy("活动未结束和客诉期内的收入会先放在这里，结束后自动转为可提现。", "Income from events not yet ended or still in the complaint period is held here, then becomes withdrawable automatically after."),
                        confirmTitle: L17Copy("知道了", "Got it"),
                        cancelTitle: nil,
                        confirmID: "pending-ok"
                    ))
                }) {
                    asset(L17Copy("待结算", "Awaiting settlement"), "200.00", "clock")
                }
                .buttonStyle(L17EarnRowPress())
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.vertical, CheinRadius.xs / 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func asset(_ title: CheinCopy, _ value: String, _ symbol: String) -> some View {
        HStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .subhead)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            L17Text(title, style: .body, weight: .medium)
            Spacer(minLength: L17Metric.tight)
            L17Text(L17Copy(value, value), style: .body, weight: .semibold)
                .monospacedDigit()
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private func icon(_ event: Int) -> String {
        switch event {
        case 1: return "point.topleft.down.to.point.bottomright.curvepath"
        case 2: return "flag"
        case 5: return "gift"
        default: return "dollarsign.circle"
        }
    }

    private func tag(_ event: Int) -> CheinCopy {
        switch event {
        case 1: return L17Copy("主题售卖", "Theme sales")
        case 2: return L17Copy("活动分润", "Event revenue share")
        case 5: return L17Copy("邀请奖励", "Invite rewards")
        default: return L17Copy("其他", "Other")
        }
    }
}

// MARK: - withdraw sheet

struct L17WithdrawSheet: View {
    @Binding var session: L17Session
    @State private var amount = ""
    @State private var busy = false
    @State private var done: Double?
    @FocusState private var focused: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var value: Double? { Double(amount) }

    /// `wdCheck` in projects.js, in the same order.
    private var problem: CheinCopy? {
        guard !amount.isEmpty else { return nil }
        guard let value, value > 0 else { return L17Copy("请输入正确的金额", "Enter a valid amount") }
        if value > L17Data.withdrawable { return L17Copy("超出可提现金额", "Exceeds withdrawable amount") }
        if value < 1 { return L17Copy("单笔最少 1 元", "Minimum 1 per payment") }
        return nil
    }

    private var ready: Bool { problem == nil && !amount.isEmpty }

    private var missing: CheinCopy {
        problem ?? L17Copy("请输入提现金额", "Enter an amount to withdraw")
    }

    private var available: CheinCopy {
        L17Copy("可提现 ¥\(L17Data.money(L17Data.withdrawable))", "Withdrawable ¥\(L17Data.money(L17Data.withdrawable))")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("提现", "Withdraw"), isComplete: ready && done == nil && !busy, missing: missing, onConfirm: submit) {
                session.presented = nil
            }
            if let done {
                result(done)
                    .transition(.l17EarnInsert)
            } else {
                form
                    .transition(.opacity)
            }
        }
        .padding(L17Metric.inset)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(spacing: L17Metric.tight) {
                L17Text(L17Copy("¥", "¥"), style: .title1, weight: .bold)
                amountField
            }
            .padding(.horizontal, L17Metric.inset)
            .frame(minHeight: CheinSpace.fieldHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            HStack(alignment: .center) {
                L17Text(problem ?? available, style: .caption, color: problem == nil ? CheinColor.textTertiary : CheinColor.destructive)
                    .animation(reduceMotion ? nil : CheinMotion.glass, value: problem)
                Spacer(minLength: L17Metric.tight)
                Button(action: {
                    amount = L17Data.plain(L17Data.withdrawable)
                    focused = false
                }) {
                    L17Text(L17Copy("全部提现", "Withdraw all"), style: .caption, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(.horizontal, CheinRadius.xs / 2)
            L17Banner(symbol: "info.circle", text: L17Copy("请在小程序客服会话里确认金额。平台不直接打款。", "Confirm the amount in the mini program's support chat. The platform doesn't send payouts directly."))
            VStack(spacing: L17Metric.tight) {
                L17EarnPill(
                    title: L17Copy("提交提现申请", "Submit withdrawal request"),
                    isComplete: ready,
                    busy: busy,
                    reason: amount.isEmpty ? L17Copy("请输入提现金额", "Enter an amount to withdraw") : nil
                ) {
                    if ready { submit() } else { session.report(missing) }
                }
                CheinButton(L17Copy("提现记录", "Withdrawal history").text(lang), kind: .secondary) {
                    session.go("withdraw-history")
                    session.presented = nil
                }
            }
            .padding(.top, L17Metric.tight)
        }
    }

    @ViewBuilder
    private var amountField: some View {
        #if os(iOS)
        TextField(L17Copy("0.00", "0.00").text(lang), text: $amount)
            .font(.chein(.title1, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textPrimary)
            .keyboardType(.decimalPad)
            .focused($focused)
            .disabled(busy)
            .accessibilityLabel(Text(L17Copy("提现金额", "Withdrawal amount").text(lang)))
        #else
        TextField(L17Copy("0.00", "0.00").text(lang), text: $amount)
            .font(.chein(.title1, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(CheinColor.textPrimary)
            .focused($focused)
            .disabled(busy)
            .accessibilityLabel(Text(L17Copy("提现金额", "Withdrawal amount").text(lang)))
        #endif
    }

    private func result(_ done: Double) -> some View {
        VStack(spacing: L17Metric.stack) {
            L17Icon(name: "checkmark", style: .title1, color: CheinColor.success)
                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                .background(CheinColor.success.opacity(0.18), in: Circle())
            L17Text(L17Copy("提现申请已提交", "Withdrawal request submitted"), style: .title3, weight: .semibold, alignment: .center)
            L17Text(L17Copy("¥\(L17Data.money(done)) · 请在小程序客服会话里确认金额。平台不直接打款。", "¥\(L17Data.money(done)) · Confirm the amount in the mini program's support chat. The platform doesn't send payouts directly."), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            VStack(spacing: L17Metric.tight) {
                CheinButton(L17Copy("查看提现记录", "View withdrawal history").text(lang)) {
                    session.go("withdraw-history")
                    session.presented = nil
                }
                CheinButton(L17Copy("完成", "Done").text(lang), kind: .secondary) { session.presented = nil }
            }
            .padding(.top, L17Metric.stack)
        }
        .frame(maxWidth: .infinity)
    }

    /// The prototype marks the button busy for 900 ms, then swaps the sheet to the result and toasts.
    private func submit() {
        guard ready, let value, !busy else {
            if !busy { session.report(missing) }
            return
        }
        focused = false
        busy = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(L17EarnPace.submit))
            busy = false
            if reduceMotion {
                done = value
            } else {
                withAnimation(CheinMotion.pop) { done = value }
            }
            session.report(L17Copy("提现申请已提交", "Withdrawal request submitted"))
        }
    }
}

// MARK: - receiver sheet (个人收款)

struct L17ReceiverSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @State private var unlinkTaps = 0

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("个人收款", "Personal payments"), onClose: { session.presented = nil })
            VStack(spacing: 0) {
                Button(action: { session.report(L17Copy("收款人与实名一致", "Payee matches verified name")) }) {
                    labeled(L17Copy("收款人", "Payee"), L17Copy("探索者", "Explorer"), "person")
                }
                .buttonStyle(L17EarnRowPress())
                L17EarnHairline(leading: CheinHit.minimum + L17Metric.stack)
                Button(action: { session.report(L17Copy("目前只支持微信零钱", "Only WeChat balance is supported for now")) }) {
                    labeled(L17Copy("收款方式", "Payout method"), L17Copy("微信零钱", "WeChat balance"), "bag")
                }
                .buttonStyle(L17EarnRowPress())
            }
            .padding(.horizontal, L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            Button(action: {
                unlinkTaps += 1
                session.ask(L17Dialog(
                    title: L17Copy("解除个人收款？", "Unlink personal payouts?"),
                    message: L17Copy("解除后新的俱乐部收入会暂停，重新绑定后继续", "New club income will pause after unlinking. It resumes once you link again."),
                    confirmTitle: L17Copy("解除绑定", "Unlink"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "unlink-payee"
                ))
            }) {
                L17Text(L17Copy("解除绑定", "Unlink"), style: .body, weight: .semibold, color: CheinColor.destructive, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(L17PressStyle())
            .cheinHaptic(.warning, trigger: unlinkTaps)
            .padding(.top, L17Metric.tight)
        }
        .padding(L17Metric.inset)
    }

    private func labeled(_ title: CheinCopy, _ value: CheinCopy, _ symbol: String) -> some View {
        HStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .subhead)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            L17Text(title, style: .body)
            Spacer(minLength: L17Metric.tight)
            L17Text(value, style: .body, color: CheinColor.textSecondary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - income-detail (收益明细)

struct L17IncomeDetail: View {
    @Binding var session: L17Session
    @State private var segment = 0
    @State private var filter = 0
    @State private var loadingMore = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: Binding<L17Session>) {
        _session = session
        let state = session.wrappedValue.pageState
        let hinted = L17Handoff.incomeFilter
        L17Handoff.incomeFilter = nil
        let filter = state == "brand" ? 2 : state == "capsule-empty" ? 1 : (hinted ?? 0)
        _filter = State(initialValue: filter)
    }

    private var filters: [CheinCopy] {
        [L17Copy("全部", "All"), L17Copy("创作收益", "Creator earnings"), L17Copy("品牌收益", "Brand earnings"), L17Copy("主办分润", "Host revenue share")]
    }

    var body: some View {
        L17Screen(title: L17Copy("收益明细", "Earnings details")) {
            VStack(alignment: .leading, spacing: 0) {
                L17EarnSegment(titles: [L17Copy("收益", "Earnings"), L17Copy("分佣", "Commission")], selection: $segment)
                    .padding(.horizontal, L17Metric.inset)
                if session.pageState == "error" {
                    filterBar
                    L17ErrorState(title: L17Copy("收益明细加载失败", "Couldn't load earnings details")) { session.pageState = "normal" }
                } else if segment == 1 {
                    commission
                        .padding(.top, L17Metric.stack)
                        .transition(.opacity)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        filterBar
                        rows
                    }
                    .transition(.opacity)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "income-ok" {
                session.report(L17Copy("好", "OK"))
            } else if session.dialogPick == "income-support" {
                session.report(L17Copy("知道了", "Got it"))
            }
        }
    }

    private var filterBar: some View {
        L17EarnSegment(titles: filters, selection: $filter, style: .footnote)
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.stack)
            .padding(.bottom, CheinRadius.xs / 2)
    }

    private var emptyTitle: CheinCopy {
        switch filter {
        case 1: return L17Copy("创作收益还没有收益", "No creator earnings yet")
        case 2: return L17Copy("品牌收益还没有收益", "No brand earnings yet")
        case 3: return L17Copy("主办分润还没有收益", "No host revenue share yet")
        default: return L17Copy("还没有收益记录", "No earnings records yet")
        }
    }

    @ViewBuilder
    private var rows: some View {
        let list = filtered
        if filter == 3 {
            if session.pageState == "empty" {
                L17EmptyState(symbol: "tray", title: L17Copy("还没有合作结算", "No partner settlements yet"))
            } else {
                profit
            }
        } else if list.isEmpty || (session.pageState == "capsule-empty" && filter == 0) {
            L17EmptyState(symbol: "tray", title: emptyTitle)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, row in
                    item(row, divider: index < list.count - 1)
                        .transition(.l17EarnInsert)
                }
                footer
                    .padding(.top, L17Metric.stack)
            }
            .padding(.top, CheinRadius.xs / 2)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if filter == 0 && !session.incomeLoadedMore && session.pageState != "empty" {
            L17EarnPill(title: L17Copy("加载更多", "Load more"), kind: .secondary, busy: loadingMore, compact: true) {
                loadMore()
            }
            .frame(maxWidth: .infinity)
        } else if filter == 0 && session.incomeLoadedMore {
            L17Text(L17Copy("没有更多了", "No more"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .transition(.opacity)
        }
    }

    /// Busy for 800 ms, then the next page slides in (`.topic-template-insert`) and the button becomes 没有更多了.
    private func loadMore() {
        guard !loadingMore else { return }
        loadingMore = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(L17EarnPace.loadMore))
            loadingMore = false
            if reduceMotion {
                session.incomeLoadedMore = true
            } else {
                withAnimation(CheinMotion.pop) { session.incomeLoadedMore = true }
            }
        }
    }

    private func item(_ row: L17Income, divider: Bool) -> some View {
        Button(action: {
            session.ask(L17Dialog(
                title: row.title,
                message: L17Copy("\(row.date.zh) · \(row.income ? "收入" : "支出") \(row.income ? "+" : "−")¥\(row.amount)", "\(row.date.en) · \(row.income ? "Income" : "Expenses") \(row.income ? "+" : "−")¥\(row.amount)"),
                confirmTitle: L17Copy("好", "OK"),
                cancelTitle: nil,
                confirmID: "income-ok"
            ))
        }) {
            HStack(spacing: L17Metric.stack) {
                L17Text(badge(row), style: .subhead, weight: .bold, color: row.event == 1 ? CheinColor.success : CheinColor.accent, alignment: .center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background((row.event == 1 ? CheinColor.success : CheinColor.accent).opacity(0.18), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: L17Metric.stack) {
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                            L17Text(row.title, style: .body, weight: .medium)
                            L17Text(L17Copy("\(row.date.zh) · \(row.income ? "收入" : "支出")", "\(row.date.en) · \(row.income ? "Income" : "Expenses")"), style: .caption, color: CheinColor.textTertiary)
                        }
                        Spacer(minLength: L17Metric.tight)
                        L17Text(L17Copy("\(row.income ? "+" : "−")\(row.amount)", "\(row.income ? "+" : "−")\(row.amount)"), style: .body, weight: .semibold, color: row.income ? CheinColor.success : CheinColor.destructive)
                            .monospacedDigit()
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    if divider { L17EarnHairline() }
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(L17EarnRowPress())
    }

    private var filtered: [L17Income] {
        if session.pageState == "empty" || session.pageState == "capsule-empty" { return [] }
        var all = L17Data.income
        if session.incomeLoadedMore { all += L17Data.moreIncome }
        switch filter {
        case 1: return all.filter { $0.event == 1 }
        case 2: return all.filter { $0.event == 2 }
        case 3: return []
        default: return all
        }
    }

    private func badge(_ row: L17Income) -> CheinCopy {
        if row.event == 1 { return L17Copy("创", "New") }
        if row.event == 2 { return L17Copy("品", "Brand") }
        return L17Copy(String(row.title.zh.prefix(1)), String(row.title.en.prefix(1)))
    }

    @ViewBuilder
    private var commission: some View {
        if session.pageState == "empty" {
            L17EmptyState(symbol: "tray", title: L17Copy("还没有分佣", "No commissions yet"))
        } else {
            VStack(spacing: L17Metric.stack) {
                commissionCard(L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Friday session"), L17Copy("已分配", "Assigned"), L17Copy("12月8日", "Dec 8"), rev: "1", lines: [(L17Copy("推广分佣", "Promotion commission"), "+12.00", false), (L17Copy("退款冲回", "Refund reversal"), "−3.40", true)])
                commissionCard(L17Copy("城市线索路线", "City clue routes"), L17Copy("待分配", "Unassigned"), L17Copy("12月10日", "Dec 10"), rev: "2", lines: [(L17Copy("推广分佣", "Promotion commission"), "+5.85", false)])
            }
            .padding(.horizontal, L17Metric.inset)
        }
    }

    private func commissionCard(_ title: CheinCopy, _ state: CheinCopy, _ date: CheinCopy, rev: String, lines: [(CheinCopy, String, Bool)]) -> some View {
        Button(action: { session.go("club-settlement", params: ["rev": rev]) }) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: L17Metric.tight) {
                    L17Text(title, style: .body, weight: .semibold)
                    Spacer(minLength: L17Metric.tight)
                    L17Text(state, style: .caption, weight: .semibold, color: state.zh == "待分配" ? CheinColor.warning : CheinColor.success)
                }
                L17Text(date, style: .caption, color: CheinColor.textTertiary)
                    .padding(.top, CheinRadius.xs / 4)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    HStack {
                        L17Text(line.0, style: .footnote, color: CheinColor.textSecondary)
                        Spacer(minLength: L17Metric.tight)
                        L17Text(L17Copy(line.1, line.1), style: .footnote, weight: .semibold, color: line.2 ? CheinColor.destructive : CheinColor.textPrimary)
                            .monospacedDigit()
                    }
                    .padding(.top, L17Metric.tight)
                }
            }
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(L17PressStyle())
    }

    private var profit: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            Button(action: { session.report(L17Copy("入账口径以平台到账记录为准，已结算不等于已入账", "Credited amounts follow the platform's receipt records; settled does not mean credited")) }) {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L17Text(L17Copy("已入账分润", "Credited revenue share"), style: .footnote, color: CheinColor.textTertiary)
                    L17Text(L17Copy("¥231.60", "¥231.60"), style: .title1, weight: .bold)
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(L17PressStyle())
            .l17EarnRise(0)
            CheinButton(L17Copy("联系平台客服提现", "Contact platform support to withdraw").text(lang)) {
                session.ask(L17Dialog(
                    title: L17Copy("联系平台客服提现", "Contact platform support to withdraw"),
                    message: L17Copy("请在小程序客服会话里确认金额。平台不直接打款。", "Confirm the amount in the mini program's support chat. The platform doesn't send payouts directly."),
                    confirmTitle: L17Copy("知道了", "Got it"),
                    cancelTitle: nil,
                    confirmID: "income-support"
                ))
            }
            L17Text(L17Copy("各主题结算", "Settlement by theme"), style: .title3, weight: .bold)
                .padding(.top, L17Metric.block)
            VStack(spacing: 0) {
                Button(action: { session.go("club-settlement", params: ["topic": "pj1"]) }) {
                    labeled(L17Copy("城市线索路线", "City clue routes"), L17Copy("已入账 · 已打款", "Credited · Paid out"), "¥117.00")
                }
                .buttonStyle(L17EarnRowPress())
                L17EarnHairline()
                Button(action: { session.go("club-settlement", params: ["topic": "pj5"]) }) {
                    labeled(L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Friday session"), L17Copy("待结算 · 待打款", "Awaiting settlement · Awaiting payout"), "—")
                }
                .buttonStyle(L17EarnRowPress())
            }
            .padding(.horizontal, L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, L17Metric.stack)
    }

    private func labeled(_ title: CheinCopy, _ sub: CheinCopy, _ value: String) -> some View {
        HStack(spacing: L17Metric.stack) {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                L17Text(title, style: .body)
                L17Text(sub, style: .caption, color: CheinColor.textTertiary)
            }
            Spacer(minLength: L17Metric.tight)
            L17Text(L17Copy(value, value), style: .body, color: CheinColor.textSecondary)
                .monospacedDigit()
            L17Icon(name: "chevron.right", style: .footnote, color: CheinColor.textTertiary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - earnings-analysis (分析)

struct L17Analysis: View {
    @Binding var session: L17Session
    @State private var mode = 0
    /// Each mode keeps its own selected bar, as the prototype renders one card per pane.
    @State private var picks = [5, 5]
    @State private var grown = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        L17Screen(title: L17Copy("分析", "Analytics")) {
            VStack(alignment: .leading, spacing: 0) {
                L17EarnSegment(titles: [L17Copy("收入", "Income"), L17Copy("提现", "Withdraw")], selection: $mode)
                    .padding(.horizontal, L17Metric.inset)
                switch session.pageState {
                case "loading":
                    L17Skeleton()
                        .l17EarnShimmer()
                        .padding(.top, L17Metric.inset)
                case "error":
                    L17ErrorState(title: L17Copy("分析数据加载失败", "Couldn't load analytics")) { session.pageState = "normal" }
                case "signed-out":
                    L17SignedOut(title: L17Copy("登录后查看", "Log in to view")) { session.go("login") }
                default:
                    VStack(alignment: .leading, spacing: L17Metric.block) {
                        chart
                        if mode == 0 {
                            sources
                                .transition(.opacity)
                        } else {
                            CheinButton(L17Copy("提现记录", "Withdrawal history").text(lang), kind: .secondary) { session.go("withdraw-history") }
                                .transition(.opacity)
                        }
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, L17Metric.block)
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var series: [Double] {
        if session.pageState == "empty" { return Array(repeating: 0, count: 6) }
        return mode == 0 ? L17Data.incomeSeries : L17Data.withdrawSeries
    }

    private var selected: Int { picks[mode] }

    private var chart: some View {
        let values = series
        let peak = Swift.max(values.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 0) {
            L17Text(L17Copy("\(L17Data.months[selected].zh)\(mode == 0 ? "收入" : "提现")", "\(L17Data.months[selected].en) \(mode == 0 ? "income" : "withdrawals")"), style: .footnote, color: CheinColor.textTertiary)
            Text(verbatim: "¥\(L17Data.money(values[selected]))")
                // `.topic-template-an-v`: 700 34px → largeTitle.
                .font(.chein(.largeTitle, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText(value: values[selected]))
                .padding(.top, CheinRadius.xs / 2)
            HStack(alignment: .bottom, spacing: L17Metric.stack) {
                ForEach(values.indices, id: \.self) { index in
                    bar(index: index, value: values[index], peak: peak)
                }
            }
            .padding(.top, L17Metric.block)
        }
        .padding(L17Metric.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .onAppear {
            // Bars grow in from 3 % with the shared 0.04 s stagger; the animation is set on each bar.
            if !grown { grown = true }
        }
    }

    private func bar(index: Int, value: Double, peak: Double) -> some View {
        let on = selected == index
        return Button(action: { pick(index) }) {
            VStack(spacing: L17Metric.tight) {
                ZStack(alignment: .bottom) {
                    Color.clear.frame(width: L17Metric.bar, height: track)
                    (on ? CheinColor.textPrimary : CheinColor.secondaryFill)
                        .frame(width: L17Metric.bar, height: grown ? barHeight(value, peak: peak) : barHeight(0, peak: peak))
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .animation(reduceMotion ? nil : CheinMotion.push.delay(L17EarnPace.stagger * Double(index)), value: grown)
                        .animation(reduceMotion ? nil : CheinMotion.push, value: mode)
                        .animation(reduceMotion ? nil : CheinMotion.glass, value: on)
                }
                L17Text(L17Data.months[index], style: .caption, weight: on ? .semibold : .regular, color: on ? CheinColor.textPrimary : CheinColor.textTertiary, alignment: .center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("\(L17Data.months[index].zh) \(yuan(value)) 元", "\(L17Data.months[index].en) \(yuan(value)) CNY").text(lang)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// `.topic-template-an-track` is 129 pt tall; the nearest token multiple is half the hero (124 pt).
    private var track: CGFloat { L17Metric.hero / 2 }

    /// Fill height is the share of the peak, never under 3 % (the prototype's `Math.max(3, …)%`).
    private func barHeight(_ value: Double, peak: Double) -> CGFloat {
        let ratio = Swift.max(0.03, CGFloat(value / peak))
        return track * ratio
    }

    private func pick(_ index: Int) {
        if reduceMotion {
            picks[mode] = index
        } else {
            withAnimation(CheinMotion.push) { picks[mode] = index }
        }
    }

    private func yuan(_ value: Double) -> String {
        String(format: "%.10g", value)
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.topic-template-an-sec`: 700 17px → body bold.
            L17Text(L17Copy("收入来源", "Income source"), style: .body, weight: .bold)
                .padding(.bottom, CheinRadius.xs / 2)
            if session.pageState == "empty" {
                L17Text(L17Copy("这个月还没有收入", "No income this month yet"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, L17Metric.block)
                    .padding(.bottom, L17Metric.tight)
            } else {
                let total = L17Data.sources.reduce(0) { $0 + $1.1 }
                ForEach(Array(L17Data.sources.enumerated()), id: \.offset) { _, source in
                    Button(action: {
                        // projects.js SOURCES: push income-detail with pstate 'brand' for 活动分润.
                        session.go("income-detail", params: [:], state: source.2 == "brand" ? "brand" : "normal")
                    }) {
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            HStack {
                                L17Text(source.0, style: .body)
                                Spacer(minLength: L17Metric.tight)
                                L17Text(L17Copy("¥\(L17Data.money(source.1))", "¥\(L17Data.money(source.1))"), style: .body, weight: .semibold)
                                    .monospacedDigit()
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(CheinColor.secondaryFill)
                                    Capsule().fill(CheinColor.success).frame(width: geo.size.width * CGFloat(source.1 / total))
                                }
                            }
                            .frame(height: CheinRadius.xs * 3 / 4)
                        }
                        .padding(.vertical, CheinRadius.s)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text(L17Copy("打开收益明细", "Opens earnings details").text(lang)))
                }
            }
        }
        .padding(L17Metric.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}
