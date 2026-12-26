import CheinRoute
import CheinDesign
import SwiftUI

struct ClubCustomer: Identifiable {
    let id: Int
    let name: CheinCopy
    let verified: Int
    let pending: Int
    let last: CheinCopy
    let day: String
    var remark: CheinCopy
    let phone: CheinCopy
    var tags: [CheinCopy]
    let isNew: Bool
    /// The row subtitle the prototype renders for this fixture (`B.custMeta`), Chinese and English.
    let summary: CheinCopy
    /// The row's accessibility name, including the prototype's English.
    let openLabel: CheinCopy
    /// A row read from the server (wave 2): no sample avatar, and the server decides whether 拨打 is offered.
    var live: Bool = false
    var liveCallable: Bool = false
    /// The server's picture of a live customer (the mark shows the initial without one).
    var avatarURL: String? = nil

    var showsCall: Bool { live ? liveCallable : phone.zh.contains("*") }

    /// The fixture's own `avatar` (clubs-b/00-shared.js `B.customers`); 未留姓名 has none and shows its initial.
    /// Live rows show the initial (the lane's picture view reads bundled prototype art only).
    var avatar: String {
        if live { return "" }
        switch id {
        case 41: return OfficeAvatar.all[0]
        case 52: return OfficeAvatar.all[1]
        case 63: return OfficeAvatar.all[2]
        case 85: return OfficeAvatar.all[3]
        default: return ""
        }
    }

    /// `custList` in club-ops.js: 回头客 = verified ≥ 2, 新客 = isNew, 有备注 = has a remark; the keyword
    /// matches name + remark + last event (Chinese source text, like the prototype).
    func matches(filter: Int, keyword: String) -> Bool {
        if filter == 1 && verified < 2 { return false }
        if filter == 2 && !isNew { return false }
        if filter == 3 && remark.zh.isEmpty { return false }
        let needle = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if needle.isEmpty { return true }
        let hay = name.zh + remark.zh + last.zh
        if hay.contains(needle) { return true }
        // English mode searches the English names too, so a typed "Momo" or "Lin" still finds the row.
        let hayEn = (name.en + " " + remark.en + " " + last.en).lowercased()
        return hayEn.contains(needle.lowercased())
    }
}

