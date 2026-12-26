import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute

// MARK: - search (/pages/search2/index)

struct L02Search: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var confirmClear = false
    @State private var showFilter = false
    @State private var pickedCat = ""
    @State private var fresh = ""
    @State private var retrying = false
    @State private var done = 0
    @State private var picks = 0
    @State private var searchToken = 0
    @State private var flashed = ""

    private var showHistory: Bool { !session.history.isEmpty }
    // Live data (nil: prototype sample data).
    @State private var liveEntry: L02LiveSearchEntry?
    @State private var liveCatState: String?

    private var catState: String { liveCatState ?? state }
    private var hotWords: [String] { liveEntry?.hot ?? L02SearchData.hot.map(\.zh) }
    private var categoryTiles: [(CheinCopy, String)] {
        guard let liveEntry else { return L02SearchData.categories }
        return liveEntry.categories.map { item in
            (L02Live.copy(item.name), L02SearchPaper.symbol(forCategory: item.name))
        }
    }

    private func loadLive() async {
        guard let data = L02Live.data else { return }
        if liveEntry == nil { liveCatState = "loading" }
        let result = await data.l02SearchEntry()
        guard !Task.isCancelled else { return }
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                liveEntry = value
                liveCatState = value.categoriesFailed ? "error" : (value.categories.isEmpty ? "no-category" : "normal")
            case .empty:
                liveEntry = L02LiveSearchEntry(hot: [], categories: [])
                liveCatState = "no-category"
            case .failed:
                liveEntry = L02LiveSearchEntry(hot: [], categories: [], categoriesFailed: true)
                liveCatState = "error"
            case .loading:
                liveCatState = "loading"
            }
        }
    }

    /// Pull to refresh: the same entry read, awaited. Hot words and categories stay while it reads; a failed pull
    /// keeps them and says 刷新失败，请重试 once.
    private func pullRefresh() async {
        guard let data = L02Live.data else { return }
        let result = await data.l02SearchEntry()
        guard !Task.isCancelled else { return }
        switch result {
        case .loaded(let value):
            if value.categoriesFailed, let kept = liveEntry, !kept.categories.isEmpty {
                // The categories failed this time: keep the ones on screen, take the new hot words.
                withAnimation(CheinMotion.push) {
                    liveEntry = L02LiveSearchEntry(hot: value.hot, categories: kept.categories)
                }
                session.say(L02SearchPull.failed, lang)
            } else {
                withAnimation(CheinMotion.push) {
                    liveEntry = value
                    liveCatState = value.categoriesFailed ? "error" : (value.categories.isEmpty ? "no-category" : "normal")
                }
            }
        case .empty:
            withAnimation(CheinMotion.push) {
                liveEntry = L02LiveSearchEntry(hot: [], categories: [])
                liveCatState = "no-category"
            }
        case .failed:
            session.say(L02SearchPull.failed, lang)
        case .loading:
            break
        }
    }

    // proto zzz-a1-1219f.js `search` (Direction A, ref handoff/parity-ref-1220/search.png): large title, the
    // `.a1-searchf` field with 筛选 inside, 最近 / 热门 chip rows, the 类别 grouped list and 在地图上找.
    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    searchBar
                    if showHistory { historyBlock }
                    if !hotWords.isEmpty {
                        sectionHead(CheinCopy(zh: "热门", en: "Popular").l02(lang))
                            .padding(.top, showHistory ? 8 : 0)
                        keywordWrap(hotWords, recent: false)
                    }
                    if catState != "no-category" {
                        Text(CheinCopy(zh: "类别", en: "Category").l02(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                            // On the line of 最近 / 热门 (`sectionHead`): the approved final layer sets 16 (`--fk-m`).
                            .padding(.horizontal, CheinPaperMetric.side)
                            .padding(.top, 22)
                            .padding(.bottom, 8)
                            .accessibilityAddTraits(.isHeader)
                        categories
                    }
                    mapButton
                }
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await pullRefresh() }
            if showFilter { filterSheet }
        }
        .background(CheinPaper.ground.ignoresSafeArea())
        .alert(CheinCopy(zh: "清除最近搜索？", en: "Clear recent searches?").l02(lang), isPresented: $confirmClear) {
            Button(CheinCopy(zh: "清除", en: "Clear").l02(lang), role: .destructive) { clearHistory() }
            Button(L02Copy.cancel.l02(lang), role: .cancel) {}
        }
        .l02Screen()
        .l02SNBar(L02Copy.search.l02(lang), onBack: { invalidateSearch(); session.pop() })
        .cheinHaptic(.success, trigger: done)
        .cheinHaptic(.selection, trigger: picks)
        .onDisappear { invalidateSearch() }
        .onAppear { syncHistory() }
        .onChange(of: state) { syncHistory() }
        .task { await loadLive() }
    }

    // MARK: bar

    /// `.a1-searchf`: 40 pt (44 with Dynamic Type headroom), 12 pt corner, 12 pt sides, the warm translucent fill;
    /// 16 pt magnifier, 17 pt text, the 18 pt clear disc and the 32 pt 筛选 glyph inside the field.
    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .accessibilityHidden(true)
            TextField(
                "",
                text: Binding(get: { query }, set: { invalidateSearch(); query = $0 }),
                prompt: Text(CheinCopy(zh: "主题、活动、店铺", en: "Themes, events, shops").l02(lang)).foregroundStyle(CheinPaper.ink3)
            )
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .tint(CheinPaper.accent)
                .focused($focused)
                .submitLabel(.search)
                .onSubmit { go(query) }
                .accessibilityLabel(Text(L02Copy.search.l02(lang)))
                .accessibilityIdentifier("search.query")
            if !query.isEmpty {
                eraseButton
                    .transition(.scale.combined(with: .opacity))
            }
            filterButton
        }
        .padding(.leading, 12)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinPaper.searchFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .animation(CheinMotion.pop, value: query.isEmpty)
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    /// `.a1-searchf .x`: the text-field erase disc (FORMS-REVOLUT trailing ⓧ while editing), not a close button;
    /// 18 pt in 35 % ink with the dark glyph, 44 pt tall hit area, keeps the keyboard up.
    private var eraseButton: some View {
        Button {
            invalidateSearch()
            query = ""
            focused = true
        } label: {
            Image(systemName: "xmark")
                .font(.chein(.caption, weight: .heavy))
                .imageScale(.small)
                .foregroundStyle(CheinPaper.ground)
                .frame(width: 18, height: 18)
                .background(CheinPaper.ink.opacity(0.35), in: Circle())
                .frame(width: 32, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Remove").l02(lang)))
    }

    /// `.glass-btn.plain` 筛选 inside the field: the three-line filter glyph, 44 pt hit area.
    private var filterButton: some View {
        Button {
            focused = false
            invalidateSearch()
            showFilter = true
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.chein(.body, weight: .semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(CheinPaper.ink)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L02PressStyle(scale: 0.9))
        .accessibilityLabel(Text(CheinCopy(zh: "筛选", en: "Filter").l02(lang)))
    }

    // MARK: history / keywords

    /// `.a1-head` 最近 (17 bold) with the quiet 清除, then the clock chips.
    private var historyBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(CheinCopy(zh: "最近", en: "Recent").l02(lang)) {
                Button {
                    focused = false
                    confirmClear = true
                } label: {
                    Text(CheinCopy(zh: "清除", en: "Clear").l02(lang))
                        .font(.chein(.subhead, weight: .medium))
                        .foregroundStyle(CheinPaper.ink2)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L02PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "清除最近搜索", en: "Clear recent searches").l02(lang)))
            }
            keywordWrap(session.history, recent: true)
        }
        .transition(.opacity)
    }

    /// `.a1-recent`: wrapped 34 pt chips, 8 pt apart; recent ones lead with the ink3 clock.
    private func keywordWrap(_ words: [String], recent: Bool) -> some View {
        L02SearchFlow(spacing: 8, lineSpacing: -2) {
            ForEach(Array(words.enumerated()), id: \.element) { index, word in
                CheinPaperChip(
                    CheinCopy(zh: word, en: englishWord(word)).l02(lang),
                    symbol: recent ? "clock" : nil
                ) {
                    query = word
                    go(word)
                }
                .brightness(flashed == word ? 0.12 : 0)
                .modifier(L02SRRise(on: recent && index == 0 && word == fresh))
                .accessibilityLabel(Text(CheinCopy(zh: "搜索\(word)", en: "Search \(englishWord(word))").l02(lang)))
            }
        }
        .padding(.horizontal, CheinPaperMetric.side)
    }

    private func englishWord(_ word: String) -> String {
        L02SearchData.hot.first(where: { $0.zh == word })?.en ?? L02ProtoEnglish.line(word, .en)
    }

    // MARK: categories

    @ViewBuilder
    private var categories: some View {
        if catState == "loading" {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                ForEach(0..<3, id: \.self) { index in
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous).fill(CheinPaper.raised).frame(width: 30, height: 30)
                        Capsule().fill(CheinPaper.raised).frame(width: 96, height: 12)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .overlay(alignment: .top) { if index > 0 { CheinPaperHairline(inset: 60) } }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "正在加载类别", en: "Loading categories").l02(lang)))
        } else if catState == "error" {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                CheinPaperRow(
                    CheinCopy(zh: "类别加载失败", en: "Couldn't load categories").l02(lang),
                    subtitle: CheinCopy(zh: "点按重试", en: "Tap to retry").l02(lang),
                    chevron: false,
                    minHeight: 56,
                    titleWeight: .regular,
                    action: { retryCategories() }
                ) {
                    CheinPaperLeadIcon("exclamationmark.triangle.fill", tint: CheinPaper.warnTint, size: 30, radius: 8, solid: true)
                } trailing: {
                    if retrying { ProgressView().tint(CheinPaper.ink2) }
                }
            }
        } else {
            CheinPaperList(radius: CheinPaperMetric.a1Radius) {
                ForEach(Array(categoryTiles.enumerated()), id: \.offset) { index, cat in
                    categoryRow(cat.0, symbol: cat.1, index: index)
                }
            }
        }
    }

    /// `.a1-row.dn`: 56 pt, 30 pt solid tinted square, 17 pt regular title, chevron; hairline from 60 pt.
    private func categoryRow(_ name: CheinCopy, symbol: String, index: Int) -> some View {
        let on = pickedCat == name.zh
        let tints = CheinPaper.categoryTints
        return CheinPaperRow(
            name.zh == "城市探索" && lang == .en ? "Explore" : name.l02(lang),
            separator: index == 0 ? nil : 60,
            minHeight: 56,
            titleWeight: .regular,
            action: { pick(name.zh) }
        ) {
            CheinPaperLeadIcon(L02SearchPaper.filled(symbol), tint: tints[index % tints.count], size: 30, radius: 8, solid: true)
        }
        .background(on ? CheinPaper.press : Color.clear)
        .accessibilityLabel(Text(CheinCopy(zh: "搜索类别\(name.zh)", en: "Search categories \(name.zh == "城市探索" ? "City exploration" : name.l02(.en))").l02(lang)))
    }

    /// `.a1-sec` + `A1.list` 在地图上找: one 56 pt row with the jade map square, 20 pt below the categories.
    private var mapButton: some View {
        CheinPaperList(radius: CheinPaperMetric.a1Radius) {
            CheinPaperRow(
                CheinCopy(zh: "在地图上找", en: "Find on map").l02(lang),
                minHeight: 56,
                titleWeight: .regular,
                action: {
                    invalidateSearch()
                    session.open(CheinLink.to("search-map"))
                }
            ) {
                CheinPaperLeadIcon("map.fill", tint: CheinPaper.mapTint, size: 30, radius: 8, solid: true)
            }
        }
        .padding(.top, 20)
    }

    // MARK: overlays

    private func clearHistory() {
        L02Live.data?.l02ClearSearchHistory()
        withAnimation(CheinMotion.push) {
            session.history = []
            fresh = ""
        }
        session.replaceState("no-history")
    }

    private var filterSheet: some View {
        L02FilterSheet(map: false, onClose: { showFilter = false }) {
            let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if L02Live.data != nil, word.isEmpty {
                // Live: the server needs a keyword or a category (MP 请输入关键词或选择类别).
                showFilter = false
                session.say(L02Copy.needKeyword, lang)
                return
            }
            session.liveCategoryID = nil
            session.keyword = word.isEmpty ? "路线" : word
            L02SRMemo.filterApplied = true
            showFilter = false
            session.open(CheinLink.to("search-results"), state: "loading")
        }
        .zIndex(3)
    }

    // MARK: sections

    private func sectionHead(_ title: String) -> some View {
        sectionHead(title) { EmptyView() }
    }

    /// `.a1-head` on the search page: 17 pt bold title, trailing action, 12 pt above the chips.
    private func sectionHead<Trail: View>(_ title: String, @ViewBuilder trailing: () -> Trail) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinPaper.ink)
                .accessibilityAddTraits(.isHeader)
                .l02Wrap()
            Spacer(minLength: 12)
            trailing()
        }
        .frame(minHeight: 32)
        .padding(.horizontal, CheinPaperMetric.side)
        .padding(.bottom, 8)
    }

    // MARK: actions

    /// Proto render: a normal search page always has history (refilled with 外滩 / 夜行); `no-history` empties it.
    private func syncHistory() {
        if let data = L02Live.data {
            // Live: the recent searches kept on this device.
            session.history = data.l02SearchHistory()
            return
        }
        if state == "no-history" {
            if fresh.isEmpty { session.history = [] }
        } else if session.history.isEmpty {
            session.history = ["外滩", "夜行"]
        }
    }

    private func invalidateSearch() {
        searchToken += 1
        flashed = ""
        pickedCat = ""
    }

    private func go(_ word: String) {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(L02Copy.needKeyword, lang)
            return
        }
        focused = false
        withAnimation(CheinMotion.push) {
            if let data = L02Live.data {
                session.history = data.l02RememberSearch(trimmed)
            } else {
                session.history.removeAll { $0 == trimmed }
                session.history.insert(trimmed, at: 0)
                if session.history.count > 10 { session.history = Array(session.history.prefix(10)) }
            }
            fresh = trimmed
        }
        session.liveCategoryID = nil
        session.keyword = trimmed
        // u3-allin2-1226: live, the filters set on this page go with the keyword (MP search2 navigateToSearchList
        // carries date, price and sort); the results page shows them in its filter chip. Samples keep the prototype.
        if L02Live.data == nil { session.filter = L02Filter() }
        L02SRMemo.filterApplied = false
        invalidateSearch()
        flashed = trimmed
        let token = searchToken, frame = session.stack.last?.token
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.tap)
            guard token == searchToken, frame == session.stack.last?.token else { return }
            flashed = ""
            session.open(CheinLink.to("search-results"), state: "loading")
        }
    }

    /// Category tile: turns white, then pushes the results 180 ms later (no history entry).
    private func pick(_ name: String) {
        picks += 1
        focused = false
        invalidateSearch()
        pickedCat = name
        let token = searchToken, frame = session.stack.last?.token
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.pick)
            guard token == searchToken, frame == session.stack.last?.token else { return }
            session.keyword = name
            session.liveCategoryID = liveEntry?.categories.first(where: { $0.name == name })?.id
            // Live: MP onCategoryClick keeps the filters as well.
            if L02Live.data == nil { session.filter = L02Filter() }
            L02SRMemo.filterApplied = false
            session.open(CheinLink.to("search-results"), state: "loading")
        }
    }

    private func retryCategories() {
        if L02Live.data != nil {
            retrying = true
            Task { @MainActor in
                await loadLive()
                retrying = false
                done += 1
            }
            return
        }
        retrying = true
        let frame = session.stack.last
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.busy)
            retrying = false
            guard frame == session.stack.last else { return }
            done += 1
            withAnimation(CheinMotion.push) { session.replaceState("normal") }
        }
    }
}

