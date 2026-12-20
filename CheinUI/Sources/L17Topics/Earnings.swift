import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - earnings (账户收益)

struct L17Earnings: View {
    @Binding var session: L17Session
    @State private var showWithdraw = false
    @State private var chartPick = 5
    /// Live read (`L17TopicsData.l17Earnings`); nil until the first load or when no provider is registered.
    @State private var live: CheinLoad<L17LiveEarnings>?
    /// 近 6 个月 bars from the analysis read; nil until it loads (the chart stays hidden while live data is missing).
    @State private var liveChart: L17LiveAnalysis?
    @Environment(\.cheinLang) private var lang

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    /// The page state: the prototype's, or the one the live read reached.
    private var state: String {
        guard let provider else { return session.pageState }
        if !provider.l17SignedIn { return "signed-out" }
        switch live {
        case .none, .some(.loading): return "loading"
        case .some(.failed): return "error"
        case .some(.empty): return "empty"
        case .some(.loaded): return "normal"
        }
    }

    private var liveValue: L17LiveEarnings? {
        if case .some(.loaded(let value)) = live { return value }
        return nil
    }

    private var empty: Bool { state == "empty" }

    /// `BAL` in projects.js. L17Data keeps it as display text.
    private var balance: Double {
        if let liveValue { return liveValue.balance }
        return Double(L17Data.balance.replacingOccurrences(of: ",", with: "")) ?? 0
    }

    var body: some View {
        L17Screen(title: L17Copy("账户收益", "Account earnings")) {
            switch state {
            case "loading":
                loading
            case "error":
                L17ErrorState(title: L17Copy("收益没能加载", "Couldn't load earnings")) {
                    if provider != nil { Task { await reload() } } else { session.pageState = "normal" }
                }
            case "signed-out":
                L17SignedOut(title: L17Copy("登录后查看账户收益", "Log in to view account earnings")) { session.go("login") }
            case "no-permission":
                L17ProjStateBox(
                    symbol: "lock.fill",
                    title: L17Copy("当前身份不能查看收益", "This account can't view earnings."),
                    detail: L17Copy("请联系管理员开通", "Ask an admin for access"),
                    actionTitle: L17Copy("返回", "Back"),
                    bordered: false
                ) { session.pageState = "normal" }
            default:
                content
            }
        }
        .cheinSheet(isPresented: $showWithdraw) {
            L17EarnWithdrawSheet(withdrawable: withdrawableText, pending: pendingText)
        }
        .task { await reload() }
    }

    private func reload() async {
        guard let provider, provider.l17SignedIn else { return }
        live = .loading
        live = await provider.l17Earnings()
        if case .loaded(let value) = await provider.l17Analysis(), value.income.count == 6, value.months.count == 6 {
            liveChart = value
        }
    }

