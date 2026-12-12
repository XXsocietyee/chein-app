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
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        CheinBackButton { session.pop() }
                        Spacer(minLength: CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L02LargeTitle(title: L02Copy.search.text(lang))
                    searchBar
                    if state != "no-history", !session.history.isEmpty {
                        section(CheinCopy(zh: "搜索历史", en: "Search history").text(lang)) {
                            L02TextButton(title: CheinCopy(zh: "清空", en: "Clear").text(lang)) { confirmClear = true }
                        }
                        chipWrap(session.history.map { CheinCopy(zh: $0, en: $0) }) { item in
                            query = item.zh
                            go(item.zh)
                        }
                    }
                    section(CheinCopy(zh: "推荐搜索", en: "Suggested searches").text(lang))
                    chipWrap(L02SearchData.hot) { item in
                        query = item.zh
                        go(item.zh)
                    }
                    if state != "no-category" {
                        section(CheinCopy(zh: "类别", en: "Category").text(lang))
                        categories
                    }
                    CheinButton(CheinCopy(zh: "在地图上找", en: "Find on map").text(lang), kind: .secondary) {
                        session.open(CheinLink.to("search-map"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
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
                    let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !word.isEmpty { session.keyword = word }
                    let next = blank(session.keyword) ? "empty" : "loading"
                    session.open(CheinLink.to("search-results"), state: next)
                    showFilter = false
                }
            }
        }
        .l02Screen()
    }

    private var searchBar: some View {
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
            .frame(minHeight: CheinHit.minimum)
            .background(CheinColor.surface, in: Capsule())
            Button {
                showFilter = true
            } label: {
                HStack(spacing: CheinSpace.cardGap / 2) {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(.chein(.body, weight: .semibold))
                    Text(L02Copy.filter.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .l02Wrap()
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(L02Copy.filter.text(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var categories: some View {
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
                        Task {
                            try? await Task.sleep(nanoseconds: 180_000_000)
                            go(cat.0.zh)
                        }
                    } label: {
                        HStack(spacing: CheinSpace.side) {
                            Image(systemName: cat.1)
                                .font(.chein(.body))
                                .frame(width: CheinSpace.sectionTop, height: CheinSpace.sectionTop)
                                .background(pickedCat == cat.0.zh ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                                .foregroundStyle(pickedCat == cat.0.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                            Text(cat.0.zh == "城市探索" && lang == .en ? "Explore" : cat.0.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(pickedCat == cat.0.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                                .l02Wrap()
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .leading)
                        .background(pickedCat == cat.0.zh ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索类别\(cat.0.zh)", en: "Search category \(cat.0.en)").text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func section(_ title: String) -> some View {
        section(title) { EmptyView() }
    }

    private func section<Trail: View>(_ title: String, @ViewBuilder trailing: () -> Trail) -> some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            Spacer(minLength: CheinSpace.side)
            trailing()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
        .padding(.bottom, CheinSpace.side)
    }

    private func chipWrap(_ items: [CheinCopy], go: @escaping (CheinCopy) -> Void) -> some View {
        L02Flow(spacing: CheinSpace.cardGap) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                L02ChipButton(title: item.text(lang), isOn: false) { go(item) }
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索\(item.zh)", en: "Search \(item.en)").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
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
        session.open(CheinLink.to("search-results"), state: blank(trimmed) ? "empty" : "loading")
    }

    private func blank(_ word: String) -> Bool {
        let v = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return v.hasPrefix("zzz") || v.hasPrefix("xyz") || word.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("无")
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
    @State private var loadedMore = false
    @State private var phase = ""

    private var live: String { phase.isEmpty ? state : phase }

    private var base: [L02Result] {
        let source = L02Results.all + extra
        let pool = live == "club-denied" ? source.filter { $0.type != "club" } : source
        return pool.filter { L02Results.matches($0, filter: session.filter, keyword: "") }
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

    private var activeTab: String {
        tabs.contains(where: { $0.0 == tab }) ? tab : "all"
    }

    private var shown: [L02Result] {
        let ordered = session.filter.recent ? base : base.reversed()
        if activeTab == "all" { return ordered }
        return ordered.filter { $0.type == activeTab }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.pop() }
                    Spacer(minLength: CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                HStack(spacing: CheinSpace.side) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(CheinColor.textSecondary)
                    TextField(CheinCopy(zh: "搜索主题、活动、店铺", en: "Search themes, events, shops").text(lang), text: $query)
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textPrimary)
                        .onSubmit { submit() }
                    L02IconButton(system: "xmark", label: CheinCopy(zh: "清除", en: "Clear")) { query = "" }
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: Capsule())
                .padding(.horizontal, CheinSpace.side)
                if session.filter.isNarrow {
                    L02ChipButton(title: session.filter.summary(lang), isOn: true) {
                        session.filter = L02Filter()
                        tab = "all"
                        session.say(CheinCopy(zh: "已重置筛选", en: "Filters reset"), lang)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if live != "loading", live != "error" {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(tabs, id: \.0) { item in
                                L02ChipButton(title: item.1, isOn: activeTab == item.0) { tab = item.0 }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                bodyContent
            }
            .padding(.bottom, CheinSpace.sectionTop)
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
            L02Skeleton().padding(.horizontal, CheinSpace.side)
        } else if live == "error" {
            L02StateBox(
                title: CheinCopy(zh: "没能完成搜索", en: "Couldn't complete the search").text(lang),
                detail: L02Copy.net.text(lang),
                action: { phase = "normal" },
                actionTitle: L02Copy.retry.text(lang)
            )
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
                resultCard(item)
            }
            if failedMore {
                L02Banner(text: CheinCopy(zh: "这一页没有加载出来", en: "This page didn't load").text(lang), actionTitle: CheinCopy(zh: "重试本页", en: "Retry this page").text(lang)) {
                    loadMore()
                }
            }
            if !loadedMore, !failedMore {
                CheinButton(CheinCopy(zh: "加载更多", en: "Load more").text(lang), kind: .secondary) { loadMore() }
                    .padding(.horizontal, CheinSpace.side)
            }
            if loadedMore {
                Text(L02Copy.noMore.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
            L02TextButton(title: CheinCopy(zh: "重新搜索", en: "Search again").text(lang)) {
                phase = "loading"
                loadedMore = false
                extra = []
                failedMore = false
                Task {
                    try? await Task.sleep(nanoseconds: L02Timing.toast)
                    phase = blank(query) ? "empty" : "normal"
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func resultCard(_ item: L02Result) -> some View {
        switch item.type {
        case "topic":
            Button { openResult(item) } label: { topicCard(item) }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "查看主题：\(item.title.zh)", en: "View theme: \(item.title.en)").text(lang)))
        case "template":
            Button { openResult(item) } label: { templateCard(item) }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "查看\(item.label.zh)：\(item.title.zh)", en: "View \(item.label.en): \(item.title.en)").text(lang)))
        case "club":
            Button { openResult(item) } label: { clubCard(item) }
                .buttonStyle(.plain)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "查看俱乐部：\(item.title.zh)", en: "View club: \(item.title.en)").text(lang)))
        case "merchant":
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Button { openResult(item) } label: { rowBody(item, openNote: CheinCopy(zh: "商家 · 营业中", en: "Merchant · Open")) }
                    .buttonStyle(.plain)
                CheinButton(CheinCopy(zh: "到店权益", en: "In-store benefits").text(lang), kind: .secondary) {
                    session.open(CheinLink.to("poi-detail"))
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .contain)
        default:
            Button { openResult(item) } label: { rowBody(item, openNote: item.label) }
                .buttonStyle(.plain)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
        }
    }

    private func topicCard(_ item: L02Result) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            ZStack(alignment: .topLeading) {
                CheinColor.secondaryFill
                Image(systemName: "map")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(CheinCopy(zh: "主题", en: "Themes").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.cardGap / 2)
                    .background(CheinColor.ground.opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                    .padding(CheinSpace.side)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(item.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                tagRow(item.tags)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func templateCard(_ item: L02Result) -> some View {
        ZStack(alignment: .bottomLeading) {
            CheinColor.secondaryFill
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(item.label.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.cardGap / 2)
                    .background(CheinColor.ground.opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                Text(item.title.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(item.detail.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    Text(L02Copy.view.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
            }
            .padding(CheinSpace.side)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func clubCard(_ item: L02Result) -> some View {
        ZStack(alignment: .bottomLeading) {
            CheinColor.secondaryFill
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Text(CheinCopy(zh: "俱乐部", en: "Club").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.ground.opacity(0.45), in: Capsule())
                Text(item.title.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                HStack(spacing: CheinSpace.side) {
                    if let tag = item.tags.first {
                        Text(tag.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    Spacer(minLength: CheinSpace.side)
                    Text(L02Copy.view.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
            }
            .padding(CheinSpace.side)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func rowBody(_ item: L02Result, openNote: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            ZStack {
                CheinColor.secondaryFill
                Image(systemName: item.type == "merchant" ? "storefront" : item.type == "activity" ? "flag" : "text.bubble")
                    .font(.chein(.title3))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(width: CheinSpace.rowHeight + CheinSpace.side, height: CheinSpace.rowHeight + CheinSpace.side)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(openNote.text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l02Wrap()
                Text(item.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.detail.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                tagRow(item.tags)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if item.type != "merchant" {
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
    }

    @ViewBuilder
    private func tagRow(_ tags: [CheinCopy]) -> some View {
        if !tags.isEmpty {
            L02Flow(spacing: CheinSpace.cardGap) {
                ForEach(tags, id: \.zh) { tag in
                    Text(tag.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.sectionTop)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
        }
    }

    private func openResult(_ item: L02Result) {
        let id: String
        switch item.type {
        case "topic": id = CheinLink.to("topic-detail")
        case "activity": id = CheinLink.to("activity-detail")
        case "template": id = CheinLink.to("template-detail")
        case "post": id = CheinLink.to("square")
        case "club": id = CheinLink.to("club-detail")
        case "merchant": id = CheinLink.to("poi-detail")
        default: id = CheinLink.to(item.page)
        }
        session.open(id)
    }

    private func loadMore() {
        extra = L02Results.more
        failedMore = false
        loadedMore = true
    }

    private func submit() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            session.say(L02Copy.needKeyword, lang)
            return
        }
        session.history.removeAll { $0 == trimmed }
        session.history.insert(trimmed, at: 0)
        if session.history.count > 10 { session.history = Array(session.history.prefix(10)) }
        session.keyword = trimmed
        phase = "loading"
        loadedMore = false
        extra = []
        tab = "all"
        Task {
            try? await Task.sleep(nanoseconds: L02Timing.toast)
            phase = blank(trimmed) ? "empty" : "normal"
        }
    }

    private func blank(_ word: String) -> Bool {
        let v = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return v.hasPrefix("zzz") || v.hasPrefix("xyz") || word.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("无")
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
    @State private var year = 2026
    @State private var month = 12
    @State private var day = 12
    @State private var showCategories = false
    @State private var minText = "0"
    @State private var maxText = "500"

    private let categories = ["咖啡", "餐饮", "书店", "文创", "酒吧", "展览"]

    var body: some View {
        ZStack {
            L02Cover(title: L02Copy.filter.text(lang), onClose: onClose) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    if map {
                        Text(CheinCopy(zh: "商家发现", en: "Merchant discovery").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Button { showCategories = true } label: {
                            optionRow(draft.category.isEmpty ? CheinCopy(zh: "全部品类", en: "All categories").text(lang) : draft.category, on: !draft.category.isEmpty)
                        }
                        .buttonStyle(.plain)
                        CheinField(CheinCopy(zh: "探索标签", en: "Exploration tags").text(lang), text: $draft.tag)
                        CheinField(CheinCopy(zh: "城市角色", en: "City characters").text(lang), text: $draft.role)
                    }
                    Text(CheinCopy(zh: "日期", en: "Date").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    VStack(spacing: 0) {
                        dateRow("1", L02Copy.today.text(lang))
                        dateRow("2", L02Copy.tomorrow.text(lang))
                        dateRow("3", L02Copy.pickDate.text(lang))
                    }
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    if draft.date == "3" {
                        HStack(spacing: CheinSpace.cardGap) {
                            dateField("start", draft.start, CheinCopy(zh: "开始日期", en: "Start date"))
                            Text("–")
                                .foregroundStyle(CheinColor.textSecondary)
                            dateField("end", draft.end, CheinCopy(zh: "结束日期", en: "End date"))
                        }
                    }
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                    Text(L02Copy.price.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    HStack(spacing: CheinSpace.cardGap) {
                        priceField(CheinCopy(zh: "最低区间", en: "Lowest range"), access: CheinCopy(zh: "最低价格", en: "Minimum price"), text: $minText) { value in
                            draft.minPrice = min(value, max(0, draft.maxPrice - 10))
                            minText = "\(draft.minPrice)"
                        }
                        priceField(CheinCopy(zh: "最高区间", en: "Highest range"), access: CheinCopy(zh: "最高价格", en: "Maximum price"), text: $maxText) { value in
                            draft.maxPrice = max(value, min(500, draft.minPrice + 10))
                            maxText = "\(draft.maxPrice)"
                        }
                    }
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        Text(CheinCopy(zh: "最低", en: "Lowest").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        Slider(value: Binding(get: { Double(draft.minPrice) }, set: { new in
                            draft.minPrice = min(Int(new), draft.maxPrice - 10)
                            minText = "\(draft.minPrice)"
                        }), in: 0...500, step: 10)
                        .tint(CheinColor.accent)
                        .accessibilityLabel(Text(CheinCopy(zh: "最低价格滑块", en: "Minimum price slider").text(lang)))
                        Text(CheinCopy(zh: "最高", en: "Highest").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        Slider(value: Binding(get: { Double(draft.maxPrice) }, set: { new in
                            draft.maxPrice = max(Int(new), draft.minPrice + 10)
                            maxText = "\(draft.maxPrice)"
                        }), in: 0...500, step: 10)
                        .tint(CheinColor.accent)
                        .accessibilityLabel(Text(CheinCopy(zh: "最高价格滑块", en: "Maximum price slider").text(lang)))
                    }
                    .accessibilityElement(children: .contain)
                    Text(CheinCopy(zh: "价格区间：¥\(draft.minPrice) - ¥\(draft.maxPrice)", en: "Price range: ¥\(draft.minPrice) - ¥\(draft.maxPrice)").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                    }
                    Text(CheinCopy(zh: "排序", en: "Sort").text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Button { draft.recent.toggle() } label: {
                        optionRow(L02Copy.recent.text(lang), on: draft.recent)
                    }
                    .buttonStyle(.plain)
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L02Copy.reset.text(lang), kind: .secondary) {
                            draft = L02Filter()
                            minText = "0"
                            maxText = "500"
                            session.filter = draft
                            session.say(CheinCopy(zh: "已重置筛选", en: "Filters reset"), lang)
                        }
                        CheinButton(L02Copy.search.text(lang)) {
                            session.filter = draft
                            if map {
                                var parts: [String] = []
                                if draft.date == "1" { parts.append(L02Copy.today.text(lang)) }
                                if draft.date == "2" { parts.append(L02Copy.tomorrow.text(lang)) }
                                if draft.date == "3" { parts.append(CheinCopy(zh: "自选日期", en: "Custom dates").text(lang)) }
                                parts.append("¥\(draft.minPrice)-\(draft.maxPrice)")
                                let shown = parts.joined(separator: " · ")
                                session.say(CheinCopy(zh: "已筛选：\(shown)", en: "Filtered: \(shown)"), lang)
                            }
                            onSearch()
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
            if picking != nil {
                L02Cover(
                    title: picking == "start" ? CheinCopy(zh: "开始日期", en: "Start date").text(lang) : CheinCopy(zh: "结束日期", en: "End date").text(lang),
                    onClose: { picking = nil }
                ) {
                    HStack(spacing: CheinSpace.side) {
                        L02TextButton(title: L02Copy.cancel.text(lang)) { picking = nil }
                        Spacer(minLength: CheinSpace.side)
                        L02TextButton(title: L02Copy.confirm.text(lang)) { commitDate() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        wheel(CheinCopy(zh: "年", en: "Year").text(lang), value: year, range: 2026...2027) { year = $0 }
                        wheel(CheinCopy(zh: "月", en: "Month").text(lang), value: month, range: 1...12) { month = $0 }
                        wheel(CheinCopy(zh: "日", en: "Day").text(lang), value: day, range: 1...31) { day = $0 }
                    }
                    .padding(CheinSpace.side)
                }
            }
            if showCategories {
                L02Cover(title: CheinCopy(zh: "选择品类", en: "Choose a category").text(lang), onClose: { showCategories = false }) {
                    ForEach(Array(( [""] + categories ).enumerated()), id: \.offset) { _, name in
                        let title = name.isEmpty ? CheinCopy(zh: "全部品类", en: "All categories").text(lang) : name
                        CheinRow(title, value: draft.category == name ? "✓" : nil) {
                            draft.category = name
                            showCategories = false
                        }
                    }
                }
            }
        }
        .onAppear {
            draft = session.filter
            minText = "\(draft.minPrice)"
            maxText = "\(draft.maxPrice)"
        }
    }

    private func dateRow(_ value: String, _ title: String) -> some View {
        Button {
            draft.date = draft.date == value ? "" : value
        } label: {
            optionRow(title, on: draft.date == value)
        }
        .buttonStyle(.plain)
    }

    private func optionRow(_ title: String, on: Bool) -> some View {
        HStack(spacing: CheinSpace.side) {
            Text(title)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .l02Wrap()
            Spacer(minLength: CheinSpace.side)
            if on {
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    private func dateField(_ key: String, _ value: String, _ placeholder: CheinCopy) -> some View {
        Button {
            apply(value.isEmpty ? (key == "start" ? "2026-12-12" : "2026-12-14") : value)
            picking = key
        } label: {
            Text(value.isEmpty ? placeholder.text(lang) : value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(value.isEmpty ? CheinColor.textTertiary : CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .buttonStyle(.plain)
    }

    private func commitDate() {
        let value = String(format: "%04d-%02d-%02d", year, month, day)
        if picking == "start" { draft.start = value } else { draft.end = value }
        picking = nil
    }

    private func apply(_ value: String) {
        let parts = value.split(separator: "-").compactMap { Int($0) }
        if parts.count == 3 {
            year = parts[0]
            month = parts[1]
            day = parts[2]
        }
    }

    private func priceField(_ title: CheinCopy, access: CheinCopy, text: Binding<String>, commit: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Text(title.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
            TextField(title.text(lang), text: text)
                .accessibilityLabel(Text(access.text(lang)))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .onSubmit {
                    let digits = text.wrappedValue.filter(\.isNumber)
                    commit(min(500, Int(digits) ?? 0))
                }
        }
    }

    private func wheel(_ title: String, value: Int, range: ClosedRange<Int>, set: @escaping (Int) -> Void) -> some View {
        VStack(spacing: CheinSpace.cardGap) {
            Text(title)
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
            Button { if value < range.upperBound { set(value + 1) } } label: {
                Image(systemName: "chevron.up")
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .foregroundStyle(CheinColor.textPrimary)
            Text("\(value)")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
            Button { if value > range.lowerBound { set(value - 1) } } label: {
                Image(systemName: "chevron.down")
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(.plain)
            .foregroundStyle(CheinColor.textPrimary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct L02Flow: Layout {
    var spacing: CGFloat = 8

    #if os(Linux)
    init(spacing: CGFloat = 8, @ViewBuilder content: () -> some View) {
        self.spacing = spacing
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
                y += row + spacing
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
                y += row + spacing
                row = 0
            }
            if x > bounds.minX { x += spacing }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width
            row = max(row, size.height)
        }
    }
}
