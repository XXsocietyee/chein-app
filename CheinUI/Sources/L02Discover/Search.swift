import SwiftUI
import CheinDesign

struct L02Search: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @State private var confirmClear = false
    @State private var showFilter = false
    @State private var pickedCat = ""

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer()
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L02LargeTitle(title: L02Copy.search.text(lang))
                    HStack(spacing: CheinSpace.cardGap) {
                        HStack(spacing: CheinSpace.side) {
                            Image(systemName: "magnifyingglass")
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textSecondary)
                            TextField(CheinCopy(zh: "搜索主题、活动、店铺", en: "Search themes, events, shops").text(lang), text: $query)
                                .font(.chein(.body))
                                .foregroundStyle(CheinColor.textPrimary)
                                .onSubmit { go(query) }
                            if !query.isEmpty {
                                L02IconButton(system: "xmark", label: CheinCopy(zh: "清除", en: "Clear")) { query = "" }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.fieldHeight)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                        L02IconButton(system: "line.3.horizontal.decrease", label: L02Copy.filter) { showFilter = true }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if state != "no-history", !session.history.isEmpty {
                        HStack {
                            Text(CheinCopy(zh: "搜索历史", en: "Search history").text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Spacer()
                            L02TextButton(title: CheinCopy(zh: "清空", en: "Clear").text(lang)) { confirmClear = true }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        chips(session.history.map { CheinCopy(zh: $0, en: $0) }) { go($0.zh) }
                    }
                    Text(CheinCopy(zh: "推荐搜索", en: "Suggested searches").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                    chips(L02SearchData.hot) { go($0.text(lang)) }
                    if state != "no-category" {
                        Text(CheinCopy(zh: "类别", en: "Category").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                        if state == "loading" {
                            L02Skeleton().padding(.horizontal, CheinSpace.side)
                            L02Skeleton().padding(.horizontal, CheinSpace.side)
                        } else if state == "error" {
                            L02Banner(text: CheinCopy(zh: "类别加载失败", en: "Couldn’t load categories").text(lang), actionTitle: L02Copy.retry.text(lang)) {
                                session.replaceState("normal")
                            }
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                                ForEach(Array(L02SearchData.categories.enumerated()), id: \.offset) { _, cat in
                                    Button {
                                        pickedCat = cat.0.zh
                                        go(cat.0.text(lang))
                                    } label: {
                                        HStack(spacing: CheinSpace.side) {
                                            Image(systemName: cat.1)
                                                .font(.chein(.body))
                                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                                .background(pickedCat == cat.0.zh ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                                                .foregroundStyle(pickedCat == cat.0.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                                            Text(cat.0.text(lang))
                                                .font(.chein(.body, weight: .semibold))
                                                .foregroundStyle(pickedCat == cat.0.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                                                .l02Wrap()
                                            Spacer(minLength: 0)
                                        }
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinSpace.fieldHeight)
                                        .background(pickedCat == cat.0.zh ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                    }
                    CheinButton(CheinCopy(zh: "在地图上找", en: "Find on map").text(lang), kind: .secondary) {
                        session.open("search-map")
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
            if confirmClear {
                L02ConfirmCard(
                    title: CheinCopy(zh: "清空搜索历史？", en: "Clear search history?").text(lang),
                    message: CheinCopy(zh: "只清除这台设备上最近 10 条搜索记录。", en: "Only clears the 10 most recent searches on this device.").text(lang),
                    confirm: CheinCopy(zh: "清空", en: "Clear").text(lang),
                    cancel: L02Copy.cancel.text(lang),
                    onConfirm: {
                        session.history = []
                        confirmClear = false
                        session.replaceState("no-history")
                        session.say(CheinCopy(zh: "已清空搜索历史", en: "Search history cleared"), lang)
                    },
                    onCancel: { confirmClear = false }
                )
            }
            if showFilter {
                L02FilterSheet(map: false, onClose: { showFilter = false }) {
                    session.keyword = query
                    session.open("search-results")
                    showFilter = false
                }
            }
        }
        .l02Screen()
    }

    private func chips(_ items: [CheinCopy], go: @escaping (CheinCopy) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinSpace.cardGap) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    L02ChipButton(title: item.text(lang), isOn: false) { go(item) }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func go(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(L02Copy.needKeyword, lang)
            return
        }
        session.history.removeAll { $0 == trimmed }
        session.history.insert(trimmed, at: 0)
        if session.history.count > 10 { session.history = Array(session.history.prefix(10)) }
        session.keyword = trimmed
        session.filter = L02Filter()
        session.open("search-results", state: blank(trimmed) ? "empty" : "loading")
    }

    private func blank(_ word: String) -> Bool {
        let v = word.lowercased()
        return v == "zzz" || v == "xyz" || v == "无"
    }
}

struct L02SearchResults: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @State private var tab = "all"
    @State private var extra: [L02Result] = []
    @State private var failedMore = false
    @State private var phase = ""

    private var live: String { phase.isEmpty ? state : phase }

    private var base: [L02Result] {
        let source = L02Results.all + extra
        let filtered = live == "club-denied" ? source.filter { $0.type != "club" } : source
        return filtered.filter { L02Results.matches($0, filter: session.filter, keyword: query) }
    }

    private var tabs: [(String, String)] {
        var rows = [("all", L02Copy.all.text(lang))]
        let names: [(String, CheinCopy)] = [
            ("topic", .init(zh: "主题", en: "Themes")),
            ("activity", .init(zh: "活动", en: "Events")),
            ("template", .init(zh: "玩法模板", en: "Gameplay templates")),
            ("post", .init(zh: "帖文", en: "Posts")),
            ("club", .init(zh: "俱乐部", en: "Club")),
            ("merchant", .init(zh: "商家", en: "Merchant"))
        ]
        for pair in names {
            let count = base.filter { $0.type == pair.0 }.count
            if count > 0 { rows.append((pair.0, "\(pair.1.text(lang)) \(count)")) }
        }
        return rows
    }

    private var shown: [L02Result] {
        let ordered = session.filter.recent ? base : base.reversed()
        if tab == "all" { return ordered }
        return ordered.filter { $0.type == tab }
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer()
                    }
                    .padding(.horizontal, CheinSpace.side)
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(CheinColor.textSecondary)
                        TextField(CheinCopy(zh: "搜索主题、活动、店铺", en: "Search themes, events, shops").text(lang), text: $query)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .onSubmit { submit() }
                        L02IconButton(system: "xmark", label: CheinCopy(zh: "清除", en: "Clear")) {
                            query = ""
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    if session.filter.isNarrow {
                        L02ChipButton(title: session.filter.summary(lang), isOn: true) {}
                            .padding(.horizontal, CheinSpace.side)
                    }
                    if live != "loading", live != "error" {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                ForEach(tabs, id: \.0) { item in
                                    L02ChipButton(title: item.1, isOn: tab == item.0) { tab = item.0 }
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                    }
                    bodyContent
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .l02Screen()
        .onAppear {
            if query.isEmpty { query = state == "empty" ? "zzz" : session.keyword }
            failedMore = state == "load-more-error"
            if state == "loading" {
                Task {
                    try? await Task.sleep(nanoseconds: L02Timing.toast)
                    phase = blank(query) ? "empty" : "normal"
                }
            }
        }
    }

    @ViewBuilder
    private var bodyContent: some View {
        if live == "loading" {
            L02Skeleton().padding(.horizontal, CheinSpace.side)
            L02Skeleton().padding(.horizontal, CheinSpace.side)
            L02Skeleton().padding(.horizontal, CheinSpace.side)
        } else if live == "error" {
            L02StateBox(title: CheinCopy(zh: "没能完成搜索", en: "Couldn't complete the search").text(lang), detail: L02Copy.net.text(lang), action: { phase = "normal" }, actionTitle: L02Copy.retry.text(lang))
        } else if live == "empty" || shown.isEmpty {
            L02StateBox(
                title: CheinCopy(zh: "没有找到", en: "Not found").text(lang),
                detail: CheinCopy(zh: "没有和「\(query)」相关的主题、活动、帖文、俱乐部或商家", en: "Nothing about “\(query)” in themes, events, posts, clubs, or shops").text(lang),
                action: { session.pop() },
                actionTitle: CheinCopy(zh: "换个关键词", en: "Try another keyword").text(lang),
                primary: false
            )
        } else {
            if live == "club-denied" {
                L02Banner(text: CheinCopy(zh: "俱乐部搜索暂不可用，其余结果正常显示", en: "Club search is unavailable; other results show normally").text(lang))
            }
            ForEach(shown) { item in
                resultRow(item)
            }
            if failedMore {
                L02Banner(text: CheinCopy(zh: "这一页没有加载出来", en: "This page didn't load").text(lang), actionTitle: CheinCopy(zh: "重试本页", en: "Retry this page").text(lang)) {
                    extra = L02Results.more
                    failedMore = false
                    session.say(L02Copy.noMore, lang)
                }
            } else if extra.isEmpty {
                CheinButton(CheinCopy(zh: "加载更多", en: "Load more").text(lang), kind: .secondary) {
                    extra = L02Results.more
                    session.say(L02Copy.noMore, lang)
                }
                .padding(.horizontal, CheinSpace.side)
                L02TextButton(title: CheinCopy(zh: "重新搜索", en: "Search again").text(lang)) {
                    phase = "loading"
                    Task {
                        try? await Task.sleep(nanoseconds: L02Timing.toast)
                        phase = blank(query) ? "empty" : "normal"
                    }
                }
                .frame(maxWidth: .infinity)
            } else {
                Text(L02Copy.noMore.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func resultRow(_ item: L02Result) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Button { session.open(item.page) } label: {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Text(item.label.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                    Text(item.title.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l02Wrap()
                    Text(item.detail.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    if !item.tags.isEmpty {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(item.tags, id: \.zh) { tag in
                                Text(tag.text(lang))
                                    .font(.chein(.caption))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .padding(.horizontal, CheinSpace.side)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if item.type == "merchant" {
                CheinButton(CheinCopy(zh: "到店权益", en: "In-store benefits").text(lang), kind: .secondary) {
                    session.open("poi-detail")
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }

    private func submit() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(L02Copy.needKeyword, lang)
            return
        }
        session.keyword = trimmed
        phase = "loading"
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            phase = blank(trimmed) ? "empty" : "normal"
            tab = "all"
        }
    }

    private func blank(_ word: String) -> Bool {
        let v = word.lowercased()
        return v == "zzz" || v == "xyz" || word == "无"
    }
}

struct L02FilterSheet: View {
    let map: Bool
    let onClose: () -> Void
    let onSearch: () -> Void
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var draft = L02Filter()
    @State private var picking: String?

    var body: some View {
        ZStack {
            L02Cover(title: L02Copy.filter.text(lang), onClose: onClose) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    if map {
                        Text(CheinCopy(zh: "商家发现", en: "Discover merchants").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinSpace.cardGap) {
                                L02ChipButton(title: CheinCopy(zh: "全部品类", en: "All categories").text(lang), isOn: draft.category.isEmpty) {
                                    draft.category = ""
                                }
                                ForEach(["咖啡", "餐饮", "书店", "文创", "酒吧", "展览"], id: \.self) { name in
                                    L02ChipButton(title: name, isOn: draft.category == name) { draft.category = name }
                                }
                            }
                        }
                        CheinField(CheinCopy(zh: "探索标签", en: "Exploration tags").text(lang), text: $draft.tag)
                        CheinField(CheinCopy(zh: "城市角色", en: "City characters").text(lang), text: $draft.role)
                    }
                    Text(L02Copy.today.text(lang) == "Today" ? CheinCopy(zh: "日期", en: "Date").text(lang) : CheinCopy(zh: "日期", en: "Date").text(lang))
                        .font(.chein(.body, weight: .semibold))
                    HStack(spacing: CheinSpace.cardGap) {
                        L02ChipButton(title: L02Copy.today.text(lang), isOn: draft.date == "1") { draft.date = draft.date == "1" ? "" : "1" }
                        L02ChipButton(title: L02Copy.tomorrow.text(lang), isOn: draft.date == "2") { draft.date = draft.date == "2" ? "" : "2" }
                        L02ChipButton(title: L02Copy.pickDate.text(lang), isOn: draft.date == "3") { draft.date = draft.date == "3" ? "" : "3" }
                    }
                    if draft.date == "3" {
                        HStack(spacing: CheinSpace.cardGap) {
                            L02TextButton(title: draft.start.isEmpty ? CheinCopy(zh: "开始日期", en: "Start date").text(lang) : draft.start) { picking = "start" }
                            L02TextButton(title: draft.end.isEmpty ? CheinCopy(zh: "结束日期", en: "End date").text(lang) : draft.end) { picking = "end" }
                        }
                    }
                    Text(L02Copy.price.text(lang))
                        .font(.chein(.body, weight: .semibold))
                    Text(CheinCopy(zh: "价格区间：¥\(draft.minPrice) - ¥\(draft.maxPrice)", en: "Price range: ¥\(draft.minPrice)–¥\(draft.maxPrice)").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                    HStack(spacing: CheinSpace.cardGap) {
                        L02Pill(title: CheinCopy(zh: "最低 −", en: "Min −").text(lang), filled: false) {
                            draft.minPrice = max(0, draft.minPrice - 50)
                        }
                        L02Pill(title: CheinCopy(zh: "最低 +", en: "Min +").text(lang), filled: false) {
                            draft.minPrice = min(draft.maxPrice, draft.minPrice + 50)
                        }
                        L02Pill(title: CheinCopy(zh: "最高 −", en: "Max −").text(lang), filled: false) {
                            draft.maxPrice = max(draft.minPrice, draft.maxPrice - 50)
                        }
                        L02Pill(title: CheinCopy(zh: "最高 +", en: "Max +").text(lang), filled: false) {
                            draft.maxPrice = min(500, draft.maxPrice + 50)
                        }
                    }
                    Text(CheinCopy(zh: "排序", en: "Sort").text(lang))
                        .font(.chein(.body, weight: .semibold))
                    L02ChipButton(title: L02Copy.recent.text(lang), isOn: draft.recent) { draft.recent.toggle() }
                    CheinButton(L02Copy.reset.text(lang), kind: .secondary) {
                        draft = L02Filter()
                        session.filter = draft
                        session.say(CheinCopy(zh: "已重置筛选", en: "Filters reset"), lang)
                    }
                    CheinButton(L02Copy.search.text(lang)) {
                        session.filter = draft
                        let label = draft.summary(lang)
                        if map {
                            session.say(CheinCopy(zh: "已筛选：\(label)", en: "Filtered: \(label)"), lang)
                        }
                        onSearch()
                    }
                }
                .padding(CheinSpace.side)
            }
            if picking != nil {
                L02Cover(title: picking == "start" ? CheinCopy(zh: "开始日期", en: "Start date").text(lang) : CheinCopy(zh: "结束日期", en: "End date").text(lang), onClose: { picking = nil }) {
                    ForEach(["2026-12-12", "2026-12-13", "2026-12-14", "2026-12-20", "2026-12-26"], id: \.self) { day in
                        CheinRow(day) {
                            if picking == "start" { draft.start = day } else { draft.end = day }
                            picking = nil
                        }
                    }
                }
            }
        }
        .onAppear { draft = session.filter }
    }
}
