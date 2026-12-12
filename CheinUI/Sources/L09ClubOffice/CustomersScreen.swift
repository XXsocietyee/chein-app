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
    /// The row subtitle the prototype renders for this fixture, Chinese and English.
    let summary: CheinCopy
    /// The row's accessibility name, including the prototype's English.
    let openLabel: CheinCopy

    var showsCall: Bool { phone.zh.contains("*") }

    func matches(filter: Int, keyword: String) -> Bool {
        if filter == 1 && verified < 2 { return false }
        if filter == 2 && !isNew { return false }
        if filter == 3 && remark.zh.isEmpty { return false }
        let needle = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if needle.isEmpty { return true }
        let hay = name.zh + remark.zh + last.zh
        return hay.contains(needle)
    }
}

enum ClubFixtures {
    static let customers: [ClubCustomer] = [
        ClubCustomer(id: 41, name: CheinCopy(zh: "林夏", en: "Lin Xia"), verified: 3, pending: 0, last: CheinCopy(zh: "外滩夜行 · 霓虹拾光", en: "Bund Night Walk · Neon Glow"), day: "08-31", remark: CheinCopy(zh: "喜欢夜场，常带两位朋友", en: "Likes night sessions, often brings two friends"), phone: CheinCopy(zh: "138****5621", en: "138****5621"), tags: [CheinCopy(zh: "常客", en: "Regular"), CheinCopy(zh: "夜场", en: "Evening session")], isNew: false, summary: CheinCopy(zh: "核销 3 次 · 最近 08-31", en: "Redeem 3 times · Recent 08-31"), openLabel: CheinCopy(zh: "查看客户 林夏", en: "View customer Lin Xia")),
        ClubCustomer(id: 52, name: CheinCopy(zh: "阿柚", en: "A-You"), verified: 0, pending: 2, last: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), day: "09-02", remark: CheinCopy(zh: "", en: ""), phone: CheinCopy(zh: "139****0218", en: "139****0218"), tags: [], isNew: true, summary: CheinCopy(zh: "待核销 2 张 · 最近参加「苏州河夜航」", en: #"Awaiting redemption 2 · Recently joined " Suzhou Creek night cruise”"#), openLabel: CheinCopy(zh: "查看客户 阿柚", en: "View customer A-You")),
        ClubCustomer(id: 63, name: CheinCopy(zh: "周一一", en: "Mon Mon"), verified: 5, pending: 1, last: CheinCopy(zh: "外滩建筑线索", en: "Bund building clues"), day: "08-20", remark: CheinCopy(zh: "", en: ""), phone: CheinCopy(zh: "无号码查看权限", en: "No permission to view the number"), tags: [CheinCopy(zh: "回头客", en: "Regular")], isNew: false, summary: CheinCopy(zh: "待核销 1 张 · 最近参加「外滩建筑线索」", en: #"Awaiting redemption 1 · Recently joined " Bund building clues”"#), openLabel: CheinCopy(zh: "查看客户 周一一", en: "View customer Mon一")),
        ClubCustomer(id: 74, name: CheinCopy(zh: "未留姓名", en: "No name left"), verified: 1, pending: 0, last: CheinCopy(zh: "", en: ""), day: "07-28", remark: CheinCopy(zh: "", en: ""), phone: CheinCopy(zh: "137****8890", en: "137****8890"), tags: [], isNew: true, summary: CheinCopy(zh: "核销 1 次 · 最近 07-28", en: "Redeem 1 time · Recent 07-28"), openLabel: CheinCopy(zh: "查看客户 未留姓名", en: "View customer No name left")),
        ClubCustomer(id: 85, name: CheinCopy(zh: "Momo", en: "Momo"), verified: 2, pending: 0, last: CheinCopy(zh: "苏州河夜航", en: "Suzhou Creek night cruise"), day: "08-12", remark: CheinCopy(zh: "对坚果过敏", en: "Nut allergy"), phone: CheinCopy(zh: "186****3321", en: "186****3321"), tags: [CheinCopy(zh: "过敏提醒", en: "Allergy alert")], isNew: false, summary: CheinCopy(zh: "核销 2 次 · 最近 08-12", en: "Redeem twice · Recent 08-12"), openLabel: CheinCopy(zh: "查看客户 Momo", en: "View customer Momo"))
    ]

    static func customer(memberId: Int) -> ClubCustomer {
        customers.first { $0.id == memberId } ?? customers[0]
    }
}

struct CustomersScreen: View {
    private let filters: [CheinCopy] = [
        CheinCopy(zh: "全部", en: "All"),
        CheinCopy(zh: "回头客", en: "Regular"),
        CheinCopy(zh: "新客", en: "New customer"),
        CheinCopy(zh: "有备注", en: "Has notes")
    ]
    private let filterLabels: [CheinCopy] = [
        CheinCopy(zh: "按 全部 筛选客户", en: "按 All Filter customers"),
        CheinCopy(zh: "按 回头客 筛选客户", en: "按 Regular Filter customers"),
        CheinCopy(zh: "按 新客 筛选客户", en: "按 New customer Filter customers"),
        CheinCopy(zh: "按 有备注 筛选客户", en: "按 Has notes Filter customers")
    ]

    @State private var mode: String
    @State private var filter: Int
    @State private var keyword: String
    @State private var applied: String
    @State private var searchReady = false
    @State private var reloading = false
    @State private var reloaded = 0
    @Environment(\.office) private var office
    @Environment(\.cheinLang) private var lang

    init(state: String) {
        _mode = State(initialValue: state)
        _filter = State(initialValue: 0)
        if state == "no-match" {
            _keyword = State(initialValue: "不存在的人")
            _applied = State(initialValue: "不存在的人")
        } else {
            _keyword = State(initialValue: "")
            _applied = State(initialValue: "")
        }
    }

    private var sourceEmpty: Bool { mode == "empty" }

    private var shownFilter: Int { mode == "no-match" ? 3 : filter }

    private var visible: [ClubCustomer] {
        if sourceEmpty { return [] }
        let useFilter = mode == "no-match" ? 3 : filter
        let useKeyword = mode == "no-match" ? "不存在的人" : applied
        return ClubFixtures.customers.filter { $0.matches(filter: useFilter, keyword: useKeyword) }
    }

    var body: some View {
        OfficePage(title: CheinCopy(zh: "客户", en: "Customers")) {
            switch mode {
            case "loading":
                OfficeLoading(label: CheinCopy(zh: "正在加载客户名单", en: "Loading customer list"))
            case "missing-param":
                OfficeStatus(
                    symbol: "exclamationmark.triangle",
                    title: CheinCopy(zh: "缺少俱乐部信息", en: "Club info is missing"),
                    detail: CheinCopy(zh: "请从俱乐部页面重新进入", en: "Re-enter from the club page"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
                    primary: false,
                    hugAction: true,
                    action: { office.back() }
                )
            case "no-permission":
                OfficeStatus(
                    symbol: "lock",
                    title: CheinCopy(zh: "当前身份不能查看客户", en: "Your current role can't view customers"),
                    detail: CheinCopy(zh: "请联系主理人调整角色权限", en: "Contact the club host to adjust role permissions"),
                    actionTitle: CheinCopy(zh: "返回", en: "Back"),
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
                    action: { reloading = true }
                )
            case "offline":
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    OfficeBanner(copy: CheinCopy(zh: "网络未连接，显示的是上次缓存的内容", en: "No connection; showing content cached last time"))
                    OfficeStatus(
                        symbol: "wifi.slash",
                        title: CheinCopy(zh: "客户名单加载失败", en: "Couldn't load customer list"),
                        detail: CheinCopy(zh: "检查网络后重新加载客户名单", en: "Check your network, then reload the customer list"),
                        actionTitle: CheinCopy(zh: "重试加载", en: "Retry loading"),
                        busy: reloading,
                        hugAction: true,
                        action: { reloading = true }
                    )
                }
            default:
                list
            }
        }
        .task(id: keyword) {
            if !searchReady {
                searchReady = true
                return
            }
            let leavingPreset = mode == "no-match"
            try? await Task.sleep(nanoseconds: OfficeWait.search)
            guard !Task.isCancelled else { return }
            if leavingPreset {
                filter = 0
                mode = "normal"
            }
            applied = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        .task(id: reloading) {
            guard reloading else { return }
            try? await Task.sleep(nanoseconds: OfficeWait.save)
            guard !Task.isCancelled, reloading else { return }
            reloading = false
            reloaded += 1
            mode = "normal"
        }
        .cheinHaptic(.success, trigger: reloaded)
    }

    private var list: some View {
        let filtering = mode == "no-match" || !applied.isEmpty || filter != 0
        return VStack(alignment: .leading, spacing: 0) {
            OfficeText(
                copy: sourceEmpty
                    ? CheinCopy(zh: "0 位 · 本月新增 0", en: "0 · New this month 0")
                    : CheinCopy(zh: "5 位 · 本月新增 2", en: "5 · New this month 2"),
                style: .footnote,
                color: CheinColor.textTertiary
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)

            ScrollView(.horizontal) {
                HStack(spacing: CheinSpace.side) {
                    ForEach(Array(filters.enumerated()), id: \.offset) { index, item in
                        CheinChip(item.text(lang), isOn: shownFilter == index) {
                            chooseFilter(index)
                        }
                        .accessibilityLabel(Text(filterLabels[index].text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }

            HStack(spacing: CheinSpace.side) {
                Image(systemName: "magnifyingglass")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                TextField(CheinCopy(zh: "搜索", en: "Search").text(lang), text: $keyword)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索客户", en: "Search customers").text(lang)))
                if !keyword.isEmpty {
                    OfficeIconButton(systemName: "xmark", label: CheinCopy(zh: "清除", en: "Remove"), tint: CheinColor.textTertiary) {
                        clearFilters()
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.fieldHeight)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)

            if sourceEmpty && !filtering {
                OfficeStatus(
                    symbol: "person.2",
                    title: CheinCopy(zh: "还没有客户", en: "No customers yet"),
                    detail: CheinCopy(zh: "有人在你的俱乐部报名后，会按人汇总在这里", en: "When someone signs up for your club, it's summarized by person here")
                )
                .padding(.top, CheinSpace.side)
            } else if visible.isEmpty {
                OfficeStatus(
                    symbol: "magnifyingglass",
                    title: CheinCopy(zh: "没有符合条件的客户", en: "No matching customers"),
                    actionTitle: CheinCopy(zh: "查看全部客户", en: "View all customers"),
                    hugAction: true,
                    action: clearFilters
                )
                .padding(.top, CheinSpace.side)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(visible.enumerated()), id: \.element.id) { index, customer in
                        if index > 0 {
                            Divider()
                                .padding(.leading, CheinSpace.rowHeight)
                        }
                        OfficeSettle { customerRow(customer) }
                    }
                }
                .padding(.top, CheinSpace.side)
                OfficeText(copy: CheinCopy(zh: "没有更多了", en: "No more"), style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.side)
            }
        }
    }

    private func customerRow(_ customer: ClubCustomer) -> some View {
        Button {
            office.open(CheinLink.to("club-customer-detail") + "?memberId=\(customer.id)")
        } label: {
            HStack(alignment: .center, spacing: CheinSpace.side) {
                OfficeMark(name: customer.name.zh, diameter: CheinHit.minimum)
                VStack(alignment: .leading, spacing: CheinSpace.xsSpace) {
                    OfficeWrap(spacing: CheinSpace.xsSpace) {
                        Text(customer.name.text(lang))
                            .font(.chein(.subhead, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !customer.remark.zh.isEmpty {
                            Text(CheinCopy(zh: "备注", en: "Note").text(lang))
                                .font(.chein(.caption, weight: .semibold))
                                .foregroundStyle(CheinColor.textSecondary)
                                .padding(.horizontal, CheinRadius.s)
                                .padding(.vertical, CheinRadius.xs / 2)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                    }
                    Text(customer.summary.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(customer.remark.zh.isEmpty ? customer.phone.text(lang) : customer.remark.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(OfficePressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(customer.openLabel.text(lang)))
        .accessibilityAddTraits(.isButton)
    }

    private func chooseFilter(_ index: Int) {
        if mode == "no-match" {
            keyword = ""
            applied = ""
            mode = "normal"
        }
        filter = index
    }

    private func clearFilters() {
        filter = 0
        keyword = ""
        applied = ""
        if mode == "no-match" || mode == "empty" { mode = "normal" }
    }
}

#Preview("club-customers") {
    OfficeStateGallery(states: ["normal", "loading", "empty", "no-match", "error", "offline", "no-permission", "missing-param"]) {
        CustomersScreen(state: $0)
    }
}