enum ClubFixtures {
    #if DEBUG
    /// Preview / prototype-lane samples only (no provider registered). Release builds carry none.
    static let customers: [ClubCustomer] = [
        ClubCustomer(id: 41, name: CheinCopy(zh: "林夏", en: "Lin Xia"), verified: 3, pending: 0, last: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), day: "08-31", remark: CheinCopy(zh: "喜欢夜场，常带两位朋友", en: "Likes night sessions, often brings two friends"), phone: CheinCopy(zh: "138****5621", en: "138****5621"), tags: [CheinCopy(zh: "带朋友", en: "Brings friends"), CheinCopy(zh: "夜场", en: "Evening session")], isNew: false, summary: CheinCopy(zh: "核销 3 次 · 最近 08-31", en: "Redeemed 3 times · Last 08-31"), openLabel: CheinCopy(zh: "查看客户 林夏", en: "View customer Lin Xia")),
        ClubCustomer(id: 52, name: CheinCopy(zh: "阿柚", en: "A-You"), verified: 0, pending: 2, last: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), day: "09-02", remark: CheinCopy(zh: "", en: ""), phone: CheinCopy(zh: "139****0218", en: "139****0218"), tags: [], isNew: true, summary: CheinCopy(zh: "待核销 2 张 · 最近参加「苏州河夜航」", en: "2 awaiting redemption · Last joined “Suzhou Creek night cruise”"), openLabel: CheinCopy(zh: "查看客户 阿柚", en: "View customer A-You")),
        ClubCustomer(id: 63, name: CheinCopy(zh: "周一一", en: "Mon Mon"), verified: 5, pending: 1, last: CheinCopy(zh: "外滩建筑线索", en: "Bund building clues"), day: "08-20", remark: CheinCopy(zh: "", en: ""), phone: CheinCopy(zh: "无号码查看权限", en: "No permission to view the number"), tags: [CheinCopy(zh: "回头客", en: "Regular")], isNew: false, summary: CheinCopy(zh: "待核销 1 张 · 最近参加「外滩建筑线索」", en: "1 awaiting redemption · Last joined “Bund building clues”"), openLabel: CheinCopy(zh: "查看客户 周一一", en: "View customer Mon Mon")),
        ClubCustomer(id: 74, name: CheinCopy(zh: "未留姓名", en: "No name left"), verified: 1, pending: 0, last: CheinCopy(zh: "", en: ""), day: "07-28", remark: CheinCopy(zh: "", en: ""), phone: CheinCopy(zh: "137****8890", en: "137****8890"), tags: [], isNew: true, summary: CheinCopy(zh: "核销 1 次 · 最近 07-28", en: "Redeemed once · Last 07-28"), openLabel: CheinCopy(zh: "查看客户 未留姓名", en: "View customer No name left")),
        ClubCustomer(id: 85, name: CheinCopy(zh: "Momo", en: "Momo"), verified: 2, pending: 0, last: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), day: "08-12", remark: CheinCopy(zh: "对坚果过敏", en: "Nut allergy"), phone: CheinCopy(zh: "186****3321", en: "186****3321"), tags: [CheinCopy(zh: "过敏提醒", en: "Allergy alert")], isNew: false, summary: CheinCopy(zh: "核销 2 次 · 最近 08-12", en: "Redeemed twice · Last 08-12"), openLabel: CheinCopy(zh: "查看客户 Momo", en: "View customer Momo"))
    ]
    #else
    static let customers: [ClubCustomer] = []
    #endif

    static func customer(memberId: Int) -> ClubCustomer {
        customers.first { $0.id == memberId } ?? customers.first ?? blank(memberId: memberId)
    }

    /// No sample to fall back to: an empty row (no name, no number) until a live read fills it.
    static func blank(memberId: Int) -> ClubCustomer {
        let none = CheinCopy(zh: "", en: "")
        return ClubCustomer(id: memberId, name: none, verified: 0, pending: 0, last: none, day: "", remark: none,
                            phone: none, tags: [], isNew: false, summary: none, openLabel: none, live: true)
    }
}

/// `club-customers` (客户): count line, filter chips, debounced search, staggered customer rows,
/// and the empty / no-match / error / offline / no-permission / missing-param boxes.
struct CustomersScreen: View {
    private static let noMatchKeyword = "不存在的人"

    private let filters: [CheinCopy] = [
        CheinCopy(zh: "全部", en: "All"),
        CheinCopy(zh: "回头客", en: "Regular"),
        CheinCopy(zh: "新客", en: "New customer"),
        CheinCopy(zh: "有备注", en: "Has notes")
    ]

    @State private var mode: String
    @State private var filter: Int
    @State private var keyword: String
    @State private var applied: String
    /// The filter and keyword the rows on screen were read for (a failed read keeps only rows of the same list).
    @State private var rowsKey: String?
    @State private var searchReady = false
    @State private var reloading = false
    @State private var reloaded = 0
    @FocusState private var searchFocused: Bool
    /// Live rows (server-filtered); nil while the page shows the prototype samples.
    @State private var liveRows: [ClubCustomer]?
    @State private var liveTotal = 0
    @State private var liveMonthNew = 0
    @State private var liveHasMore = false
    @State private var livePage = 1
    /// Raised when page 1 replaces the rows: a later page asked before that belongs to the old list.
    @State private var liveList = 0
    @State private var liveLoadingMore = false
    @State private var liveMoreFailed = false
    @State private var liveClubID: Int?
    @State private var liveRun = 0
    @State private var signingIn = false
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang
    @Environment(\.officeParams) private var params
    @Environment(\.dynamicTypeSize) private var typeSize