/// SF Symbol fills for the search page's solid category squares (`.a1-row .li` draws filled glyphs).
enum L02SearchPaper {
    /// Server category names → the glyph of their tinted square (ref search.png). First matching keyword wins.
    private static let categoryGlyphs: [([String], String)] = [
        (["解谜", "谜题", "冒险", "密室"], "puzzlepiece"),
        (["徒步", "户外", "登山"], "figure.hiking"),
        (["咖啡"], "cup.and.saucer"),
        (["历史", "人文", "建筑", "博物"], "building.columns"),
        (["城市", "漫步", "探索", "定向"], "safari"),
        (["美食", "餐", "小吃"], "bag"),
        (["摄影", "拍照"], "camera"),
        (["夜"], "moon"),
        (["骑行", "单车"], "bicycle"),
        (["书"], "book"),
        (["自然", "公园"], "leaf"),
        (["亲子", "家庭"], "person.2")
    ]

    static func symbol(forCategory name: String) -> String {
        categoryGlyphs.first(where: { keys, _ in keys.contains(where: name.contains) })?.1 ?? "square.grid.2x2"
    }

    static func filled(_ symbol: String) -> String {
        switch symbol {
        case "safari": return "safari.fill"
        case "bag", "camera", "moon", "book", "leaf", "person.2", "cup.and.saucer", "building.columns", "puzzlepiece": return symbol + ".fill"
        case "square.grid.2x2": return "square.grid.2x2.fill"
        default: return symbol
        }
    }
}

// MARK: - search-results (/pages/search2/result/index)

struct L02SearchResults: View {
    let state: String
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var tab = "all"
    @State private var extra: [L02Result] = []
    @State private var moreFailed = false
    @State private var loadedMore = false
    @State private var loadingMore = false
    @State private var retrying = false
    @State private var phase = ""
    @State private var started = false
    @State private var draw = 0
    @State private var done = 0
    @State private var flashed = ""
    @State private var shareOpen = false
    @State private var showFilter = false
    @State private var searchToken = 0
    @State private var menuTaps = 0

    // Live data (nil: prototype sample data).
    @State private var liveRows: [L02Result]?
    /// all-in 6 reasons: live next pages per lane (主题, 活动): the last page read, the lanes that may have more, and
    /// the lanes whose next page failed (their rows stay; 重试本页 reads that page again).
    @State private var livePage: [String: Int] = [:]
    @State private var liveMore: Set<String> = []
    @State private var liveMoreFailed: Set<String> = []

    private var live: String { phase.isEmpty ? state : phase }
    private var isLive: Bool { L02Live.data != nil }
    private var listing: Bool { live == "normal" || live == "load-more-error" || live == "club-denied" }