    // `R2` loading: the label and amount bars on the leading edge, then the list skeleton, with the `.sk` sweep.
    private var loading: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                CheinColor.secondaryFill
                    .frame(width: L17Metric.cover + CheinSpace.titleToContent, height: L17Metric.stack)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                CheinColor.secondaryFill
                    .frame(width: L17Metric.hero - CheinSpace.titleToContent, height: CheinSpace.cta)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.tight)
            .padding(.bottom, L17Metric.block)
            L17Skeleton()
        }
        .l17EarnShimmer()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            hero
            if empty {
                L17EmptyState(symbol: "dollarsign.circle", title: L17Copy("还没有收益", "No earnings yet"), actionTitle: L17Copy("去发布路线", "Publish a route")) { session.go("publish") }
            } else {
                chart
                month
                assets
            }
        }
        .padding(.bottom, L17Metric.block)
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
            case "pending-ok", "withdraw-empty":
                session.report(L17Copy("知道了", "Got it"))
            default:
                break
            }
        }
    }

    // `.r2a-big`: 15 pt label, 56 pt tabular amount that counts up, on the leading edge; then `.r2a-acts`, four equal
    // columns of 56 pt circles (提现 is the cream one).
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17Text(L17Copy("账户收益（元）", "Balance (¥)"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                .padding(.top, L17Metric.tight)
            L17EarnCountUp(target: empty ? 0 : balance, animated: state == "normal")
                .padding(.top, CheinRadius.xs * 3 / 4)
            HStack(alignment: .top, spacing: L17Metric.tight) {
                action("arrow.right", L17Copy("提现", "Withdraw"), primary: true) { withdraw() }
                action("list.bullet", L17Copy("明细", "Activity"), primary: false) { session.go("income-detail") }
                action("chart.xyaxis.line", L17Copy("分析", "Insights"), primary: false) { session.go("earnings-analysis") }
                action("ellipsis", L17Copy("更多", "More"), primary: false) {
                    session.show(.menu(L17Menu(id: "earn-more", title: nil, items: [
                        L17MenuItem(id: "earn-club", title: L17Copy("本人俱乐部结算", "My club payouts")),
                        L17MenuItem(id: "earn-receiver", title: L17Copy("个人收款", "Payout account")),
                        L17MenuItem(id: "earn-history", title: L17Copy("提现记录", "Withdrawals")),
                        L17MenuItem(id: "earn-invite", title: L17Copy("邀请记录", "Invites"))
                    ])))
                }
            }
            .padding(.top, CheinRadius.card + CheinRadius.xs * 3 / 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L17Metric.inset)
    }

    /// 提现 shows the amounts and the WeChat contact (owner decision #5); nothing to withdraw → the prototype's dialog.
    private func withdraw() {
        if empty {
            session.ask(L17Dialog(
                title: L17Copy("还没有可提现的收益", "Nothing to withdraw yet"),
                message: L17Copy("有收益后，在这里查看金额和微信联系方式。", "Once you have earnings, see the amount and the WeChat contact here."),
                confirmTitle: L17Copy("知道了", "OK"),
                cancelTitle: nil,
                confirmID: "withdraw-empty"
            ))
        } else {
            showWithdraw = true
        }
    }

    private func action(_ symbol: String, _ title: CheinCopy, primary: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: L17Metric.tight) {
                L17Icon(name: symbol, style: .title3, color: primary ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(width: L17EarnMetric.action, height: L17EarnMetric.action)
                    .background(primary ? CheinColor.primaryFill : CheinColor.surface, in: Circle())
                L17Text(title, style: .footnote, weight: .medium, alignment: .center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17EarnCirclePress())
        .accessibilityLabel(Text(title.text(lang)))
    }

    // MARK: 近 6 个月

    private var chartMonths: [CheinCopy] {
        if let liveChart { return liveChart.months.map { L17Live.month($0) } }
        return L17Data.months
    }

    private var chartValues: [Double]? {
        if let liveChart { return liveChart.income }
        return provider == nil ? L17Data.incomeSeries : nil
    }

    @ViewBuilder
    private var chart: some View {
        if let values = chartValues {
            L17EarnSection(title: L17Copy("近 6 个月", "Last 6 months"), link: L17Copy("分析", "Insights")) {
                session.go("earnings-analysis")
            }
            L17EarnBarCard(months: chartMonths, values: values, selection: $chartPick)
        }
    }

    // MARK: 本月收入

    private struct MonthRow: Identifiable {
        let id: String
        let symbol: String
        let title: CheinCopy
        let sub: CheinCopy
        let value: String
        let club: Bool
    }

    private var monthRows: [MonthRow] {
        if let liveValue {
            return liveValue.month.prefix(5).map { item in
                let row = L17Live.income(item)
                return MonthRow(id: row.id, symbol: L17EarnLedger.icon(row.event), title: row.title, sub: L17EarnLedger.sub(row), value: "+\(row.amount)", club: false)
            }
        }
        var rows = L17Data.income.filter(\.income).prefix(4).map { row in
            MonthRow(id: row.id, symbol: L17EarnLedger.icon(row.event), title: row.title, sub: L17EarnLedger.sub(row), value: "+\(row.amount)", club: false)
        }
        rows.append(MonthRow(id: "club-20481", symbol: "person.2.fill", title: L17Copy("核销 #20481", "Check-in #20481"), sub: L17Copy("俱乐部计酬 · 待结清", "Club pay · Pending"), value: "+18.00", club: true))
        return rows
    }

    private var withdrawableText: String? {
        if let liveValue { return liveValue.withdrawable.map { L17Data.money($0) } }
        return L17Data.money(L17Data.withdrawable)
    }

    private var pendingText: String? {
        if let liveValue { return liveValue.pending.map { L17Data.money($0) } }
        return "200.00"
    }

    @ViewBuilder
    private var month: some View {
        let rows = monthRows
        if !rows.isEmpty {
            L17EarnSection(title: L17Copy("本月收入", "This month"), link: L17Copy("全部", "All")) {
                session.go("income-detail")
            }
            L17EarnList {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                    L17EarnLedgerRow(
                        symbol: item.symbol,
                        title: item.title,
                        sub: item.sub,
                        value: item.value,
                        valueColor: CheinColor.success,
                        separator: index > 0
                    ) {
                        if item.club {
                            session.go("club-settlement", params: ["mine": "1"])
                        } else {
                            session.go("income-detail", params: ["id": item.id])
                        }
                    }
                }
            }
        }
    }

    // MARK: 我的资产

    private var assets: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17EarnSection(title: L17Copy("我的资产", "Balances"))
            L17EarnList {
                L17EarnLedgerRow(
                    symbol: "dollarsign.circle",
                    tint: CheinColor.textPrimary,
                    title: L17Copy("可提现", "Available"),
                    value: withdrawableText ?? L17Copy("暂不可查", "Unavailable").text(lang),
                    valueColor: withdrawableText == nil ? CheinColor.textTertiary : CheinColor.textPrimary
                ) { withdraw() }
                L17EarnLedgerRow(
                    symbol: "clock",
                    tint: CheinColor.textPrimary,
                    title: L17Copy("待结算", "Pending"),
                    value: pendingText ?? L17Copy("暂不可查", "Unavailable").text(lang),
                    valueColor: pendingText == nil ? CheinColor.textTertiary : CheinColor.textPrimary,
                    separator: true
                ) {
                    session.ask(L17Dialog(
                        title: L17Copy("待结算", "Pending"),
                        message: L17Copy("活动未结束和客诉期内的收入会先放在这里，结束后自动转为可提现。", "Income from events not yet ended or still in the complaint period is held here, then becomes withdrawable automatically after."),
                        confirmTitle: L17Copy("知道了", "Got it"),
                        cancelTitle: nil,
                        confirmID: "pending-ok"
                    ))
                }
            }
        }
    }
}

