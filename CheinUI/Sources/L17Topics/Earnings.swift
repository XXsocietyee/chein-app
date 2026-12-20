import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - earnings (账户收益)

struct L17Earnings: View {
    @Binding var session: L17Session
    /// Live read (`L17TopicsData.l17Earnings`); nil until the first load or when no provider is registered.
    @State private var live: CheinLoad<L17LiveEarnings>?
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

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
                L17ErrorState(title: L17Copy("收益加载失败", "Couldn't load earnings")) {
                    if provider != nil { Task { await reload() } } else { session.pageState = "normal" }
                }
            case "signed-out":
                L17SignedOut(title: L17Copy("登录后查看账户收益", "Log in to view account earnings")) { session.go("login") }
            case "no-permission":
                L17ProjStateBox(
                    symbol: "lock.fill",
                    title: L17Copy("当前身份不能查看收益", "This account can't view earnings."),
                    actionTitle: L17Copy("返回", "Back")
                ) { session.pageState = "normal" }
            default:
                content
            }
        }
        .task { await reload() }
    }

    private func reload() async {
        guard let provider, provider.l17SignedIn else { return }
        live = .loading
        live = await provider.l17Earnings()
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
            case "pending-ok":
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
                .padding(.top, 22)
            L17EarnCountUp(target: empty ? 0 : balance, animated: state == "normal")
                .padding(.top, L17Metric.tight)
            HStack(alignment: .top, spacing: CheinSpace.titleToContent) {
                // QA-163 (OWNER-DECISIONS-1219 #5/#23/#41): 提现 opens the withdrawal page (amounts + the counterpart's
                // WeChat, no money moves), not the platform support alert. Live has no counterpart read, so no entry.
                if !L17Live.isLive {
                    action("arrow.right", L17Copy("提现", "Withdraw"), primary: true) {
                        session.go("withdraw-apply")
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
        if let liveValue {
            return liveValue.month.prefix(5).map { item in
                let row = L17Live.income(item)
                return MonthRow(id: row.id, symbol: icon(row.event), title: row.title, tag: tag(row.event), date: row.date, value: "+\(row.amount)", club: false)
            }
        }
        var rows = L17Data.income.filter(\.income).prefix(4).map { row in
            MonthRow(id: row.id, symbol: icon(row.event), title: row.title, tag: tag(row.event), date: row.date, value: "+\(row.amount)", club: false)
        }
        rows.append(MonthRow(id: "club-20481", symbol: "person.2", title: L17Copy("核销 #20481", "Redeem #20481"), tag: L17Copy("俱乐部计酬 · 待结清", "Club pay · Pending settlement"), date: L17Copy("12月3日", "Dec 3"), value: "+18.00", club: true))
        return rows
    }

    private var monthLink: CheinCopy {
        if let liveValue { return L17Copy("\(liveValue.monthZH) 全部", "\(liveValue.monthEN), all") }
        return L17Copy("12月 全部", "Dec, all")
    }

    private var withdrawableText: String {
        if let liveValue { return liveValue.withdrawable.map { L17Data.money($0) } ?? "—" }
        return L17Data.money(L17Data.withdrawable)
    }

    private var pendingText: String {
        if let liveValue { return liveValue.pending.map { L17Data.money($0) } ?? "—" }
        return "200.00"
    }

    private var month: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack {
                L17Text(L17Copy("本月收入明细", "This month's income details"), style: .title3, weight: .bold)
                Spacer(minLength: L17Metric.tight)
                Button(action: { session.go("income-detail") }) {
                    HStack(spacing: CheinRadius.xs / 4) {
                        L17Text(monthLink, style: .footnote, color: CheinColor.textTertiary)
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
                Text(title.text(lang))
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)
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
        .padding(.vertical, 10)
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private var assets: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17Text(L17Copy("我的资产", "My assets"), style: .title3, weight: .bold)
            VStack(spacing: 0) {
                if L17Live.isLive {
                    // QA-163 (OD #41): no withdrawal entry without a counterpart; the amount stays visible.
                    asset(L17Copy("可提现", "Withdrawable"), withdrawableText, "dollarsign.circle")
                } else {
                    Button(action: { session.go("withdraw-apply") }) {
                        asset(L17Copy("可提现", "Withdrawable"), withdrawableText, "dollarsign.circle")
                    }
                    .buttonStyle(L17EarnRowPress())
                }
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
                    asset(L17Copy("待结算", "Awaiting settlement"), pendingText, "clock")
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
        [L17Copy("全部", "All"), L17Copy("创作收益", "Creator earnings"), L17Copy("品牌收益", "Brand earnings"), L17Copy("主办分润", "Host revenue share")]
    }

    var body: some View {
        L17Screen(title: L17Copy("收益明细", "Earnings details")) {
            VStack(alignment: .leading, spacing: 0) {
                if session.pageState == "signed-out" {
                    // State gap (create area): income is the creator's own ledger; guests sign in first.
                    L17SignedOut(title: L17Copy("登录后查看你的收益和分佣明细", "Log in to view your earnings and commission details")) { session.go("login") }
                } else if session.pageState == "no-permission" {
                    L17ProjStateBox(
                        symbol: "lock.fill",
                        title: L17Copy("当前身份不能查看收益明细", "This account can't view earnings details"),
                        actionTitle: L17Copy("返回", "Back")
                    ) { session.pageState = "normal" }
                } else if session.pageState == "profit-denied" {
                    L17ProjStateBox(
                        symbol: "lock.fill",
                        title: L17Copy("当前身份不能查看分润", "This account can't view the revenue share"),
                        actionTitle: L17Copy("返回", "Back")
                    ) { session.pageState = "normal" }
                } else if session.pageState == "profit-error" {
                    L17ErrorState(title: L17Copy("分润数据加载失败", "Couldn't load revenue-share data")) { session.pageState = "normal" }
                } else if session.pageState == "profit-login" {
                    L17SignedOut(title: L17Copy("登录后查看主办分润", "Log in to view host revenue share")) { session.go("login") }
                } else {
                L17EarnSegment(titles: [L17Copy("收益", "Earnings"), L17Copy("分佣", "Commission")], selection: $segment)
                    .padding(.horizontal, L17Metric.inset)
                if signedOut {
                    L17SignedOut(title: L17Copy("登录后查看收益明细", "Log in to view earnings details")) { session.go("login") }
                } else if state == "error" {
                    filterBar
                    L17ErrorState(title: L17Copy("收益明细加载失败", "Couldn't load earnings details")) {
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
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .task(id: filter) { await reload() }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "income-ok" {
                session.report(L17Copy("好", "OK"))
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
        if provider != nil {
            if liveHasMore {
                L17EarnPill(title: L17Copy("加载更多", "Load more"), kind: .secondary, busy: loadingMore, compact: true) {
                    loadMoreLive()
                }
                .frame(maxWidth: .infinity)
            } else {
                L17Text(L17Copy("没有更多了", "No more"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .transition(.opacity)
            }
        } else if filter == 0 && !session.incomeLoadedMore && session.pageState != "empty" {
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

    private func badge(_ row: L17Income) -> CheinCopy {
        if row.event == 1 { return L17Copy("创", "New") }
        if row.event == 2 { return L17Copy("品", "Brand") }
        return L17Copy(String(row.title.zh.prefix(1)), String(row.title.en.prefix(1)))
    }

    @ViewBuilder
    private var commission: some View {
        // Commissions have no live read; the cards below are samples.
        if state == "empty" || provider != nil {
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
            // QA-163 (OD #23/#41): the counterpart settles withdrawals, not platform support; live has no counterpart read.
            if !L17Live.isLive {
                CheinButton(L17Copy("提现", "Withdraw").text(lang)) {
                    session.go("withdraw-apply")
                }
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
    /// Live analysis (`L17TopicsData.l17Analysis`); nil until the first load or when no provider is registered.
    @State private var live: CheinLoad<L17LiveAnalysis>?
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        L17Screen(title: L17Copy("分析", "Analytics")) {
            VStack(alignment: .leading, spacing: 0) {
                L17EarnSegment(titles: [L17Copy("收入", "Income"), L17Copy("提现", "Withdraw")], selection: $mode)
                    .padding(.horizontal, L17Metric.inset)
                switch state {
                case "loading":
                    L17Skeleton()
                        .l17EarnShimmer()
                        .padding(.top, L17Metric.inset)
                case "error":
                    L17ErrorState(title: L17Copy("分析数据加载失败", "Couldn't load analytics")) {
                        if provider != nil { Task { await reload() } } else { session.pageState = "normal" }
                    }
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
        .task { await reload() }
    }

    private var series: [Double] {
        if state == "empty" { return Array(repeating: 0, count: 6) }
        if let liveValue, liveValue.income.count == 6, liveValue.withdraw.count == 6 {
            return mode == 0 ? liveValue.income : liveValue.withdraw
        }
        return mode == 0 ? L17Data.incomeSeries : L17Data.withdrawSeries
    }

    private var selected: Int { picks[mode] }

    private var chart: some View {
        let values = series
        let peak = Swift.max(values.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 0) {
            L17Text(L17Copy("\(months[selected].zh)\(mode == 0 ? "收入" : "提现")", "\(months[selected].en) \(mode == 0 ? "income" : "withdrawals")"), style: .footnote, color: CheinColor.textTertiary)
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
                L17Text(months[index], style: .caption, weight: on ? .semibold : .regular, color: on ? CheinColor.textPrimary : CheinColor.textTertiary, alignment: .center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text(L17Copy("\(months[index].zh) \(yuan(value)) 元", "\(months[index].en) \(yuan(value)) CNY").text(lang)))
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
            if state == "empty" || sourceRows.isEmpty {
                L17Text(L17Copy("这个月还没有收入", "No income this month yet"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, L17Metric.block)
                    .padding(.bottom, L17Metric.tight)
            } else {
                let rows = sourceRows
                let total = Swift.max(rows.reduce(0) { $0 + $1.1 }, 0.01)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, source in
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