    private var base: [L02Result] {
        if let liveRows {
            // The server already applied the keyword, category, dates and price.
            return live == "club-denied" ? liveRows.filter { $0.type != "club" } : liveRows
        }
        let source = L02Results.all + extra
        let pool = live == "club-denied" ? source.filter { $0.type != "club" } : source
        return pool.filter { L02Results.matches($0, filter: session.filter, keyword: "") }
    }

    private var tabs: [(String, String)] {
        var rows = [("all", L02Copy.all.l02(lang))]
        guard listing, !base.isEmpty else { return rows }
        let names: [(String, CheinCopy)] = [
            ("topic", .init(zh: "主题", en: "Themes")),
            ("activity", .init(zh: "活动", en: "Events")),
            ("template", .init(zh: "玩法模板", en: "Game templates")),
            ("post", .init(zh: "帖文", en: "Posts")),
            ("club", .init(zh: "俱乐部", en: "Club")),
            ("merchant", .init(zh: "商家", en: "Merchant"))
        ]
        for pair in names {
            let count = base.filter { $0.type == pair.0 }.count
            if count > 0 { rows.append((pair.0, "\(pair.1.l02(lang)) \(count)")) }
        }
        return rows
    }

    private var activeTab: String {
        tabs.contains(where: { $0.0 == tab }) ? tab : "all"
    }

    /// The lanes with pages under the chosen tab: both on 全部, else the tab's own.
    private var liveTabLanes: [String] {
        let lanes: [String] = activeTab == "all" ? ["topic", "activity"] : [activeTab]
        return lanes.filter { $0 == "topic" || $0 == "activity" }
    }

    /// No next page under this tab (没有更多了).
    private var noMore: Bool {
        guard isLive else { return loadedMore }
        return !liveTabLanes.contains { liveMore.contains($0) }
    }

    /// A next page under this tab failed (这一页加载失败 · 重试本页).
    private var pageFailed: Bool {
        guard isLive else { return moreFailed }
        return liveTabLanes.contains { liveMoreFailed.contains($0) }
    }

    private var shown: [L02Result] {
        // Live sends no sort: keep the server order.
        let ordered = isLive || session.filter.recent ? base : base.reversed()
        if activeTab == "all" { return ordered }
        return ordered.filter { $0.type == activeTab }
    }

    private var showFilterChip: Bool { L02SRMemo.filterApplied || session.filter.isNarrow }

    var body: some View {
        ZStack {
            CheinPaper.ground.ignoresSafeArea()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    header
                    Section {
                        bodyContent
                            .padding(.top, CheinSpace.cardGap / 4)
                    } header: {
                        tabBar
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await pullSearch() }
            .safeAreaInset(edge: .top, spacing: 0) {
                L02SRNavBar { invalidateSearch(); session.pop() }
                    // Align the bare back button with the v36 nav and keep its full 44 pt hit area.
                    .padding(.top, -6)
                    .padding(.bottom, -CheinRadius.xs)
            }
            if shareOpen {
                L02SharePanel(onClose: { shareOpen = false }) { outcome in
                    shareOpen = false
                    session.say(outcome, lang)
                }
                .zIndex(2)
            }
            if showFilter { filterSheet }
        }
        .l02Screen()
        .cheinHaptic(.success, trigger: done)
        .cheinHaptic(.selection, trigger: menuTaps)
        .onDisappear(perform: invalidateSearch)
        .onAppear(perform: start)
        .onChange(of: state) { reset(to: state) }
    }

    // MARK: header