    init(state: String) {
        _mode = State(initialValue: state)
        _filter = State(initialValue: 0)
        if state == "no-match" {
            _keyword = State(initialValue: CustomersScreen.noMatchKeyword)
            _applied = State(initialValue: CustomersScreen.noMatchKeyword)
        } else {
            _keyword = State(initialValue: "")
            _applied = State(initialValue: "")
        }
    }

    private var sourceEmpty: Bool {
        if let liveRows { return liveRows.isEmpty && filter == 0 && applied.isEmpty }
        return mode == "empty" || ClubFixtures.customers.isEmpty
    }

    @MainActor private var isLive: Bool { L09Live.data != nil && L09CustomersLive.data != nil }

    /// A live read reruns for every filter or applied keyword (the server filters), and for a retry.
    private var liveKey: String { "\(liveRun)|\(filter)|\(applied)" }
    private var shownRowsKey: String { "\(filter)|\(applied)" }
    /// Rows of the list being read are on screen.
    private var shownRowsCurrent: Bool { liveRows != nil && rowsKey == shownRowsKey && mode == "normal" }

    /// The no-match state is the prototype's preset `{ filter: 3, kw: '不存在的人' }`.
    private var shownFilter: Int { mode == "no-match" ? 3 : filter }

    private var shownKeyword: String { mode == "no-match" ? CustomersScreen.noMatchKeyword : applied }

    private var visible: [ClubCustomer] {
        if let liveRows { return liveRows }
        // Live before the first read lands: no rows (the body shows loading), never the samples.
        if isLive || sourceEmpty { return [] }
        return ClubFixtures.customers.filter { $0.matches(filter: shownFilter, keyword: shownKeyword) }
    }

    /// Every filter or keyword change re-renders the list in the prototype (`B.rr`), replaying the row entrance.
    private var listKey: String {
        "\(mode)|\(shownFilter)|\(shownKeyword)"
    }