/// The ledger's row vocabulary (zzz-r2-1219f-a.js `EV_IC` / `EV_T`): 1 创作 · 2 品牌 · 3 提现 · 5 邀请.
enum L17EarnLedger {
    static func icon(_ event: Int) -> String {
        switch event {
        case 1: return "point.topleft.down.to.point.bottomright.curvepath"
        case 2: return "flag.fill"
        case 3: return "arrow.right"
        case 5: return "gift.fill"
        default: return "dollarsign.circle"
        }
    }

    static func kind(_ event: Int) -> CheinCopy {
        switch event {
        case 1: return L17Copy("创作收益", "Creator")
        case 2: return L17Copy("品牌收益", "Brand")
        case 3: return L17Copy("提现", "Withdrawal")
        case 5: return L17Copy("邀请奖励", "Invite")
        default: return L17Copy("其他收益", "Other")
        }
    }

    /// `${EV_T} · ${date}`.
    static func sub(_ row: L17Income) -> CheinCopy {
        let type = Self.kind(row.event)
        return L17Copy("\(type.zh) · \(row.date.zh)", "\(type.en) · \(row.date.en)")
    }
}

/// 提现 (owner decision #5 / #35): the amounts and the WeChat contact; no money moves in the app. System sheet,
/// Close leading.
private struct L17EarnWithdrawSheet: View {
    let withdrawable: String?
    let pending: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var showContact = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 4) {
                        L17Text(L17Copy("可提现（元）", "Available (¥)"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                        Text(verbatim: withdrawable ?? L17Copy("暂不可查", "Unavailable").text(lang))
                            .font(.chein(.largeTitle, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(withdrawable == nil ? CheinColor.textTertiary : CheinColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, L17Metric.tight)
                    L17EarnList {
                        L17EarnLedgerRow(
                            symbol: "clock",
                            tint: CheinColor.textPrimary,
                            title: L17Copy("待结算", "Pending"),
                            value: pending ?? L17Copy("暂不可查", "Unavailable").text(lang),
                            valueColor: pending == nil ? CheinColor.textTertiary : CheinColor.textPrimary,
                            chevron: false
                        ) {}
                        .allowsHitTesting(false)
                    }
                    .padding(.top, L17Metric.block)
                    L17Text(
                        L17Copy("提现在微信里和对方确认金额后处理，App 内不转账。", "Confirm the amount with them on WeChat. No money moves in the app."),
                        style: .footnote,
                        color: CheinColor.textSecondary
                    )
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, L17Metric.stack)
                    Button(action: { showContact = true }) {
                        Text(L17Copy("查看微信联系方式", "View WeChat contact").text(lang))
                    }
                    .buttonStyle(CheinDockButtonStyle(.primary))
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, L17Metric.block)
                }
                .padding(.bottom, L17Metric.block)
            }
            .navigationTitle(L17Copy("提现", "Withdraw").text(lang))
            .l17InlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel(Text(L17Copy("关闭", "Close").text(lang)))
                }
            }
        }
        .cheinWithdrawalContact(isPresented: $showContact)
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
    @State private var showContact = false
    @State private var segment = 0
    @State private var filter = 0
    @State private var loadingMore = false
    /// Live ledger (`L17TopicsData.l17Income`): rows of the current filter, the last page read and its phase.
    @State private var liveRows: [L17Income] = []
    @State private var livePage = 0
    @State private var liveHasMore = false
    @State private var livePhase = "loading"
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        // `brand` is the analysis 活动分润 link: the same live ledger, opened on the brand filter.
        (session.pageState == "normal" || session.pageState == "brand") ? L17Live.provider : nil
    }

    private var signedOut: Bool {
        if let provider { return !provider.l17SignedIn }
        return false
    }

    /// Prototype state, or the live phase of the ledger read (commission and host share have no live read).
    private var state: String {
        guard provider != nil else { return session.pageState }
        if filter == 3 || segment == 1 { return "empty" }
        return livePhase
    }

    private func liveFilter(_ index: Int) -> L17LiveIncomeFilter {
        switch index {
        case 1: return .create
        case 2: return .brand
        default: return .all
        }
    }

    private func reload() async {
        guard let provider, provider.l17SignedIn, filter != 3 else { return }
        let requested = filter
        livePhase = "loading"
        liveRows = []
        livePage = 0
        liveHasMore = false
        let result = await provider.l17Income(filter: liveFilter(requested), page: 1)
        guard requested == filter else { return }
        apply(result, page: 1)
    }

    private func apply(_ result: CheinLoad<L17LiveIncomePage>, page: Int) {
        switch result {
        case .loaded(let value):
            let rows: [L17Income] = value.rows.map { L17Live.income($0) }
            if page == 1 { liveRows = rows } else { liveRows += rows }
            livePage = page
            liveHasMore = value.hasMore
            livePhase = liveRows.isEmpty ? "empty" : "normal"
        case .empty:
            if page == 1 { liveRows = [] }
            liveHasMore = false
            livePhase = liveRows.isEmpty ? "empty" : "normal"
        case .failed:
            if page == 1 { livePhase = "error" } else { session.report(L17Copy("加载失败，请重试", "Couldn't load. Try again")) }
        case .loading:
            break
        }
    }

    init(session: Binding<L17Session>) {
        _session = session
        let state = session.wrappedValue.pageState
        let hinted = L17Handoff.incomeFilter
        L17Handoff.incomeFilter = nil
        let filter = state == "brand" ? 2 : state == "capsule-empty" ? 1 : (state == "profit-empty" ? 3 : (hinted ?? 0))
        _filter = State(initialValue: filter)
    }

    private var filters: [CheinCopy] {
        [L17Copy("全部", "All"), L17Copy("创作", "Creator"), L17Copy("品牌", "Brand"), L17Copy("主办分润", "Host share")]
    }

    var body: some View {
        L17Screen(title: L17Copy("收益明细", "Earnings activity")) {
            VStack(alignment: .leading, spacing: 0) {
                if session.pageState == "signed-out" {
                    // State gap (create area): income is the creator's own ledger; guests sign in first.
                    L17SignedOut(title: L17Copy("登录后查看你的收益和分佣明细", "Log in to view your earnings and commission details")) { session.go("login") }
                } else if session.pageState == "no-permission" {
                    L17ProjStateBox(
                        symbol: "lock.fill",
                        title: L17Copy("当前身份不能查看收益明细", "This account can't view earnings details"),
                        detail: L17Copy("请联系管理员开通", "Ask an admin for access"),
                        actionTitle: L17Copy("返回", "Back"),
                        bordered: false
                    ) { session.pageState = "normal" }
                } else if session.pageState == "profit-denied" {
                    L17ProjStateBox(
                        symbol: "lock.fill",
                        title: L17Copy("当前身份不能查看分润", "This account can't view the revenue share"),
                        detail: L17Copy("请联系管理员开通", "Ask an admin for access"),
                        actionTitle: L17Copy("返回", "Back"),
                        bordered: false
                    ) { session.pageState = "normal" }
                } else if session.pageState == "profit-error" {
                    L17ErrorState(title: L17Copy("分润没能加载", "Couldn't load host shares")) { session.pageState = "normal" }
                } else if session.pageState == "profit-login" {
                    L17SignedOut(title: L17Copy("登录后查看主办分润", "Log in to view host revenue share")) { session.go("login") }
                } else {
                L17EarnSegment(titles: [L17Copy("收益", "Earnings"), L17Copy("分佣", "Commission")], selection: $segment, filled: true)
                    .padding(.horizontal, L17Metric.inset)
                if signedOut {
                    L17SignedOut(title: L17Copy("登录后查看收益明细", "Log in to view earnings details")) { session.go("login") }
                } else if state == "error" {
                    filterBar
                    L17ErrorState(title: L17Copy("收益明细没能加载", "Couldn't load earnings activity")) {
                        if provider != nil { Task { await reload() } } else { session.pageState = "normal" }
                    }
                } else if session.pageState == "loading" {
                    // State gap (create area): the ledger loads before the rows appear.
                    filterBar
                    L17Skeleton()
                        .l17EarnShimmer()
                        .padding(.top, L17Metric.inset)
                } else if segment == 1 {
                    commission
                        .padding(.top, L17Metric.block - CheinRadius.xs * 3 / 4)
                        .transition(.opacity)
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        filterBar
                        rows
                    }
                    .transition(.opacity)
                }
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .cheinWithdrawalContact(isPresented: $showContact)
        .task(id: filter) { await reload() }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "income-ok" {
                session.report(L17Copy("好", "OK"))
            }
        }
    }

    private var filterBar: some View {
        // `ui.seg(filters, sel, 'idf')` 14 pt under the 收益 / 分佣 strip.
        L17EarnSegment(titles: filters, selection: $filter, filled: true)
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.stack + CheinRadius.xs / 4)
    }

    private var emptyTitle: CheinCopy {
        switch filter {
        case 1: return L17Copy("还没有创作收益", "No creator earnings yet")
        case 2: return L17Copy("还没有品牌收益", "No brand earnings yet")
        case 3: return L17Copy("还没有合作结算", "No host shares yet")
        default: return L17Copy("还没有收益记录", "No earnings records yet")
        }
    }

    @ViewBuilder
    private var rows: some View {
        let list = filtered
        if provider != nil && state == "loading" {
            L17Skeleton()
                .l17EarnShimmer()
                .padding(.top, L17Metric.stack)
        } else if filter == 3 {
            // Host revenue share has no live read; `profit` is a sample.
            if state == "empty" || provider != nil {
                L17EmptyState(symbol: "tray", title: L17Copy("还没有合作结算", "No partner settlements yet"))
            } else {
                profit
            }
        } else if list.isEmpty || (state == "capsule-empty" && filter == 0) {
            L17EmptyState(symbol: "tray", title: emptyTitle)
        } else {
            VStack(spacing: 0) {
                L17EarnList {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, row in
                        item(row, separator: index > 0)
                            .transition(.l17EarnInsert)
                    }
                }
                footer
                    .padding(.top, L17Metric.stack)
            }
            .padding(.top, L17Metric.block - CheinRadius.xs * 3 / 4)
        }
    }

    @ViewBuilder
    private var footer: some View {
        if provider != nil {
            if liveHasMore {
                moreButton { loadMoreLive() }
            } else {
                L17Text(L17Copy("没有更多了", "No more"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .transition(.opacity)
            }
        } else if filter == 0 && !session.incomeLoadedMore && session.pageState != "empty" {
            moreButton { loadMore() }
        } else if filter == 0 && session.incomeLoadedMore {
            L17Text(L17Copy("没有更多了", "No more"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .transition(.opacity)
        }
    }

    /// `.r2-btn.plain` 加载更多: accent text; 加载中… while the next page is read.
    private func moreButton(_ perform: @escaping () -> Void) -> some View {
        Button(action: { if !loadingMore { perform() } }) {
            Text((loadingMore ? L17Copy("加载中…", "Loading…") : L17Copy("加载更多", "Load more")).text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(loadingMore ? CheinColor.textTertiary : CheinColor.accent)
                .padding(.horizontal, L17Metric.inset)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .frame(maxWidth: .infinity)
        .accessibilityValue(Text(loadingMore ? L17Copy("处理中", "Working").text(lang) : ""))
    }

    /// Next ledger page from the live provider; rows slide in like the prototype's second page.
    private func loadMoreLive() {
        guard !loadingMore, let provider else { return }
        let requested = filter
        let next = livePage + 1
        loadingMore = true
        Task { @MainActor in
            let result = await provider.l17Income(filter: liveFilter(requested), page: next)
            loadingMore = false
            guard requested == filter else { return }
            if reduceMotion {
                apply(result, page: next)
            } else {
                withAnimation(CheinMotion.pop) { apply(result, page: next) }
            }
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

    private func item(_ row: L17Income, separator: Bool) -> some View {
        L17EarnLedgerRow(
            symbol: L17EarnLedger.icon(row.event),
            tint: row.income ? CheinColor.success : CheinColor.textSecondary,
            title: row.title,
            sub: L17EarnLedger.sub(row),
            value: "\(row.income ? "+" : "−")\(row.amount)",
            valueColor: row.income ? CheinColor.success : CheinColor.textPrimary,
            separator: separator
        ) {
            session.ask(L17Dialog(
                title: row.title,
                message: L17Copy("\(row.date.zh) · \(row.income ? "+" : "−")¥\(row.amount)", "\(row.date.en) · \(row.income ? "+" : "−")¥\(row.amount)"),
                confirmTitle: L17Copy("好", "OK"),
                cancelTitle: nil,
                confirmID: "income-ok"
            ))
        }
    }

    private var filtered: [L17Income] {
        if provider != nil { return filter == 3 ? [] : liveRows }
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

    @ViewBuilder
    private var commission: some View {
        // Commissions have no live read; the rows below are samples (proto `rev`).
        if state == "empty" || provider != nil {
            L17EmptyState(symbol: "tray", title: L17Copy("还没有分佣", "No commission yet"))
        } else {
            L17EarnList {
                L17EarnLedgerRow(
                    symbol: "flag.fill",
                    title: L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Fri"),
                    status: L17Copy("已分配", "Allocated"),
                    statusColor: CheinColor.success,
                    sub: L17Copy("12月8日", "Dec 8"),
                    value: "+8.60",
                    valueColor: CheinColor.success
                ) { session.go("club-settlement", params: ["rev": "1"]) }
                L17EarnLedgerRow(
                    symbol: L17EarnLedger.icon(1),
                    title: L17Copy("城市线索路线", "City Clue Route"),
                    status: L17Copy("待分配", "Pending"),
                    statusColor: CheinColor.warning,
                    sub: L17Copy("12月10日", "Dec 10"),
                    value: "+5.85",
                    valueColor: CheinColor.success,
                    separator: true
                ) { session.go("club-settlement", params: ["rev": "2"]) }
            }
        }
    }

    // 主办分润 (sample): `.r2a-big` 已入账分润, the tinted 联系客服提现, then 各主题结算.
    private var profit: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { session.report(L17Copy("入账口径以平台到账记录为准，已结算不等于已入账", "Credited amounts follow the platform's receipt records; settled does not mean credited")) }) {
                VStack(alignment: .leading, spacing: CheinRadius.xs * 3 / 4) {
                    L17Text(L17Copy("已入账分润", "Host share received"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                    L17EarnCountUp(target: 231.6, animated: false, prefix: "¥")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }
            .buttonStyle(L17PressStyle())
            .padding(.horizontal, L17Metric.inset)
            .l17EarnRise(0)
            Button(action: { showContact = true }) {
                Text(L17Copy("联系客服提现", "Withdraw via support").text(lang))
            }
            .buttonStyle(CheinPaperTintedButtonStyle())
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset)
            L17EarnSection(title: L17Copy("各主题结算", "By topic"))
            L17EarnList {
                L17EarnLedgerRow(
                    symbol: L17EarnLedger.icon(1),
                    tint: CheinColor.textPrimary,
                    title: L17Copy("城市线索路线", "City Clue Route"),
                    status: L17Copy("已入账", "Paid"),
                    statusColor: CheinColor.success,
                    value: "¥117.00"
                ) { session.go("club-settlement", params: ["topic": "pj1"]) }
                L17EarnLedgerRow(
                    symbol: "flag.fill",
                    tint: CheinColor.textPrimary,
                    title: L17Copy("外滩夜行 · 周五场", "Bund Night Walk · Fri"),
                    status: L17Copy("待结算", "Pending"),
                    statusColor: CheinColor.warning,
                    separator: true
                ) { session.go("club-settlement", params: ["topic": "pj5"]) }
            }
        }
        .padding(.top, L17Metric.block)
    }
}

// MARK: - earnings-analysis (分析)

struct L17Analysis: View {
    @Binding var session: L17Session
    @State private var mode = 0
    /// Each mode keeps its own selected bar, as the prototype renders one card per pane.
    @State private var picks = [5, 5]
    /// Live analysis (`L17TopicsData.l17Analysis`); nil until the first load or when no provider is registered.
    @State private var live: CheinLoad<L17LiveAnalysis>?
    @Environment(\.cheinLang) private var lang

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    private var liveValue: L17LiveAnalysis? {
        if case .some(.loaded(let value)) = live { return value }
        return nil
    }

    private var state: String {
        guard let provider else { return session.pageState }
        if !provider.l17SignedIn { return "signed-out" }
        switch live {
        case .none, .some(.loading): return "loading"
        case .some(.failed): return "error"
        case .some(.empty): return "empty"
        case .some(.loaded(let value)):
            let total = value.income.reduce(0, +) + value.withdraw.reduce(0, +)
            return total > 0 ? "normal" : "empty"
        }
    }

    private func reload() async {
        guard let provider, provider.l17SignedIn else { return }
        live = .loading
        live = await provider.l17Analysis()
    }

    private var months: [CheinCopy] {
        if let liveValue, liveValue.months.count == 6 { return liveValue.months.map { L17Live.month($0) } }
        return L17Data.months
    }

    /// (label, amount, income-detail state) — the prototype's SOURCES shape.
    private var sourceRows: [(CheinCopy, Double, String)] {
        if let liveValue {
            return liveValue.sources.filter { $0.amount > 0 }.map { source in
                (L17Live.source(source.key), source.amount, source.key == "activity" ? "brand" : "normal")
            }
        }
        return L17Data.sources
    }

    var body: some View {
        L17Screen(title: L17Copy("分析", "Insights")) {
            VStack(alignment: .leading, spacing: 0) {
                L17EarnSegment(titles: [L17Copy("收入", "Income"), L17Copy("提现", "Withdrawals")], selection: $mode, filled: true)
                    .padding(.horizontal, L17Metric.inset)
                switch state {
                case "loading":
                    L17Skeleton()
                        .l17EarnShimmer()
                        .padding(.top, L17Metric.inset)
                case "error":
                    L17ErrorState(title: L17Copy("分析没能加载", "Couldn't load insights")) {
                        if provider != nil { Task { await reload() } } else { session.pageState = "normal" }
                    }
                case "signed-out":
                    L17SignedOut(title: L17Copy("登录后查看", "Log in to view")) { session.go("login") }
                default:
                    VStack(alignment: .leading, spacing: 0) {
                        L17EarnBarCard(months: months, values: series, withdraw: mode == 1, selection: $picks[mode])
                            .id(mode)
                        if mode == 0 {
                            sources
                                .transition(.opacity)
                        } else {
                            L17EarnList {
                                L17EarnLedgerRow(
                                    symbol: "list.bullet",
                                    tint: CheinColor.textPrimary,
                                    title: L17Copy("提现记录", "Withdrawal history")
                                ) { session.go("withdraw-history") }
                            }
                            .padding(.top, L17Metric.inset)
                            .transition(.opacity)
                        }
                    }
                    .padding(.top, L17Metric.block - CheinRadius.xs / 4)
                }
            }
            .padding(.bottom, L17Metric.block)
        }
        .task { await reload() }
    }

    private var series: [Double] {
        if state == "empty" { return Array(repeating: 0, count: 6) }
        if let liveValue, liveValue.income.count == 6, liveValue.withdraw.count == 6 {
            return mode == 0 ? liveValue.income : liveValue.withdraw
        }
        return mode == 0 ? L17Data.incomeSeries : L17Data.withdrawSeries
    }

    // `R.sec(收入来源)` then the `.r2-list` of `.r2a-src` rows: 17 pt label and amount over the accent share meter.
    @ViewBuilder
    private var sources: some View {
        L17EarnSection(title: L17Copy("收入来源", "Where it came from"))
        if state == "empty" || sourceRows.isEmpty {
            L17EmptyState(symbol: "chart.bar", title: L17Copy("这个月还没有收入", "No income this month"))
        } else {
            let rows = sourceRows
            let total = Swift.max(rows.reduce(0) { $0 + $1.1 }, 0.01)
            L17EarnList {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, source in
                    Button(action: {
                        // projects.js SOURCES: push income-detail with pstate 'brand' for 活动分润.
                        session.go("income-detail", params: [:], state: source.2 == "brand" ? "brand" : "normal")
                    }) {
                        VStack(alignment: .leading, spacing: CheinRadius.xs + CheinRadius.xs / 4) {
                            HStack(alignment: .firstTextBaseline) {
                                L17Text(source.0, style: .body)
                                Spacer(minLength: L17Metric.tight)
                                Text(verbatim: "¥\(L17Data.money(source.1))")
                                    .font(.chein(.body, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                            L17EarnMeter(share: source.1 / total)
                        }
                        .padding(.vertical, L17Metric.stack + CheinRadius.xs / 4)
                        .padding(.horizontal, L17Metric.inset)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .top) {
                            if index > 0 { CheinPaperHairline(inset: L17Metric.inset) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(CheinPaperRowPress())
                    .accessibilityElement(children: .combine)
                    .accessibilityHint(Text(L17Copy("打开收益明细", "Opens earnings details").text(lang)))
                }
            }
        }
    }
}