    private var header: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 2) {
            // proto `.home-search-sbar`: the field alone across the 16 pt margins (筛选 lives on the search page).
            searchBar
                .padding(.horizontal, CheinSpace.side)
            if showFilterChip {
                L02SRFilterChip(text: L02SRMemo.label(session.filter, lang))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.cardGap / 4)
                    .accessibilityLabel(Text(CheinCopy(zh: "筛选：\(L02SRMemo.label(session.filter, .zh))", en: "Filter: \(L02SRMemo.label(session.filter, .en))").l02(lang)))
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            Image(systemName: "magnifyingglass")
                .font(.chein(.subhead))
                .foregroundStyle(CheinPaper.ink2)
                .accessibilityHidden(true)
            TextField("", text: queryField, prompt: Text(CheinCopy(zh: "主题、活动、店铺", en: "Themes, events, shops").l02(lang)).foregroundStyle(CheinPaper.ink3))
                .font(.chein(.body))
                .foregroundStyle(CheinPaper.ink)
                .tint(CheinPaper.accent)
                .focused($focused)
                .submitLabel(.search)
                .onSubmit { submit() }
                .accessibilityLabel(Text(L02Copy.search.l02(lang)))
                .accessibilityIdentifier("search.query")
            Button {
                queryField.wrappedValue = ""
                focused = true
            } label: {
                // `.home-search-sx`: a 20-pt grey disc with a small black ✕ inside the 44-pt hit area.
                Image(systemName: "xmark")
                    .font(.chein(.caption, weight: .heavy))
                    .imageScale(.small)
                    .foregroundStyle(CheinPaper.ground)
                    .frame(width: 20, height: 20)
                    .background(CheinPaper.ink.opacity(0.35), in: Circle())
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle(scale: 0.9))
            .accessibilityLabel(Text(CheinCopy(zh: "清除", en: "Remove").l02(lang)))
        }
        .padding(.leading, 14)
        .frame(minHeight: 48)
        .background(CheinPaper.searchFillDeep, in: Capsule())
    }

    private var filterButton: some View {
        L02SearchFilterButton {
            focused = false
            showFilter = true
        }
    }

    private var filterSheet: some View {
        L02FilterSheet(map: false, onClose: { showFilter = false }) {
            let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
            showFilter = false
            if isLive, word.isEmpty, session.liveCategoryID == nil {
                session.say(L02Copy.needKeyword, lang)
                return
            }
            if !word.isEmpty { session.keyword = word }
            L02SRMemo.filterApplied = true
            runSearch()
        }
        .zIndex(3)
    }

    /// `.home-search-rtabs`: sticky, blurred chip strip. Loading / error / empty show only 全部.
    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(tabs, id: \.0) { item in
                    CheinPaperChip(item.1, isOn: activeTab == item.0) {
                        guard tab != item.0 else { return }
                        tab = item.0
                        draw += 1
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        // The chips stand 18 pt under the field and 20 pt over the first card, on the page's own black: a material
        // here is lighter than the page and shows as a grey band before anything scrolls under it.
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(CheinPaper.ground)
        .accessibilityElement(children: .contain)
    }

    // MARK: body

    @ViewBuilder
    private var bodyContent: some View {
        if live == "editing" {
            EmptyView()
        } else if live == "loading" {
            VStack(spacing: CheinRadius.s) {
                ForEach(0..<4, id: \.self) { _ in
                    L02SRSkeleton(height: CheinSpace.rowHeight * 1.55, radius: CheinRadius.m)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap / 4)
            .transition(.identity)
        } else if live == "unavailable" {
            CheinUnavailable(.notOpen)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.cardGap)
        } else if live == "error" {
            L02SRStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "没能完成搜索", en: "Couldn't complete the search").l02(lang),
                detail: L02Copy.net.l02(lang),
                actionTitle: L02Copy.retry.l02(lang),
                busy: retrying
            ) { retrySearch() }
        } else if live == "empty" || shown.isEmpty {
            L02SRStateBox(
                symbol: "magnifyingglass",
                title: CheinCopy(zh: "没有找到", en: "Not found").l02(lang),
                // zzz-a1-1219f.js search-results empty copy.
                detail: CheinCopy(zh: "换个关键词试试「\(query)」", en: "Try a different keyword than “\(L02ProtoEnglish.keyword(query, .en))”").l02(lang),
                actionTitle: CheinCopy(zh: "换个关键词", en: "Try another keyword").l02(lang),
                primary: false
            ) {
                if session.stack.count > 1 { session.pop() } else { focused = true }
            }
        } else {
            resultList
        }
    }

    private var resultList: some View {
        VStack(alignment: .leading, spacing: 0) {
            if live == "club-denied" {
                L02SRBanner(symbol: "lock.fill", text: CheinCopy(zh: "俱乐部搜索暂不可用，其余结果正常显示", en: "Club search is unavailable; other results show normally").l02(lang))
                    .padding(.top, CheinSpace.cardGap / 4)
                    .padding(.bottom, CheinRadius.s)
            }
            VStack(spacing: CheinRadius.s) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                    resultCard(item)
                        .l02SRFly(index)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .id(draw)
            if pageFailed {
                L02SRBanner(
                    symbol: "wifi.slash",
                    text: CheinCopy(zh: "这一页加载失败", en: "Couldn't load this page").l02(lang),
                    tone: .err,
                    actionTitle: CheinCopy(zh: "重试本页", en: "Retry this page").l02(lang),
                    busy: loadingMore
                ) { loadMore() }
                .padding(.top, CheinSpace.side - 2)
                .transition(.opacity)
            }
            pager
        }
    }

    /// `.home-search-pager`: 加载更多 (busy 800 ms → one more post, then 没有更多了) over a quiet 重新搜索.
    private var pager: some View {
        VStack(spacing: CheinRadius.s - 2) {
            if pageFailed {
                EmptyView()
            } else if noMore {
                Text(L02Copy.noMore.l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(minHeight: CheinHit.minimum)
                    .transition(.opacity)
            } else {
                L02SRPill(title: CheinCopy(zh: "加载更多", en: "Load more").l02(lang), busy: loadingMore, haptic: .light) { loadMore() }
            }
            Button(action: searchAgain) {
                Text(CheinCopy(zh: "重新搜索", en: "Search again").l02(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.top, CheinSpace.side + 4)
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.push, value: noMore)
    }

    // MARK: cards

    @ViewBuilder
    private func resultCard(_ item: L02Result) -> some View {
        switch item.type {
        case "topic":
            tapCard(item, label: CheinCopy(zh: "查看主题：\(item.title.zh)", en: "View theme: \(item.title.en)")) { topicCard(item) }
        case "template":
            tapCard(item, label: CheinCopy(zh: "查看玩法模板：\(item.title.zh)", en: "View game template: \(item.title.en)")) { templateCard(item) }
        case "club":
            clubEntry(item)
        case "merchant":
            merchantCard(item)
        default:
            tapCard(item, label: CheinCopy(zh: "\(item.label.zh)：\(item.title.zh)", en: "\(item.label.en): \(item.title.en)")) {
                rowBody(item, note: item.label.l02(lang), chevron: true)
                    .padding(12)
                    .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
            }
        }
    }

    private func tapCard<Card: View>(_ item: L02Result, label: CheinCopy, @ViewBuilder card: () -> Card) -> some View {
        Button { open(item) } label: {
            card()
                .brightness(flashed == item.id ? 0.12 : 0)
                .contentShape(RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
        }
        // `.pcard:active` scales to .98; the result cards (`rcard` / `tcard` / `big`) to .97.
        .buttonStyle(L02PressStyle(scale: item.type == "club" ? 0.98 : 0.97))
        .accessibilityLabel(Text(label.l02(lang)))
    }

    /// `.pcard` is a long-press target (core/zz-ix.js): lift preview + 分享 / 收藏 / 复制链接 / 预览 / 不感兴趣.
    private func clubEntry(_ item: L02Result) -> some View {
        tapCard(item, label: CheinCopy(zh: "查看俱乐部：\(item.title.zh)", en: "View club: \(item.title.en)")) { clubCard(item) }
            .contextMenu {
                // F10: share / save / copy link / not interested are prototype-only; live and Release keep 预览.
                if !isLive && CheinData.samplesAllowed {
                    Button { shareOpen = true } label: {
                        Label(L02Copy.share.l02(lang), systemImage: "square.and.arrow.up")
                    }
                    Button {
                        done += 1
                        session.say(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Me → Saved"), lang)
                    } label: {
                        Label(CheinCopy(zh: "收藏", en: "Save").l02(lang), systemImage: "star")
                    }
                    Button {
                        menuTaps += 1
                        session.say(L02Copy.linkCopied, lang)
                    } label: {
                        Label(L02Copy.copyLink.l02(lang), systemImage: "doc.on.doc")
                    }
                }
                Button { open(item) } label: {
                    Label(CheinCopy(zh: "预览", en: "Preview").l02(lang), systemImage: "eye")
                }
                if !isLive {
                    Button {
                        menuTaps += 1
                        session.say(CheinCopy(zh: "将减少类似内容", en: "You'll see less like this"), lang)
                    } label: {
                        Label(CheinCopy(zh: "不感兴趣", en: "Not interested").l02(lang), systemImage: "xmark")
                    }
                }
            } preview: {
                clubCard(item)
                    .frame(minWidth: CheinSpace.rowHeight * 5)
                    .environment(\.cheinLang, lang)
            }
    }

    /// `.home-search-tcard`: 150 pt cover with a 主题 badge, then title / detail / tags.
    private func topicCard(_ item: L02Result) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                L02LivePicture(url: item.cover, fallback: L02Pic.result(type: item.type, id: item.id))
                badge(CheinCopy(zh: "主题", en: "Themes").l02(lang))
                    .padding(CheinRadius.s)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2.4, maxHeight: CheinSpace.rowHeight * 2.4)
            .clipped()
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                Text(item.title.l02(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinPaper.ink)
                    .l02Wrap()
                Text(item.detail.l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .l02Wrap()
                tagRow(item.tags)
                    .padding(.top, CheinRadius.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side - 2)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinSpace.side + 2)
        }
        .background(CheinPaper.card)
        .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
    }

    /// `.home-search-big`: 190 pt photo card, bottom scrim, tag, title, detail + 查看.
    private func templateCard(_ item: L02Result) -> some View {
        ZStack(alignment: .topLeading) {
            L02LivePicture(url: item.cover, fallback: L02Pic.result(type: item.type, id: item.id))
            LinearGradient(
                stops: [
                    Gradient.Stop(color: CheinColor.ground.opacity(0), location: 0.3),
                    Gradient.Stop(color: CheinColor.ground.opacity(0.8), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            badge(item.label.l02(lang))
                .padding(CheinRadius.s)
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4) {
                Spacer(minLength: CheinSpace.sectionTop * 2)
                Text(item.title.l02(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(item.detail.l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    L02SRViewPill(title: L02Copy.view.l02(lang), dark: true)
                }
            }
            .padding(.horizontal, CheinSpace.side - 2)
            .padding(.bottom, CheinRadius.s)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3.05, maxHeight: CheinSpace.rowHeight * 3.05)
        .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
    }

    /// `.pcard` 170 pt: the cover with the shared scrim + progressive blur, the 👥 俱乐部 chip top-right
    /// (`.pcard .tl`), and a caption — name (17 bold), detail (13), then 免费加入 chip · white 查看.
    private func clubCard(_ item: L02Result) -> some View {
        // The caption sets the height: at most 2.75 rows (the approved card), taller only at accessibility sizes so
        // nothing is cut. The picture and the fade are the clipped layer behind it; the chip stays top-right.
        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
            Text(item.title.l02(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            Text(item.detail.l02(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l02Wrap()
            HStack(spacing: CheinSpace.side) {
                if let tag = item.tags.first {
                    Text(tag.l02(lang))
                        .font(.chein(.caption, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s - 3)
                        .padding(.vertical, CheinRadius.xs / 2 - 1)
                        .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
                }
                Spacer(minLength: CheinSpace.side)
                L02SRViewPill(title: L02Copy.view.l02(lang))
            }
            .padding(.top, CheinRadius.xs - 2)
        }
        .padding(.horizontal, CheinSpace.side - 2)
        .padding(.bottom, CheinRadius.s)
        // Clear of the 俱乐部 chip when the caption grows past the card.
        .padding(.top, typeSize.isAccessibilitySize ? CheinHit.minimum + CheinRadius.s : 0)
        .frame(
            maxWidth: .infinity,
            minHeight: CheinSpace.rowHeight * 2.75,
            maxHeight: typeSize.isAccessibilitySize ? nil : CheinSpace.rowHeight * 2.75,
            alignment: .bottomLeading
        )
        .background {
            ZStack {
                L02LivePicture(url: item.cover, fallback: L02Pic.result(type: item.type, id: item.id))
                L02SRCardFade()
            }
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: CheinSpace.cardGap / 4) {
                Image(systemName: "person.2.fill")
                    .font(.chein(.caption))
                Text(CheinCopy(zh: "俱乐部", en: "Club").l02(lang))
                    .font(.chein(.caption, weight: .medium))
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.s - 3)
            .padding(.vertical, CheinRadius.xs / 2 - 1)
            .background(CheinColor.textPrimary.opacity(0.12), in: Capsule())
            .padding(CheinRadius.s)
        }
        .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
    }

    /// `.home-search-rcard` for a merchant: row + an inline small 到店权益 (pushes poi-detail on its own).
    /// Live: a row with a usable shop id (`api/merchant/list` → `GlobalSearchRow.sourceID` → `L02LiveResult.id` →
    /// `item`) opens `poi-detail` with only `merchantId` (`L02ShopWay`), which reads the shop's place itself; it looks
    /// and acts like the other rows that open something (chevron, press, one VoiceOver button). A row without one stays
    /// plain (only its 商家 label; open-now is never read): no chevron, no button.
    @ViewBuilder
    private func merchantCard(_ item: L02Result) -> some View {
        if isLive, L02ShopWay.params(item.item) != nil {
            tapCard(item, label: CheinCopy(zh: "查看商家：\(item.title.zh)", en: "View merchant: \(item.title.en)")) {
                rowBody(item, note: item.label.l02(lang), chevron: true)
                    .padding(12)
                    .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
            }
        } else if isLive {
            rowBody(item, note: item.label.l02(lang), chevron: false)
                .padding(12)
                .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
                .accessibilityElement(children: .combine)
        } else {
            sampleMerchantCard(item)
        }
    }

    private func sampleMerchantCard(_ item: L02Result) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            Button { open(item) } label: {
                rowBody(item, note: CheinCopy(zh: "商家 · 营业中", en: "Merchant · Open").l02(lang), chevron: false)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L02PressStyle(scale: 0.97))
            .accessibilityLabel(Text(CheinCopy(zh: "查看商家：\(item.title.zh)", en: "View merchant: \(item.title.en)").l02(lang)))
            L02SRPill(title: CheinCopy(zh: "到店权益", en: "In-store benefits").l02(lang), small: true, haptic: .light) {
                session.open(CheinLink.to("poi-detail"), item: item.item ?? item.id)
            }
            .fixedSize()
        }
        .padding(12)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
        .brightness(flashed == item.id ? 0.12 : 0)
    }

    private func rowBody(_ item: L02Result, note: String, chevron: Bool) -> some View {
        HStack(alignment: .center, spacing: CheinRadius.s) {
            L02LivePicture(url: item.cover, fallback: L02Pic.result(type: item.type, id: item.id))
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap / 8) {
                Text(note)
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .l02Wrap()
                // `.home-search-rcard b` / `.dt`: one line each, ellipsised.
                Text(item.title.l02(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .truncationMode(.tail)
                Text(item.detail.l02(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    .truncationMode(.tail)
                tagRow(item.tags)
                    .padding(.top, CheinSpace.cardGap / 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if chevron {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
        }
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.xs + 1)
            .padding(.vertical, CheinRadius.xs / 2 - 1)
            .background(CheinColor.ground.opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
    }

    @ViewBuilder
    private func tagRow(_ tags: [CheinCopy]) -> some View {
        if !tags.isEmpty {
            L02SearchFlow(spacing: CheinSpace.cardGap / 2 - 2) {
                ForEach(tags, id: \.zh) { tag in
                    // zzz-a1-1219f.js restyle: outlined tags (no fill), ink2.
                    Text(tag.l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinPaper.ink2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(CheinPaper.line, lineWidth: 0.5))
                }
            }
        }
    }

    private var queryField: Binding<String> {
        Binding(
            get: { L02ProtoEnglish.keyword(query, lang) },
            set: { incoming in
                invalidateSearch()
                if live == "loading" || live == "empty" { phase = "editing" }
                if lang == .en, incoming == "Route" { query = "路线" } else { query = incoming }
            }
        )
    }

    // MARK: actions

    private func start() {
        guard !started else { return }
        started = true
        let kw = session.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if isLive {
            query = kw
            if kw.isEmpty && session.liveCategoryID == nil {
                phase = "editing"
                focused = true
            } else {
                runSearch(submitted: true)
            }
            return
        }
        query = kw.isEmpty ? (state == "empty" ? L02SearchSample.noMatch : "路线") : kw
        moreFailed = state == "load-more-error"
        // Pushed from search (auto) → resolve after 900 ms; the catalog's own `loading` preview stays put.
        if state == "loading", session.stack.count > 1 { runSearch() }
    }

    private func invalidateSearch() {
        searchToken += 1
        retrying = false
        loadingMore = false
        flashed = ""
    }

    private func reset(to next: String) {
        invalidateSearch()
        phase = ""
        tab = "all"
        extra = []
        loadedMore = false
        loadingMore = false
        moreFailed = next == "load-more-error"
        draw += 1
        if isLive || (next == "loading" && session.stack.count > 1) { runSearch() }
    }

    /// `P.nav.setState('loading')` + 900 ms → `empty` for 冰雕 / zzz / xyz / 无…, otherwise `normal`.
    /// `submitted`: the person sent a new search; a retry or a filter change of the same one is not counted again.
    private func runSearch(submitted: Bool = false) {
        query = session.keyword
        invalidateSearch()
        let token = searchToken
        withAnimation(CheinMotion.push) {
            phase = "loading"
            tab = "all"
            extra = []
            loadedMore = false
            loadingMore = false
            moreFailed = false
        }
        if let data = L02Live.data {
            let request = L02Live.query(keyword: session.liveCategoryID == nil ? query : "", categoryID: session.liveCategoryID, filter: session.filter)
            Task { @MainActor in
                let result = await data.l02Search(request)
                if submitted { CheinUsage.data?.searchSubmitted(results: L02Live.count(result), categoryID: request.categoryID) }
                guard token == searchToken else { return }
                retrying = false
                show(result)
            }
            return
        }
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.busy)
            guard token == searchToken else { return }
            withAnimation(CheinMotion.push) {
                phase = blank(query) ? "empty" : "normal"
                draw += 1
            }
        }
    }

    private func show(_ result: CheinLoad<L02LiveResults>) {
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                liveRows = value.results.map { L02Live.result($0) }
                phase = value.results.isEmpty ? "empty" : (value.clubDenied ? "club-denied" : "normal")
                liveMore = value.moreKinds
            case .empty:
                liveRows = []
                phase = "empty"
                liveMore = []
            case .failed(let message):
                liveRows = nil
                // A search service this build/account has not configured is unavailable, not a failed search.
                phase = message == "notConfigured" ? "unavailable" : "error"
                liveMore = []
            case .loading:
                phase = "loading"
            }
            // all-in 6 reasons: a new first page starts the pages of 主题 and 活动 again.
            livePage = [:]
            liveMoreFailed = []
            loadedMore = liveMore.isEmpty
            moreFailed = false
            draw += 1
        }
    }

    /// Pull to refresh: the same live search, awaited, without the loading state, so the results stay while it
    /// reads. A failed pull keeps them and says 刷新失败，请重试 once; a failed page (错误 / 不可用) reads again as a retry.
    private func pullSearch() async {
        guard let data = L02Live.data, live != "loading" else { return }
        let request = L02Live.query(keyword: session.liveCategoryID == nil ? session.keyword : "", categoryID: session.liveCategoryID, filter: session.filter)
        let token = searchToken
        let result = await data.l02Search(request)
        guard token == searchToken, !Task.isCancelled else { return }
        if case .failed = result, liveRows != nil {
            session.say(L02SearchPull.failed, lang)
            return
        }
        show(result)
    }

    private func submit() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(L02Copy.needKeyword, lang)
            return
        }
        focused = false
        if let data = L02Live.data {
            session.history = data.l02RememberSearch(trimmed)
        } else {
            session.history.removeAll { $0 == trimmed }
            session.history.insert(trimmed, at: 0)
            if session.history.count > 10 { session.history = Array(session.history.prefix(10)) }
        }
        session.liveCategoryID = nil
        session.keyword = trimmed
        runSearch(submitted: true)
    }

    private func searchAgain() {
        focused = false
        runSearch()
    }

    private func retrySearch() {
        retrying = true
        if isLive {
            runSearch()
            return
        }
        let token = searchToken
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.busy)
            guard token == searchToken else { return }
            retrying = false
            done += 1
            withAnimation(CheinMotion.push) {
                phase = "normal"
                draw += 1
            }
        }
    }

    private func loadMore() {
        guard !loadingMore else { return }
        if let data = L02Live.data {
            // all-in 6 reasons: the next page of every lane under this tab that may have more, one read per lane.
            let lanes: [String] = liveTabLanes.filter { liveMore.contains($0) }
            guard !lanes.isEmpty else { return }
            loadingMore = true
            let token = searchToken
            let request = L02Live.query(keyword: session.liveCategoryID == nil ? session.keyword : "", categoryID: session.liveCategoryID, filter: session.filter)
            Task { @MainActor in
                for lane in lanes {
                    let next: Int = (livePage[lane] ?? 1) + 1
                    let result: CheinLoad<L02LiveResults> = await data.l02SearchMore(request, kind: lane, page: next)
                    guard token == searchToken else { return }
                    appendPage(result, lane: lane, page: next)
                }
                loadingMore = false
            }
            return
        }
        loadingMore = true
        let token = searchToken
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.page)
            guard token == searchToken else { return }
            withAnimation(CheinMotion.push) {
                loadingMore = false
                extra = L02Results.more
                moreFailed = false
                loadedMore = true
                draw += 1
            }
        }
    }

    /// all-in 6 reasons: one next page of a lane. New rows go after the ones shown (never twice); a failed page keeps
    /// the rows and marks the lane for 重试本页; a page that is not full, or brings nothing new, ends the lane.
    private func appendPage(_ result: CheinLoad<L02LiveResults>, lane: String, page: Int) {
        withAnimation(CheinMotion.push) {
            switch result {
            case .loaded(let value):
                let shownRows: [L02Result] = liveRows ?? []
                let known: Set<String> = Set(shownRows.map { $0.id })
                let fresh: [L02Result] = value.results.map { L02Live.result($0) }.filter { !known.contains($0.id) }
                liveRows = shownRows + fresh
                livePage[lane] = page
                liveMoreFailed.remove(lane)
                if !value.moreKinds.contains(lane) || (!value.results.isEmpty && fresh.isEmpty) { liveMore.remove(lane) }
            case .empty:
                livePage[lane] = page
                liveMoreFailed.remove(lane)
                liveMore.remove(lane)
            case .failed, .loading:
                liveMoreFailed.insert(lane)
            }
        }
    }

    /// `data-push`: `.tap-hl` brightens the card, the push follows 90 ms later.
    private func open(_ item: L02Result) {
        focused = false
        flashed = item.id
        let token = searchToken, frame = session.stack.last?.token
        // A live shop row opens by its shop id alone: `id` / `poiId` never go with `merchantId`.
        let shop: [String: String]? = isLive && item.type == "merchant" ? L02ShopWay.params(item.item) : nil
        Task {
            try? await Task.sleep(nanoseconds: L02SRTime.tap)
            guard token == searchToken, frame == session.stack.last?.token else { return }
            flashed = ""
            if let shop {
                session.open(CheinLink.to("poi-detail"), params: shop)
                return
            }
            session.open(destination(item), item: item.item ?? item.id)
        }
    }

    private func destination(_ item: L02Result) -> String {
        switch item.type {
        case "topic": return CheinLink.to("topic-detail")
        case "activity": return CheinLink.to("activity-detail")
        case "template": return CheinLink.to("template-detail")
        case "post": return CheinLink.to("square")
        case "club": return CheinLink.to("club-detail")
        case "merchant": return CheinLink.to("poi-detail")
        default: return CheinLink.to(item.page)
        }
    }

    private func blank(_ word: String) -> Bool {
        let v = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return v.hasPrefix(L02SearchSample.noMatch) || v.hasPrefix("zzz") || v.hasPrefix("xyz") || v.hasPrefix("无")
    }
}

/// Samples only: the plausible word `search-results@empty` shows (no sample result mentions it).
enum L02SearchSample {
    static let noMatch = "冰雕"
}

// MARK: - hs-filter / hs-filter-map sheet (00-shared.js H.filterSheet, hs-date, hs-mcat)

struct L02FilterSheet: View {
    let map: Bool
    /// false: the caller presents it (one sheet at a time over the map) and applies `cheinPresentation(.tall)`.
    var hosted = true
    let onClose: () -> Void
    let onSearch: () -> Void
    @EnvironmentObject private var session: L02Session
    @Environment(\.cheinLang) private var lang
    @State private var draft = L02Filter()
    /// 选择日期 / 全部品类: pushed inside the sheet's own stack (system back), never a second sheet.
    @State private var page: L02FilterPage?
    @State private var year = 2026
    @State private var month = 12
    @State private var day = 12
    @State private var minText = "0"
    @State private var maxText = "500"
    @State private var picks = 0

    private let sampleCategories = ["咖啡", "餐饮", "书店", "文创", "酒吧", "展览"]
    /// u3-allin2-1226: live, the server's own 品类 names (MP cy-category-sheet type=MERCHANT). Five of the six sample
    /// names are not server names, and a name the server lacks finds no shop.
    @State private var liveCategories: [String] = []
    private var categories: [String] { isLive ? liveCategories : sampleCategories }
    private var isLive: Bool { L02Live.data != nil }

    /// The 年 wheel: this year and the next one when live; the prototype's fixed 2026–2027 in samples.
    private var yearRange: ClosedRange<Int> {
        guard isLive else { return 2026...2027 }
        let now = Calendar(identifier: .gregorian).component(.year, from: Date())
        return now...(now + 1)
    }

    /// The date a blank 开始 / 结束 field opens the wheels on: today / two days on when live, the prototype days otherwise.
    private func seedDate(_ key: String) -> String {
        guard isLive else { return key == "start" ? "2026-12-12" : "2026-12-14" }
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.date(byAdding: .day, value: key == "start" ? 0 : 2, to: Date()) ?? Date()
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 1, parts.day ?? 1)
    }
    private let categoryEnglish = ["咖啡": "Coffee", "餐饮": "Dining", "书店": "Bookstores", "文创": "Creative goods", "酒吧": "Bars", "展览": "Exhibitions"]

    var body: some View {
        Group {
            if hosted {
                CheinSheetHost(kind: .tall, isDirty: changed, onClose: onClose) { stack }
            } else {
                stack.cheinDirtyGuard(changed)
            }
        }
        .cheinHaptic(.selection, trigger: picks)
        .onAppear {
            draft = session.filter
            minText = "\(draft.minPrice)"
            maxText = "\(draft.maxPrice)"
        }
        .task { await loadCategories() }
    }

    private func loadCategories() async {
        guard map, let data = L02Live.data else { return }
        let result: CheinLoad<[L02LiveCategory]> = await data.l02MapCategories()
        if case .loaded(let items) = result {
            liveCategories = items.map(\.name)
        }
    }

    private var stack: some View {
        CheinSheetRoot {
            CheinTallSheet(title: L02Copy.filter.l02(lang)) { form }
                #if os(iOS)
                // native-ok: the root keeps the approved sheet header; the pushed choice pages show the system bar and back.
                .toolbar(.hidden, for: .navigationBar)
                #endif
                .navigationDestination(item: $page) { shown in
                    switch shown {
                    case .date(let key): datePage(key)
                    case .category: categoryPage
                    }
                }
        }
    }

    /// A swipe down asks 放弃修改 / 继续编辑 only while the draft differs from the filter in use.
    private var changed: Binding<Bool> {
        Binding(
            get: { draft != session.filter },
            set: { if !$0 { draft = session.filter } }
        )
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            if map { merchantBlock }
            heading(CheinCopy(zh: "日期", en: "Date"))
            group {
                dateRow("1", L02Copy.today.l02(lang), last: false)
                dateRow("2", L02Copy.tomorrow.l02(lang), last: false)
                dateRow("3", L02Copy.pickDate.l02(lang), last: true)
            }
            if draft.date == "3" {
                dateRange
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
            heading(L02Copy.price)
            priceBlock
            // Live: the search request carries no sort (L02Live.query), so 最近 would only flip the server order.
            if !isLive {
                heading(CheinCopy(zh: "排序", en: "Sort"))
                group {
                    option(L02Copy.recent.l02(lang), on: draft.recent, last: true) {
                        draft.recent.toggle()
                    }
                }
            }
            actions
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .animation(CheinMotion.push, value: draft.date)
    }

    // MARK: sections

    private var merchantBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            heading(CheinCopy(zh: "商家发现", en: "Discover merchants"))
            group {
                // Live without a 品类 list (still reading, none, or not read): the row is not drawn; a 品类 already
                // picked keeps it, so it can be set back to 全部品类.
                if !categories.isEmpty || !draft.category.isEmpty {
                    option(draft.category.isEmpty ? CheinCopy(zh: "全部品类", en: "All categories").l02(lang) : categoryName(draft.category), on: false, chevron: true, last: false) {
                        page = .category
                    }
                }
                inputRow(CheinCopy(zh: "探索标签", en: "Exploration tags"), text: $draft.tag, last: false)
                inputRow(CheinCopy(zh: "城市角色", en: "City characters"), text: $draft.role, last: true)
            }
        }
    }

    private var dateRange: some View {
        HStack(spacing: CheinSpace.cardGap / 2) {
            Image(systemName: "calendar")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            dateField("start", draft.start, CheinCopy(zh: "开始日期", en: "Start date"))
            Text("-")
                .foregroundStyle(CheinColor.textSecondary)
            dateField("end", draft.end, CheinCopy(zh: "结束日期", en: "End date"))
        }
        .padding(.top, CheinRadius.s - 2)
        .padding(.horizontal, CheinSpace.cardGap / 4)
    }

    private var priceBlock: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            HStack(spacing: CheinRadius.s - 2) {
                priceField(CheinCopy(zh: "最低区间", en: "Lowest range"), access: CheinCopy(zh: "最低价格", en: "Minimum price"), text: $minText) { value in
                    draft.minPrice = min(value, draft.maxPrice)
                }
                priceField(CheinCopy(zh: "最高区间", en: "Highest range"), access: CheinCopy(zh: "最高价格", en: "Maximum price"), text: $maxText) { value in
                    draft.maxPrice = max(value, draft.minPrice)
                }
            }
            L02SRRangeSlider(
                low: Binding(get: { draft.minPrice }, set: { draft.minPrice = $0; minText = "\($0)" }),
                high: Binding(get: { draft.maxPrice }, set: { draft.maxPrice = $0; maxText = "\($0)" }),
                lowLabel: CheinCopy(zh: "最低价格滑块", en: "Minimum price slider").l02(lang),
                highLabel: CheinCopy(zh: "最高价格滑块", en: "Maximum price slider").l02(lang)
            )
            .padding(.horizontal, CheinSpace.cardGap / 4)
            Text(CheinCopy(zh: "价格区间：¥\(draft.minPrice) - ¥\(draft.maxPrice)", en: "Price range: ¥\(draft.minPrice) - ¥\(draft.maxPrice)").l02(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
                .padding(.horizontal, CheinSpace.cardGap / 4)
        }
    }

    /// `.home-search-fbtns`: 重置 (secondary) · 搜索 (white primary).
    private var actions: some View {
        HStack(spacing: CheinRadius.s - 2) {
            CheinButton(L02Copy.reset.l02(lang), kind: .secondary, haptic: .light) {
                withAnimation(CheinMotion.push) { draft = L02Filter() }
                minText = "0"
                maxText = "500"
                session.filter = draft
                session.say(CheinCopy(zh: "已重置筛选", en: "Filters reset"), lang)
            }
            CheinButton(L02Copy.search.l02(lang), identifier: "search.apply") {
                session.filter = draft
                if map {
                    let shown = L02SRMemo.label(draft, lang)
                    session.say(CheinCopy(zh: "已筛选：\(shown)", en: "Filtered: \(shown)"), lang)
                }
                onSearch()
            }
        }
        .padding(.top, CheinSpace.titleToContent)
    }

    // MARK: pushed choice pages

    /// `hs-date`, pushed inside the filter sheet: 开始日期 / 结束日期 over three wheels (年 this year and the next ·
    /// 月 · 日). 确定 in the bar is the only thing that writes the field; back (system) leaves it as it was.
    private func datePage(_ key: String) -> some View {
        HStack(spacing: 0) {
            wheel(CheinCopy(zh: "年", en: "Year"), value: $year, range: yearRange) { CheinCopy(zh: "\($0)年", en: "\($0)") }
            wheel(CheinCopy(zh: "月", en: "Month"), value: $month, range: 1...12) { CheinCopy(zh: "\($0)月", en: Self.monthsEN[$0 - 1]) }
            wheel(CheinCopy(zh: "日", en: "Day"), value: $day, range: 1...31) { CheinCopy(zh: "\($0)日", en: "\($0)") }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CheinColor.sheet.ignoresSafeArea())
        .navigationTitle(key == "start" ? CheinCopy(zh: "开始日期", en: "Start date").l02(lang) : CheinCopy(zh: "结束日期", en: "End date").l02(lang))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L02Copy.confirm.l02(lang)) {
                    picks += 1
                    commitDate(key)
                    page = nil
                }
                .fontWeight(.semibold)
            }
        }
    }

    /// `hs-mcat`, pushed inside the map filter sheet: 全部品类 + the categories (live: the server's), the current one ticked; a pick goes
    /// back to 筛选 with it.
    private var categoryPage: some View {
        ScrollView {
            group {
                ForEach(Array(([""] + categories).enumerated()), id: \.offset) { index, name in
                    cell(name.isEmpty ? CheinCopy(zh: "全部品类", en: "All categories").l02(lang) : categoryName(name), on: draft.category == name, last: index == categories.count) {
                        draft.category = name
                        page = nil
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(CheinColor.sheet.ignoresSafeArea())
        .navigationTitle(CheinCopy(zh: "选择品类", en: "Choose a category").l02(lang))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    /// `.cell` in a `.group`: 17 pt medium title, blue ✓ on the current row.
    private func cell(_ title: String, on: Bool, last: Bool, action: @escaping () -> Void) -> some View {
        Button {
            picks += 1
            action()
        } label: {
            HStack(spacing: CheinSpace.side) {
                Text(title)
                    .font(.chein(.body, weight: .medium))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                if on {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                }
            }
            .padding(.horizontal, CheinSpace.side + 2)
            .frame(minHeight: CheinSpace.rowHeight - 2)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { divider(last) }
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: rows

    private func heading(_ copy: CheinCopy) -> some View {
        Text(copy.l02(lang))
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .l02Wrap()
            .padding(.horizontal, CheinSpace.cardGap / 4)
            .padding(.top, CheinSpace.side)
            .padding(.bottom, CheinRadius.s - 2)
    }

    private func group<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(spacing: 0) { rows() }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m - 2))
            .clipShape(CheinRadius.continuous(CheinRadius.m - 2))
    }

    private func dateRow(_ value: String, _ title: String, last: Bool) -> some View {
        option(title, on: draft.date == value, last: last) {
            draft.date = draft.date == value ? "" : value
        }
    }

    /// `.home-search-opt`: 48 pt row, hairline divider, blue ✓ glyph when chosen.
    private func option(_ title: String, on: Bool, chevron: Bool = false, last: Bool, action: @escaping () -> Void) -> some View {
        Button {
            picks += 1
            action()
        } label: {
            HStack(spacing: CheinSpace.side) {
                Text(title)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Spacer(minLength: CheinSpace.side)
                if on {
                    Image(systemName: "checkmark")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .transition(.scale.combined(with: .opacity))
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum + 4)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) { divider(last) }
            .animation(CheinMotion.pop, value: on)
        }
        .buttonStyle(L02PressStyle(scale: 0.98))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func inputRow(_ placeholder: CheinCopy, text: Binding<String>, last: Bool) -> some View {
        TextField(placeholder.l02(lang), text: text)
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .frame(minHeight: CheinHit.minimum + 4)
            .overlay(alignment: .bottom) { divider(last) }
            .accessibilityLabel(Text(placeholder.l02(lang)))
    }

    @ViewBuilder
    private func divider(_ last: Bool) -> some View {
        if !last {
            Rectangle()
                .fill(CheinColor.secondaryFill)
                .frame(height: 0.5)
                .padding(.leading, CheinSpace.side)
        }
    }

    private func dateField(_ key: String, _ value: String, _ placeholder: CheinCopy) -> some View {
        Button {
            picks += 1
            apply(value.isEmpty ? seedDate(key) : value)
            page = .date(key)
        } label: {
            Text(value.isEmpty ? placeholder.l02(lang) : value)
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(value.isEmpty ? CheinColor.textTertiary : CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .buttonStyle(L02PressStyle(scale: 0.97))
    }

    private func priceField(_ title: CheinCopy, access: CheinCopy, text: Binding<String>, commit: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap / 4 + 2) {
            Text(title.l02(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
            TextField(title.l02(lang), text: text)
                .accessibilityLabel(Text(access.l02(lang)))
                .font(.chein(.subhead, weight: .medium))
                .foregroundStyle(CheinColor.textPrimary)
            #if os(iOS)
                .keyboardType(.numberPad)
            #endif
                .padding(.horizontal, CheinRadius.s)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .onChange(of: text.wrappedValue) {
                    let digits = text.wrappedValue.filter(\.isNumber)
                    commit(min(500, max(0, Int(digits) ?? 0)))
                }
        }
        .frame(maxWidth: .infinity)
    }

    /// English has no 年 / 月 / 日 unit: the year and day read as plain numbers and the month by its short name.
    private static let monthsEN = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    private func wheel(_ title: CheinCopy, value: Binding<Int>, range: ClosedRange<Int>, label: @escaping (Int) -> CheinCopy) -> some View {
        Picker(title.l02(lang), selection: value) {
            ForEach(Array(range), id: \.self) { item in
                Text(verbatim: label(item).l02(lang))
                    .font(.chein(.title3))
                    .tag(item)
            }
        }
        #if os(iOS)
        .pickerStyle(.wheel)
        #endif
        .labelsHidden()
        .frame(maxWidth: .infinity)
        .accessibilityLabel(Text(title.l02(lang)))
    }

    private func categoryName(_ name: String) -> String {
        lang == .en ? (categoryEnglish[name] ?? L02Live.copy(name).l02(.en)) : name
    }

    private func commitDate(_ key: String) {
        // u3-allin-1226: the 日 wheel runs to 31; a day the month does not have (2月31日) becomes its last day instead
        // of a date the query drops without a word.
        var parts = DateComponents()
        parts.year = year
        parts.month = month
        let calendar = Calendar(identifier: .gregorian)
        let last: Int = calendar.date(from: parts).flatMap { calendar.range(of: .day, in: .month, for: $0)?.count } ?? 31
        let value = String(format: "%04d-%02d-%02d", year, month, min(max(day, 1), last))
        if key == "start" { draft.start = value } else { draft.end = value }
    }

    private func apply(_ value: String) {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        if parts.count == 3 {
            year = parts[0]
            month = parts[1]
            day = parts[2]
        }
    }
}

/// The one line a failed pull to refresh shows (search, search-results); a pull that works says nothing.
enum L02SearchPull {
    static let failed = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
}

/// A choice page pushed inside the filter sheet's own stack.
enum L02FilterPage: Hashable {
    case date(String)
    case category
}

struct L02SearchFlow: Layout {
    var spacing: CGFloat = 8
    /// Gap between wrapped rows; `nil` uses `spacing`. Chips with a 44 pt hit frame around a 34 pt capsule pass -2
    /// so the visible capsules sit 8 pt apart (`.a1-recent{gap:8px}`).
    var lineSpacing: CGFloat? = nil

    #if os(Linux)
    init(spacing: CGFloat = 8, lineSpacing: CGFloat? = nil, @ViewBuilder content: () -> some View) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }
    #endif

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        guard width > 0 else {
            let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
            let total = sizes.reduce(CGFloat(0)) { $0 + $1.width } + spacing * CGFloat(max(0, sizes.count - 1))
            return CGSize(width: total, height: sizes.map(\.height).max() ?? 0)
        }
        var x: CGFloat = 0
        var y: CGFloat = 0
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + spacing + size.width > width {
                x = 0
                y += row + (lineSpacing ?? spacing)
                row = 0
            }
            if x > 0 { x += spacing }
            x += size.width
            row = max(row, size.height)
        }
        return CGSize(width: width, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + spacing + size.width > bounds.maxX {
                x = bounds.minX
                y += row + (lineSpacing ?? spacing)
                row = 0
            }
            if x > bounds.minX { x += spacing }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width
            row = max(row, size.height)
        }
    }
}

enum L02ProtoEnglish {
    static let pair: [String: String] = [
        "上海 · 4 个据点 · 约 4 小时": "Shanghai · 4 spots · About 4 hours",
        "上海 · 4 个镜头 · 约 5 小时": "Shanghai · 4 shots · About 5 hours",
        "上海 · 5 个任务 · 约 3 小时": "Shanghai · 5 tasks · About 3 hours",
        "拍照 · 2 小时": "Photo · 2 hours",
        "黄浦区 · 云南南路": "Huangpu District · South Yunnan Road",
        "静安区 · 苏州河": "Jing'an District · Suzhou Creek",
        "浦东新区 · 陆家嘴": "Pudong New Area · Lujiazui",
        "徐汇区 · 武康路": "Xuhui District · Wukang Road",
        "反套路": "Anti-routine",
        "长宁区 · 愚园路": "Changning District · Yuyuan Road",
        "黄浦区 · 外滩": "Huangpu District · The Bund",
        "官方活动": "Official event",
        "剩 6 席": "6 spots left",
        "俱乐部活动": "Club events",
        "剩 12 席": "12 spots left",
        "黄浦区 · 豫园": "Huangpu District · Yu Garden",
        "今晚 19:30 · 外滩 · 剩 6 席": "Tonight 19:30 · the Bund · 6 spots left",
        "阿柚 · 苏州河摄影社 · 昨天": "A-You · Suzhou Creek Photography Club · Yesterday",
        "静安区南苏州路 1247 号 · 08:00-20:00": "1247 South Suzhou Road, Jing'an District · 08:00-20:00",
        "城市据点": "City spot",
        "黄浦区中山东一路 外滩观景平台": "Huangpu District, Zhongshan East 1st Road, Bund viewing platform",
        "徐汇区武康路 393 号": "393 Wukang Road, Xuhui District",
        "黄浦区豫园路 85 号": "85 Yuyuan Road, Huangpu District",
        "「第三个线索我也找到了！老码头那家咖啡店门口。」": "\"I found the third clue too! In front of the coffee shop at Old Dock.\"",
        "商家入驻申请 审核中": "Merchant application Under review",
        "河畔咖啡 · 资料初审预计 1–3 个工作日。": "Riverside Cafe · Initial review takes 1-3 business days.",
        "静安区南苏州路 1247 号（四行仓库对面，河边第二个门）": "1247 Nan Suzhou Rd, Jing'an (opposite Sihang Warehouse, second door by the river)",
        "苏州河边的小咖啡馆，二楼能看到整条河湾。玩家到店出示核销码可兑换一杯手冲。": "A small café on Suzhou Creek; the second floor overlooks the whole bend. Show your code in store for a free pour-over.",
        "寻物": "Lost & found",
        "每天 08:00": "Daily 08:00",
        "上海市静安区南苏州路": "Nan Suzhou Rd, Jing'an, Shanghai",
        "虹口区北苏州路 400 号": "400 N. Suzhou Rd, Hongkou",
        "沿苏州河寻找四个镜头 · 5 小时": "Find four shots along Suzhou Creek · 5 hours",
        "外滩 · 4 小时": "The Bund · 4 hours",
        "周六 14:00 · 武康路 · 免费": "Sat 14:00 · Wukang Road · Free",
        "58 位成员 · 1 个近期团": "58 members · 1 upcoming group",
        "免费加入": "Free to join",
        "探索者 · 外滩夜行俱乐部 · 2 小时前": "Explorer · Bund Night Walk Club · 2 hours ago",
        "胶片计划第二站，光线刚刚好。": "Film plan stop 2, the light is just right.",
        "昨晚的外滩夜行路线太好玩了，第三个线索在老码头。": "Last night's Bund Night Walk route was so much fun. The third clue was at Old Dock.",
        "自由探索 · 4 小时": "Free Explore · 4 hours",
        "自由探索 · 5 小时": "Free Explore · 5 hours",
        "城市剧情 · 3 小时": "City story · 3 hours",
        "中年的一天": "A day in midlife",
        "街头寻味猎人": "Street Food Hunter",
        "苏州河胶片计划": "Suzhou Creek Film Project",
        "城市相机": "City Camera",
        "城市相机漫步": "City Camera walk",
        "外滩夜行": "Bund Night Walk",
        "河畔咖啡": "Riverside Coffee",
        "梧桐书房": "Plane Tree Study",
        "玩法模板": "Game templates",
        "夜游": "Night tours",
        "摄影": "Photography",
        "苏州河": "Suzhou Creek",
        "美食": "Food",
        "夜行": "Night Walk",
        "咖啡": "Coffee",
        "亲子": "Family",
        "城市定向": "City Orienteering",
        // QA-389: the server's category names, with the words the app uses for them elsewhere (one category, one name).
        "城市漫步": "City stroll",
        "摄影打卡": "Photography check-in",
        "历史人文": "History and culture",
        "户外徒步": "Outdoor hiking",
        "解谜冒险": "Puzzle adventure",
        "亲子同行": "Family outings",
        "路线": "Route",
        "1 小时前": "1h ago",
        "搜索类别": "Search categories"
    ]

    static func keyword(_ value: String, _ lang: CheinLang) -> String {
        guard lang == .en, value == "路线" else { return value }
        return "Route"
    }

    static func line(_ value: String, _ lang: CheinLang) -> String {
        guard lang == .en, let mapped = pair[value] else { return value }
        return mapped
    }
}

extension CheinCopy {
    func l02(_ lang: CheinLang) -> String {
        if lang == .en, let mapped = L02ProtoEnglish.pair[zh] {
            return mapped
        }
        return text(lang)
    }
}

/// The 筛选 glass pill beside the search field, on the search landing and on the results page.
struct L02SearchFilterButton: View {
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.cardGap / 4) {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.chein(.body, weight: .semibold))
                Text(L02Copy.filter.l02(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .l02Wrap()
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.s)
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay { Capsule().strokeBorder(CheinColor.textPrimary.opacity(0.14), lineWidth: 0.5) }
        }
        .buttonStyle(L02SearchPressStyle())
        .l02Glass()
        .accessibilityLabel(Text(L02Copy.filter.l02(lang)))
        .accessibilityIdentifier("search.filter")
    }
}

struct L02SearchPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

extension View {
    func l02EdgeBack(_ pop: @escaping () -> Void) -> some View {
        modifier(L02EdgeBack(pop: pop))
    }

    func l02Settle(_ index: Int) -> some View {
        modifier(L02Settle(index: index))
    }

    func l02Glass() -> some View {
        modifier(L02GlassIn())
    }

    func l02PopIn() -> some View {
        modifier(L02PopIn())
    }

    func l02Hold(onTap: @escaping () -> Void, onHold: @escaping () -> Void) -> some View {
        modifier(L02HoldTap(onTap: onTap, onHold: onHold))
    }
}

@MainActor
private struct L02EdgeBack: @preconcurrency ViewModifier {
    let pop: () -> Void
    @State private var drag: CGFloat = 0
    @State private var tracking = false
    @State private var width: CGFloat = 390

    func body(content: Content) -> some View {
        content
            .offset(x: max(0, drag))
            .background(
                GeometryReader { geo in
                    Color.clear.onAppear { width = geo.size.width }
                }
            )
            .animation(tracking ? nil : (drag > width * 0.5 ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel), value: drag)
            .simultaneousGesture(
                DragGesture(minimumDistance: CheinSpace.side)
                    .onChanged { value in
                        guard value.startLocation.x < CheinSpace.sectionTop else { return }
                        tracking = true
                        drag = max(0, value.translation.width)
                    }
                    .onEnded { value in
                        guard value.startLocation.x < CheinSpace.sectionTop else { return }
                        tracking = false
                        if value.translation.width > width * 0.5 {
                            withAnimation(CheinMotion.swipeBackFinish) { drag = width }
                            Task {
                                try? await Task.sleep(nanoseconds: 320_000_000)
                                pop()
                            }
                        } else {
                            withAnimation(CheinMotion.swipeBackCancel) { drag = 0 }
                        }
                    }
            )
    }
}

@MainActor
private struct L02Settle: @preconcurrency ViewModifier {
    let index: Int
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .scaleEffect(on ? 1 : 0.9)
            .offset(y: on ? 0 : CheinSpace.sectionTop)
            .onAppear {
                Task {
                    try? await Task.sleep(nanoseconds: UInt64(index) * 40_000_000)
                    withAnimation(CheinMotion.push) { on = true }
                }
            }
    }
}

@MainActor
private struct L02GlassIn: @preconcurrency ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0.6)
            .scaleEffect(on ? 1 : 0.92)
            .onAppear { withAnimation(CheinMotion.glass) { on = true } }
    }
}