    var body: some View {
        OfficePage(
            title: CheinCopy(zh: "客户", en: "Customers"),
            onRefresh: refreshAction
        ) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载客户名单", en: "Loading customer list"))
            case "signed-out":
                L09SignedOutStatus(
                    detail: CheinCopy(zh: "请登录后查看俱乐部信息", en: "Sign in to view this club"),
                    onSignIn: { signingIn = true }
                )
            case "missing-param":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "链接已失效", en: "Link has expired"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "当前身份不能查看客户", en: "Your current role can't view customers"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "error":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "客户名单加载失败", en: "Couldn't load customer list"),
                    detail: CheinCopy(zh: "客户名单暂时不可用", en: "Customer list is temporarily unavailable"),
                    actionTitle: CheinCopy(zh: "重试加载", en: "Retry loading"),
                    busy: reloading,
                    hugAction: true,
                    action: retry
                )
            case "offline":
                VStack(alignment: .leading, spacing: 0) {
                    // Only the prototype has a cached copy to keep showing.
                    if !isLive {
                        OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    }
                    OfficeStatus(
                        symbol: "wifi.slash",
                        title: CheinCopy(zh: "客户名单加载失败", en: "Couldn't load customer list"),
                        detail: CheinCopy(zh: "检查网络后重新加载客户名单", en: "Check your network, then reload the customer list"),
                        actionTitle: CheinCopy(zh: "重试加载", en: "Retry loading"),
                        busy: reloading,
                        hugAction: true,
                        action: retry
                    )
                }
            default:
                if isLive, liveRows == nil {
                    // Live: never flash the sample customers before the first read lands.
                    OfficeLoading(label: CheinCopy(zh: "正在加载客户名单", en: "Loading customer list"))
                } else {
                    list
                }
            }
        }
        .task(id: keyword) {
            if !searchReady {
                searchReady = true
                return
            }
            // 300 ms debounce, like the prototype's input listener.
            try? await Task.sleep(nanoseconds: OfficeWait.search)
            guard !Task.isCancelled else { return }
            applyKeyword()
        }
        .task(id: liveKey) { await loadLive() }
        .officeSheet(isPresented: $signingIn, kind: .tall, onDismiss: { liveRun += 1 }) {
            signInSheet
        }
        .task(id: reloading) {
            guard reloading else { return }
            if isLive {
                reloading = false
                liveRun += 1
                return
            }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, reloading else { return }
            reloading = false
            reloaded += 1
            mode = "normal"
        }
        .cheinHaptic(.success, trigger: reloaded)
    }

    private var list: some View {
        let filtering = mode == "no-match" || !shownKeyword.isEmpty || shownFilter != 0
        let rows = visible
        return VStack(alignment: .leading, spacing: 0) {
            OfficeText(
                copy: liveRows != nil
                    ? CheinCopy(zh: "\(liveTotal) 位 · 本月新增 \(liveMonthNew)", en: "\(cheinCount(liveTotal, "person", "people")) · \(liveMonthNew) new this month")
                    : sourceEmpty
                    ? CheinCopy(zh: "0 位 · 本月新增 0", en: "0 people · 0 new this month")
                    : CheinCopy(zh: "\(ClubFixtures.customers.count) 位 · 本月新增 2", en: "\(ClubFixtures.customers.count) people · 2 new this month"),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)

            // `.searchf` (margin 0 20 12) then the `.cyt-segmented` filter.
            searchField
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.s)

            chips

            Group {
                if sourceEmpty && !filtering {
                    OfficeStatus(
                        symbol: "person.2",
                        title: CheinCopy(zh: "还没有客户", en: "No customers yet")
                    )
                } else if rows.isEmpty {
                    OfficeStatus(
                        symbol: "magnifyingglass",
                        title: CheinCopy(zh: "没有符合条件的客户", en: "No matching customers"),
                        actionTitle: CheinCopy(zh: "查看全部客户", en: "View all customers"),
                        hugAction: true,
                        action: clearFilters
                    )
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        // `#clubs-b-cu-list.clubs-b-card` (margin-top 16).
                        L09SettlementCard {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, customer in
                                customerRow(customer)
                                    .overlay(alignment: .top) {
                                        if index > 0 {
                                            Rectangle()
                                                .fill(CheinColor.separator)
                                                .frame(height: 0.5)
                                                .padding(.leading, CheinSpace.side + CheinHit.minimum + CheinRadius.s)
                                        }
                                    }
                                    .modifier(L09CustomersEnter(index: index))
                                    .onAppear {
                                        guard liveRows != nil, index == rows.count - 1, liveHasMore, !liveMoreFailed else { return }
                                        Task { await loadMore() }
                                    }
                            }
                        }
                        .padding(.top, CheinSpace.side)
                        listFooter
                    }
                }
            }
            .id(listKey)
        }
    }

    /// A live list with more pages shows its paging state; a finished list ends at the card, as in the prototype.
    @ViewBuilder private var listFooter: some View {
        if liveRows != nil && liveLoadingMore {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .padding(.top, CheinSpace.xsSpace)
        } else if liveRows != nil && liveMoreFailed {
            Button {
                Task { await loadMore() }
            } label: {
                OfficeText(copy: CheinCopy(zh: "加载失败，点击重试", en: "Couldn't load more. Tap to retry"), style: .caption,
                           color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(OfficePressStyle())
        }
    }

    @MainActor @ViewBuilder private var signInSheet: some View {
        if let live = L09Live.data {
            live.l09SignInView()
        }
    }

    /// Pull to refresh for the whole life of a live page (never switched by a mode, which would rebuild the page).
    @MainActor private var refreshAction: (@MainActor () async -> Void)? {
        guard isLive else { return nil }
        return { await loadLive() }
    }

    /// First page of the live list (and every filter / keyword / retry change). Rows on screen stay while it reads.
    @MainActor private func loadLive() async {
        guard let base = L09Live.data, let data = L09CustomersLive.data else { return }
        guard base.l09SignedIn else {
            mode = "signed-out"
            return
        }
        if liveRows == nil { mode = "loading" }
        if liveClubID == nil {
            let club: CheinLoad<Int> = await L09ClubResolve.clubID(params, live: base)
            guard !Task.isCancelled else { return }
            switch club {
            case .loaded(let id):
                liveClubID = id
            case .failed(let message):
                if L09RefreshKeep.keepsPage(message, shown: shownRowsCurrent) {
                    office.report(L09RefreshKeep.failed, .error)
                    return
                }
                mode = L09ClubResolve.state(for: message)
                return
            case .empty:
                mode = "missing-param"
                return
            case .loading:
                return
            }
        }
        guard let clubID = liveClubID else { return }
        let code: String = L09CustomersLive.filterCodes[min(max(filter, 0), L09CustomersLive.filterCodes.count - 1)]
        // A pull runs outside the filter's task: its answer is for the filter and keyword it was asked with.
        let asked: String = shownRowsKey
        let result: CheinLoad<L09LiveCustomerPage> = await data.l09Customers(clubID: clubID, filter: code, keyword: applied, pageNum: 1)
        guard !Task.isCancelled, asked == shownRowsKey else { return }
        switch result {
        case .loading:
            return
        case .empty:
            liveRows = []
            liveList += 1
            liveTotal = 0
            liveMonthNew = 0
            liveHasMore = false
            livePage = 1
            liveMoreFailed = false
            rowsKey = shownRowsKey
            mode = "normal"
        case .failed(let message):
            if L09RefreshKeep.keepsPage(message, shown: shownRowsCurrent) {
                office.report(L09RefreshKeep.failed, .error)
                return
            }
            mode = L09ClubResolve.state(for: message)
        case .loaded(let page):
            liveRows = page.rows.map { (row: L09LiveCustomer) -> ClubCustomer in L09CustomersLive.customer(row) }
            liveList += 1
            liveTotal = page.total
            liveMonthNew = page.monthNew
            liveHasMore = page.hasMore
            livePage = 1
            liveMoreFailed = false
            rowsKey = shownRowsKey
            if mode != "normal" { reloaded += 1 }
            mode = "normal"
        }
    }

    /// The next server page, appended without duplicates (the old list's onReachBottom).
    @MainActor private func loadMore() async {
        guard let data = L09CustomersLive.data, let clubID = liveClubID, let current = liveRows,
              liveHasMore, !liveLoadingMore else { return }
        let key: String = liveKey
        let list: Int = liveList
        let next: Int = livePage + 1
        let code: String = L09CustomersLive.filterCodes[min(max(filter, 0), L09CustomersLive.filterCodes.count - 1)]
        liveLoadingMore = true
        liveMoreFailed = false
        let result: CheinLoad<L09LiveCustomerPage> = await data.l09Customers(clubID: clubID, filter: code, keyword: applied, pageNum: next)
        liveLoadingMore = false
        guard key == liveKey, list == liveList else { return }
        switch result {
        case .loading:
            return
        case .empty:
            liveHasMore = false
        case .failed:
            liveMoreFailed = true
        case .loaded(let page):
            let seen: Set<Int> = Set(current.map { (row: ClubCustomer) -> Int in row.id })
            let fresh: [ClubCustomer] = page.rows
                .filter { (row: L09LiveCustomer) -> Bool in !seen.contains(row.id) }
                .map { (row: L09LiveCustomer) -> ClubCustomer in L09CustomersLive.customer(row) }
            liveRows = current + fresh
            liveTotal = page.total
            liveMonthNew = page.monthNew
            livePage = next
            liveHasMore = page.hasMore && !fresh.isEmpty
        }
    }

    /// `.seg.cyt.cyt-segmented` 全部 · 回头客 · 新客 · 有备注 (the kit's skinned segmented control).
    private var chips: some View {
        CheinPaperSegmented(filters.map { $0.text(lang) }, selected: shownFilter) { index in
            chooseFilter(index)
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(Text(CheinCopy(zh: "筛选客户", en: "Filter customers").text(lang)))
    }

    private var searchField: some View {
        HStack(spacing: CheinSpace.xsSpace) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textTertiary)
                .accessibilityHidden(true)
            TextField(CheinCopy(zh: "搜索", en: "Search").text(lang), text: $keyword)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .focused($searchFocused)
                .onSubmit { applyKeyword() }
                .accessibilityLabel(Text(CheinCopy(zh: "搜索客户", en: "Search customers").text(lang)))
            if !keyword.isEmpty {
                // The kit's ⓧ clear glyph (`fk-clear`): clears the keyword and the filter (`cuClear`).
                Button(action: clearFilters) {
                    CheinClearGlyph()
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(OfficePressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Clear").text(lang)))
                .transition(.opacity)
            }
        }
        .padding(.leading, CheinRadius.s + 2)
        .padding(.trailing, keyword.isEmpty ? CheinRadius.s + 2 : 0)
        .frame(minHeight: CheinHit.minimum + CheinRadius.xs / 2)
        .background(CheinColor.secondaryFill, in: Capsule())
        .animation(CheinMotion.glass, value: keyword.isEmpty)
    }

    /// `.clubs-b-member` row (min 72): mark 44, name, one-line `B.custMeta`, then 待核销 / 备注 and the chevron.
    private func customerRow(_ customer: ClubCustomer) -> some View {
        let remark: CheinCopy = L09CustomersLive.remark(customer, saved: office.customerRemark(customer.id))
        return Button {
            searchFocused = false
            office.open(customer.live
                ? L09CustomersLive.detailLink(memberID: customer.id, clubID: liveClubID)
                : CheinLink.to("club-customer-detail") + "?memberId=\(customer.id)")
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                OfficeMark(name: customer.name.zh, diameter: CheinHit.minimum, avatar: customer.avatar, remote: customer.avatarURL)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(customer.name.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Text(customer.summary.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if customer.pending > 0 {
                    L09Dot(tone: CheinColor.warning, word: CheinCopy(zh: "待核销", en: "To redeem"))
                } else if !remark.zh.isEmpty {
                    L09Dot(tone: CheinColor.textTertiary, word: CheinCopy(zh: "备注", en: "Note"))
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L09SettlementRowPress())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(customer.openLabel.text(lang)))
        .accessibilityValue(Text(customer.summary.text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private func retry() {
        guard !reloading else { return }
        reloading = true
    }


    private func applyKeyword() {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        // Typing over the no-match preset drops back to the live list (`B.rr('normal')`); the preset's 有备注 chip goes with it.
        if mode == "no-match" {
            guard trimmed != CustomersScreen.noMatchKeyword else { return }
            filter = 0
            mode = "normal"
        }
        applied = trimmed
    }

    private func chooseFilter(_ index: Int) {
        if mode == "no-match" {
            keyword = ""
            applied = ""
            mode = "normal"
        }
        filter = index
    }

    /// `cuClear`: resets the chip and the keyword; leaves the no-match / empty previews for the live list.
    private func clearFilters() {
        filter = 0
        keyword = ""
        applied = ""
        if mode == "no-match" || mode == "empty" { mode = "normal" }
    }
}

/// The prototype's `.clubs-b-ins` entrance: rows drop in from 8 pt above at 98 % scale, 40 ms apart.
fileprivate struct L09CustomersEnter: ViewModifier {
    let index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.98)
            .offset(y: shown || reduceMotion ? 0 : -CheinRadius.xs)
            .onAppear {
                let delay = Double(min(index, 12)) * 0.04
                withAnimation(reduceMotion ? CheinMotion.glass : CheinMotion.push.delay(delay)) {
                    shown = true
                }
            }
    }
}

#Preview("club-customers") {
    OfficeStateGallery(states: ["normal", "loading", "empty", "no-match", "error", "offline", "no-permission", "missing-param", "signed-out"]) {
        CustomersScreen(state: $0)
    }
}
