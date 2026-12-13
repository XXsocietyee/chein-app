import SwiftUI
import CheinDesign

struct L17Earnings: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var empty: Bool { session.pageState == "empty" }

    var body: some View {
        L17Screen(title: L17Copy("账户收益", "Account earnings")) {
            switch session.pageState {
            case "loading":
                VStack(spacing: L17Metric.stack) {
                    CheinColor.secondaryFill.frame(width: L17Metric.cover, height: L17Metric.stack)
                    CheinColor.secondaryFill.frame(width: L17Metric.hero, height: CheinSpace.fieldHeight)
                    HStack(spacing: L17Metric.block) {
                        ForEach(0..<4, id: \.self) { _ in
                            CheinColor.secondaryFill
                                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                                .clipShape(Circle())
                        }
                    }
                    L17Skeleton()
                }
                .frame(maxWidth: .infinity)
            case "error":
                L17ErrorState(title: L17Copy("收益加载失败", "Couldn't load earnings")) { session.pageState = "normal" }
            case "signed-out":
                L17SignedOut(title: L17Copy("登录后查看账户收益", "Log in to view account earnings")) { session.go("login") }
            default:
                content
            }
        }
    }

    private var content: some View {
        VStack(spacing: L17Metric.section) {
            VStack(spacing: L17Metric.tight) {
                L17Text(L17Copy("账户收益（元）", "Account earnings (CNY)"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                L17Text(L17Copy(empty ? "0.00" : L17Data.balance, empty ? "0.00" : L17Data.balance), style: .largeTitle, weight: .bold, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            HStack(alignment: .top, spacing: L17Metric.block) {
                action("arrow.up.right", L17Copy("提现", "Withdraw"), primary: true) {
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
            if empty {
                L17EmptyState(symbol: "dollarsign.circle", title: L17Copy("还没有收益", "No earnings yet"), actionTitle: L17Copy("去发布路线", "Publish route")) { session.go("publish") }
            } else {
                month
                assets
            }
        }
        .padding(.bottom, L17Metric.section)
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "earn-club": session.go("club-settlement")
            case "earn-receiver": session.show(.receiver)
            case "earn-history": session.go("withdraw-history")
            case "earn-invite": session.go("invite")
            default: break
            }
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "earn-got-it" || session.dialogPick == "pending-ok" || session.dialogPick == "unlink-payee" {
                if session.dialogPick == "unlink-payee" {
                    session.report(L17Copy("已解除绑定", "Unlinked"))
                } else if session.dialogPick == "earn-got-it" || session.dialogPick == "pending-ok" {
                    session.report(L17Copy("知道了", "Got it"))
                }
            }
        }
    }

    private func action(_ symbol: String, _ title: CheinCopy, primary: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: L17Metric.tight) {
                L17Icon(name: symbol, color: primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Circle())
                L17Text(title, style: .caption, alignment: .center)
            }
            .frame(maxWidth: CheinSpace.rowHeight, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
    }

    private var month: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                L17Text(L17Copy("本月收入明细", "This month's income details"), style: .title3, weight: .bold)
                Spacer()
                Button(action: { session.go("income-detail") }) {
                    HStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy("12月 全部", "Dec, all"), style: .footnote, color: CheinColor.textSecondary)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("查看全部收益明细", "View all earnings details").text(lang)))
            }
            VStack(spacing: 0) {
                ForEach(L17Data.income.filter(\.income).prefix(4)) { row in
                    incomeRow(row)
                }
                Button(action: { session.go("club-settlement") }) {
                    row(symbol: "person.2", title: L17Copy("核销 #20481", "Redeem #20481"), tag: L17Copy("俱乐部计酬 · 待结清", "Club pay · Pending settlement"), date: L17Copy("12月3日", "Dec 3"), value: "+18.00")
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(.horizontal, L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func incomeRow(_ row: L17Income) -> some View {
        Button(action: { session.go("income-detail") }) {
            self.row(symbol: icon(row.event), title: row.title, tag: tag(row.event), date: row.date, value: "+\(row.amount)")
        }
        .buttonStyle(L17PressStyle())
    }

    private func row(symbol: String, title: CheinCopy, tag: CheinCopy, date: CheinCopy, value: String) -> some View {
        HStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol, style: .subhead)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .body)
                HStack(spacing: L17Metric.tight) {
                    L17Text(tag, style: .caption, color: CheinColor.textSecondary)
                        .padding(.horizontal, L17Metric.tight)
                        .padding(.vertical, L17Metric.tight)
                        .background(CheinColor.secondaryFill, in: Capsule())
                    L17Text(date, style: .caption, color: CheinColor.textTertiary)
                }
            }
            Spacer()
            L17Text(L17Copy(value, value), style: .body, weight: .semibold, color: CheinColor.success)
        }
        .frame(minHeight: CheinSpace.rowHeight)
    }

    private var assets: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(L17Copy("我的资产", "My assets"), style: .title3, weight: .bold)
            VStack(spacing: 0) {
                Button(action: { session.show(.withdraw) }) {
                    asset(L17Copy("可提现", "Withdrawable"), L17Data.money(L17Data.withdrawable), "dollarsign.circle")
                }
                .buttonStyle(L17PressStyle())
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
                .buttonStyle(L17PressStyle())
            }
            .padding(.horizontal, L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func asset(_ title: CheinCopy, _ value: String, _ symbol: String) -> some View {
        HStack {
            L17Icon(name: symbol).frame(width: CheinHit.minimum, height: CheinHit.minimum).background(CheinColor.secondaryFill, in: Circle())
            L17Text(title, style: .body)
            Spacer()
            L17Text(L17Copy(value, value), style: .body, weight: .semibold)
        }
        .frame(minHeight: CheinSpace.rowHeight)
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

struct L17WithdrawSheet: View {
    @Binding var session: L17Session
    @State private var amount = ""
    @State private var done: Double?
    @Environment(\.cheinLang) private var lang

    private var value: Double? { Double(amount) }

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
            L17SheetHeader(title: L17Copy("提现", "Withdraw"), isComplete: ready && done == nil, missing: missing, onConfirm: submit) {
                session.presented = nil
            }
            if let done {
                VStack(spacing: L17Metric.stack) {
                    L17Icon(name: "checkmark.circle.fill", style: .largeTitle, color: CheinColor.success)
                    L17Text(L17Copy("提现申请已提交", "Withdrawal request submitted"), style: .title3, weight: .semibold, alignment: .center)
                    L17Text(L17Copy("¥\(L17Data.money(done)) · 请在小程序客服会话里确认金额。平台不直接打款。", "¥\(L17Data.money(done)) · Confirm the amount in the mini program's support chat. The platform doesn't send payouts directly."), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                }
                .frame(maxWidth: .infinity)
                CheinButton(L17Copy("查看提现记录", "View withdrawal history").text(lang)) { session.go("withdraw-history"); session.presented = nil }
                CheinButton(L17Copy("完成", "Done").text(lang), kind: .secondary) { session.presented = nil }
            } else {
                HStack(spacing: L17Metric.tight) {
                    L17Text(L17Copy("¥", "¥"), style: .title1, weight: .bold)
                    TextField(L17Copy("0.00", "0.00").text(lang), text: $amount)
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityLabel(Text(L17Copy("提现金额", "Withdrawal amount").text(lang)))
                }
                .padding(.horizontal, L17Metric.inset)
                .frame(minHeight: CheinSpace.fieldHeight)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                HStack {
                    L17Text(problem ?? available, style: .caption, color: problem == nil ? CheinColor.textTertiary : CheinColor.destructive)
                    Spacer()
                    Button(action: { amount = L17Data.plain(L17Data.withdrawable) }) {
                        L17Text(L17Copy("全部提现", "Withdraw all"), style: .caption, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                }
                L17Banner(symbol: "info.circle", text: L17Copy("请在小程序客服会话里确认金额。平台不直接打款。", "Confirm the amount in the mini program's support chat. The platform doesn't send payouts directly."))
                L17Commit(title: L17Copy("提交提现申请", "Submit withdrawal request"), isComplete: ready, missing: missing) {
                    if ready { submit() } else { session.report(missing) }
                }
                CheinButton(L17Copy("提现记录", "Withdrawal history").text(lang), kind: .secondary) {
                    session.go("withdraw-history")
                    session.presented = nil
                }
            }
        }
        .padding(L17Metric.inset)
    }

    private func submit() {
        guard ready, let value else {
            session.report(missing)
            return
        }
        withAnimation(CheinMotion.push) { done = value }
        session.report(L17Copy("提现申请已提交", "Withdrawal request submitted"))
    }
}

struct L17ReceiverSheet: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("个人收款", "Personal payments"), onClose: { session.presented = nil })
            Button(action: { session.report(L17Copy("收款人与实名一致", "Payee matches verified name")) }) {
                labeled(L17Copy("收款人", "Payee"), L17Copy("探索者", "Explorer"), "person")
            }
            .buttonStyle(L17PressStyle())
            Button(action: { session.report(L17Copy("目前只支持微信零钱", "Only WeChat balance is supported for now")) }) {
                labeled(L17Copy("收款方式", "Payout method"), L17Copy("微信零钱", "WeChat balance"), "bag")
            }
            .buttonStyle(L17PressStyle())
            Button(action: {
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
            }
            .buttonStyle(L17PressStyle())
        }
        .padding(L17Metric.inset)
    }

    private func labeled(_ title: CheinCopy, _ value: CheinCopy, _ symbol: String) -> some View {
        HStack {
            L17Icon(name: symbol)
            L17Text(title, style: .body)
            Spacer()
            L17Text(value, style: .body, color: CheinColor.textSecondary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L17IncomeDetail: View {
    @Binding var session: L17Session
    @State private var segment = 0
    @State private var filter = 0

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
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17Segment(titles: [L17Copy("收益", "Earnings"), L17Copy("分佣", "Commission")], selection: $segment)
                if session.pageState == "error" {
                    L17Segment(titles: filters, selection: $filter)
                    L17ErrorState(title: L17Copy("收益明细加载失败", "Couldn't load earnings details")) { session.pageState = "normal" }
                } else if segment == 1 {
                    commission
                } else {
                    L17Segment(titles: filters, selection: $filter)
                    rows
                }
            }
            .padding(L17Metric.inset)
            .padding(.bottom, L17Metric.section)
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "income-ok" {
                session.report(L17Copy("好", "OK"))
            } else if session.dialogPick == "income-support" {
                session.report(L17Copy("知道了", "Got it"))
            }
        }
    }

    private var emptyTitle: CheinCopy {
        switch filter {
        case 1: return L17Copy("创作收益还没有收益", "No creator earnings yet")
        case 2: return L17Copy("品牌收益还没有收益", "No brand earnings yet")
        case 3: return L17Copy("主办分润还没有收益", "No host revenue share yet")
        default: return L17Copy("还没有收益记录", "No earnings records yet")
        }
    }

    @Environment(\.cheinLang) private var lang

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
            VStack(spacing: L17Metric.stack) {
                ForEach(list) { row in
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
                            L17Text(badge(row), style: .body, weight: .bold, color: row.event == 1 ? CheinColor.success : CheinColor.accent, alignment: .center)
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Circle())
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(row.title, style: .body)
                                L17Text(L17Copy("\(row.date.zh) · \(row.income ? "收入" : "支出")", "\(row.date.en) · \(row.income ? "Income" : "Expenses")"), style: .caption, color: CheinColor.textTertiary)
                            }
                            Spacer()
                            L17Text(L17Copy("\(row.income ? "+" : "−")\(row.amount)", "\(row.income ? "+" : "−")\(row.amount)"), style: .body, weight: .semibold, color: row.income ? CheinColor.success : CheinColor.destructive)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L17PressStyle())
                }
                if filter == 0 && !session.incomeLoadedMore && session.pageState != "empty" {
                    CheinButton(L17Copy("加载更多", "Load more").text(lang), kind: .secondary) {
                        withAnimation(CheinMotion.push) { session.incomeLoadedMore = true }
                    }
                } else if filter == 0 && session.incomeLoadedMore {
                    L17Text(L17Copy("没有更多了", "No more"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                }
            }
        }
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

    private var commission: some View {
        Group {
            if session.pageState == "empty" {
                L17EmptyState(symbol: "tray", title: L17Copy("还没有分佣", "No commissions yet"))
            } else {
                VStack(spacing: L17Metric.stack) {
                    commissionCard(L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Friday session"), L17Copy("已分配", "Assigned"), L17Copy("12月8日", "Dec 8"), lines: [(L17Copy("推广分佣", "Promotion commission"), "+12.00", false), (L17Copy("退款冲回", "Refund reversal"), "−3.40", true)])
                    commissionCard(L17Copy("城市线索路线", "City clue routes"), L17Copy("待分配", "Unassigned"), L17Copy("12月10日", "Dec 10"), lines: [(L17Copy("推广分佣", "Promotion commission"), "+5.85", false)])
                }
            }
        }
    }

    private func commissionCard(_ title: CheinCopy, _ state: CheinCopy, _ date: CheinCopy, lines: [(CheinCopy, String, Bool)]) -> some View {
        Button(action: { session.go("club-settlement") }) {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                HStack {
                    L17Text(title, style: .body, weight: .semibold)
                    Spacer()
                    L17Text(state, style: .caption, weight: .semibold, color: state.zh == "待分配" ? CheinColor.warning : CheinColor.success)
                }
                L17Text(date, style: .caption, color: CheinColor.textTertiary)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    HStack {
                        L17Text(line.0, style: .footnote, color: CheinColor.textSecondary)
                        Spacer()
                        L17Text(L17Copy(line.1, line.1), style: .footnote, weight: .semibold, color: line.2 ? CheinColor.destructive : CheinColor.textPrimary)
                    }
                }
            }
            .padding(L17Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L17PressStyle())
    }

    private var profit: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            Button(action: { session.report(L17Copy("入账口径以平台到账记录为准，已结算不等于已入账", "Credited amounts follow the platform's receipt records; settled does not mean credited")) }) {
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(L17Copy("已入账分润", "Credited revenue share"), style: .footnote, color: CheinColor.textTertiary)
                    L17Text(L17Copy("¥231.60", "¥231.60"), style: .title2, weight: .bold)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L17PressStyle())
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
            Button(action: { session.go("club-settlement") }) {
                labeled(L17Copy("城市线索路线", "City clue routes"), L17Copy("已入账 · 已打款", "Credited · Paid out"), "¥117.00")
            }
            .buttonStyle(L17PressStyle())
            Button(action: { session.go("club-settlement") }) {
                labeled(L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Friday session"), L17Copy("待结算 · 待打款", "Awaiting settlement · Awaiting payout"), "—")
            }
            .buttonStyle(L17PressStyle())
        }
    }

    private func labeled(_ title: CheinCopy, _ sub: CheinCopy, _ value: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .body)
                L17Text(sub, style: .caption, color: CheinColor.textTertiary)
            }
            Spacer()
            L17Text(L17Copy(value, value), style: .body, color: CheinColor.textSecondary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .padding(.horizontal, L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L17Analysis: View {
    @Binding var session: L17Session
    @State private var mode = 0
    @State private var selected = 5
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L17Screen(title: L17Copy("分析", "Analytics")) {
            VStack(alignment: .leading, spacing: L17Metric.inset) {
                L17Segment(titles: [L17Copy("收入", "Income"), L17Copy("提现", "Withdraw")], selection: $mode)
                switch session.pageState {
                case "loading":
                    L17Skeleton()
                case "error":
                    L17ErrorState(title: L17Copy("分析数据加载失败", "Couldn't load analytics")) { session.pageState = "normal" }
                case "signed-out":
                    L17SignedOut(title: L17Copy("登录后查看", "Log in to view")) { session.go("login") }
                default:
                    chart
                    if mode == 0 { sources } else {
                        CheinButton(L17Copy("提现记录", "Withdrawal history").text(lang), kind: .secondary) { session.go("withdraw-history") }
                    }
                }
            }
            .padding(L17Metric.inset)
        }
    }

    private var series: [Double] {
        if session.pageState == "empty" { return Array(repeating: 0, count: 6) }
        return mode == 0 ? L17Data.incomeSeries : L17Data.withdrawSeries
    }

    private var chart: some View {
        let values = series
        let maxValue = max(values.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(L17Copy("\(L17Data.months[selected].zh)\(mode == 0 ? "收入" : "提现")", "\(L17Data.months[selected].en) \(mode == 0 ? "Income" : "Withdraw")"), style: .footnote, color: CheinColor.textTertiary)
            L17Text(L17Copy("¥\(L17Data.money(values[selected]))", "¥\(L17Data.money(values[selected]))"), style: .title1, weight: .bold)
            HStack(alignment: .bottom, spacing: L17Metric.stack) {
                ForEach(values.indices, id: \.self) { index in
                    Button(action: { withAnimation(CheinMotion.push) { selected = index } }) {
                        VStack(spacing: L17Metric.tight) {
                            ZStack(alignment: .bottom) {
                                Color.clear.frame(width: L17Metric.bar, height: L17Metric.hero / 2)
                                (selected == index ? CheinColor.textPrimary : CheinColor.secondaryFill)
                                    .frame(width: L17Metric.bar, height: barHeight(values[index], max: maxValue))
                                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                            }
                            L17Text(L17Data.months[index], style: .caption, weight: selected == index ? .semibold : .regular, color: selected == index ? CheinColor.textPrimary : CheinColor.textTertiary, alignment: .center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("\(L17Data.months[index].zh) \(yuan(values[index])) 元", "\(L17Data.months[index].en) \(yuan(values[index])) CNY").text(lang)))
                }
            }
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func barHeight(_ value: Double, max peak: Double) -> CGFloat {
        let ratio = CGFloat(value / peak)
        return Swift.max(L17Metric.tight, (L17Metric.hero / 2) * ratio)
    }

    private func yuan(_ value: Double) -> String {
        String(format: "%.10g", value)
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(L17Copy("收入来源", "Income source"), style: .title3, weight: .bold)
            if session.pageState == "empty" {
                L17Text(L17Copy("这个月还没有收入", "No income this month yet"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            } else {
                let total = L17Data.sources.reduce(0) { $0 + $1.1 }
                ForEach(Array(L17Data.sources.enumerated()), id: \.offset) { _, source in
                    Button(action: {
                        L17Handoff.incomeFilter = source.2 == "brand" ? 2 : 0
                        session.go("income-detail")
                    }) {
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            HStack {
                                L17Text(source.0, style: .body)
                                Spacer()
                                L17Text(L17Copy("¥\(L17Data.money(source.1))", "¥\(L17Data.money(source.1))"), style: .body, weight: .semibold)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(CheinColor.secondaryFill)
                                    Capsule().fill(CheinColor.success).frame(width: geo.size.width * CGFloat(source.1 / total))
                                }
                            }
                            .frame(height: L17Metric.tight)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L17PressStyle())
                }
            }
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }
}