@MainActor
private struct L02PopIn: @preconcurrency ViewModifier {
    @State private var on = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1 : 0.4)
            .opacity(on ? 1 : 0)
            .onAppear { withAnimation(CheinMotion.pop) { on = true } }
    }
}

@MainActor
private struct L02HoldTap: @preconcurrency ViewModifier {
    let onTap: () -> Void
    let onHold: () -> Void
    @State private var down = false
    @State private var armed = false
    @State private var fired = false
    @State private var moved = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(down ? 0.97 : 1)
            .animation(CheinMotion.press, value: down)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !armed {
                            armed = true
                            down = true
                            fired = false
                            moved = false
                            Task {
                                try? await Task.sleep(nanoseconds: 450_000_000)
                                if armed && !moved && !fired {
                                    fired = true
                                    down = false
                                    onHold()
                                }
                            }
                        }
                        if abs(value.translation.width) > 8 || abs(value.translation.height) > 8 {
                            moved = true
                            down = false
                        }
                    }
                    .onEnded { _ in
                        let tap = armed && !fired && !moved
                        armed = false
                        down = false
                        if tap { onTap() }
                    }
            )
    }
}

// Previews use the lane's sample data (外滩 / 夜行 history, 8 hot words, 8 categories; 路线 results).
#Preview("search · parity 1220") {
    L02DiscoverScreen(pageID: "search")
        .preferredColorScheme(.dark)
}

#Preview("search-results · parity 1220") {
    L02DiscoverScreen(pageID: "search-results")
        .preferredColorScheme(.dark)
}
