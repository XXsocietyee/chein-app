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
                    L02LargeTitle(title: L02Copy.search.l02(lang))
                    searchBar
                    if state != "no-history", !session.history.isEmpty {
                        section(CheinCopy(zh: "搜索历史", en: "Search history").l02(lang)) {
                            L02TextButton(title: CheinCopy(zh: "清空", en: "Clear").l02(lang)) { confirmClear = true }
                        }
                        chipWrap(session.history.map { CheinCopy(zh: $0, en: $0) }) { item in
                            query = item.zh
                            go(item.zh)
                        }
                    }
                    section(CheinCopy(zh: "推荐搜索", en: "Suggested searches").l02(lang))
                    chipWrap(L02SearchData.hot) { item in
                        query = item.zh
                        go(item.zh)
                    }
                    if state != "no-category" {
                        section(CheinCopy(zh: "类别", en: "Category").l02(lang))
                        categories
                    }
                    CheinButton(CheinCopy(zh: "在地图上找", en: "Find on map").l02(lang), kind: .secondary) {
                        session.open(CheinLink.to("search-map"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.sectionTop)
                    .padding(.bottom, CheinSpace.sectionTop)
                }
            }
            if confirmClear {
                L02ConfirmCard(
                    title: CheinCopy(zh: "清空搜索历史？", en: "Clear search history?").l02(lang),
                    message: CheinCopy(zh: "只清除这台设备上最近 10 条搜索记录。", en: "Only clears the 10 most recent searches on this device.").l02(lang),
                    confirm: CheinCopy(zh: "清空", en: "Clear").l02(lang),
                    cancel: L02Copy.cancel.l02(lang),
                    onConfirm: {
                        session.history = []
                        confirmClear = false
                        session.replaceState("no-history")
                    },
                    onCancel: { confirmClear = false }
                )
                .l02Pop(onDismiss: { confirmClear = false })
                .transition(.scale.combined(with: .opacity))
            }
            if showFilter {
                L02FilterSheet(map: false, onClose: { showFilter = false }) {
                    let word = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !word.isEmpty { session.keyword = word }
                    let next = blank(session.keyword) ? "empty" : "loading"
                    session.open(CheinLink.to("search-results"), state: next)
                    showFilter = false
                }
                .l02Sheet(onDismiss: { showFilter = false })
                .transition(.move(edge: .bottom))
            }
        }
        .animation(CheinMotion.pop, value: confirmClear)
        .animation(CheinMotion.sheet, value: showFilter)
        .l02Screen()
        .l02EdgeBack { session.pop() }
    }

    private var searchBar: some View {
        HStack(spacing: CheinSpace.cardGap) {
            HStack(spacing: CheinSpace.side) {
                Image(systemName: "magnifyingglass")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                TextField(CheinCopy(zh: "搜索主题、活动、店铺", en: "Search themes, events, shops").l02(lang), text: $query)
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
                    Text(L02Copy.filter.l02(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .l02Wrap()
                }
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(L02SearchPressStyle())
            .l02Glass()
            .accessibilityLabel(Text(L02Copy.filter.l02(lang)))
        }
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var categories: some View {
        if state == "loading" {
            L02Skeleton().padding(.horizontal, CheinSpace.side)
            L02Skeleton().padding(.horizontal, CheinSpace.side)
        } else if state == "error" {
            L02Banner(text: CheinCopy(zh: "类别加载失败", en: "Couldn’t load categories").l02(lang), actionTitle: L02Copy.retry.l02(lang)) {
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
                            Text(cat.0.zh == "城市探索" && lang == .en ? "Explore" : cat.0.l02(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(pickedCat == cat.0.zh ? CheinColor.primaryText : CheinColor.textPrimary)
                                .l02Wrap()
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.fieldHeight, alignment: .leading)
                        .background(pickedCat == cat.0.zh ? CheinColor.primaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L02SearchPressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索类别\(cat.0.zh)", en: "Search categories \(cat.0.zh == "城市探索" ? "City exploration" : cat.0.l02(.en))").l02(lang)))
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
        L02SearchFlow(spacing: CheinSpace.cardGap) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                L02ChipButton(title: item.l02(lang), isOn: false) { go(item) }
                    .accessibilityLabel(Text(CheinCopy(zh: "搜索\(item.zh)", en: "Search \(item.en)").l02(lang)))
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
    @State private var heldClub: L02Result?
    @State private var clubShare: L02Result?
    @State private var zoomID = ""

    private var live: String { phase.isEmpty ? state : phase }

    private var base: [L02Result] {
        let source = L02Results.all + extra
        let pool = live == "club-denied" ? source.filter { $0.type != "club" } : source
        return pool.filter { L02Results.matches($0, filter: session.filter, keyword: "") }
    }

    private var tabs: [(String, String)] {
        var rows = [("all", L02Copy.all.l02(lang))]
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
            if count > 0 { rows.append((pair.0, "\(pair.1.l02(lang)) \(count)")) }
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
                    TextField(CheinCopy(zh: "搜索主题、活动、店铺", en: "Search themes, events, shops").l02(lang), text: queryField)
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
                    L02ChipButton(title: filterChip, isOn: true) {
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
        .overlay {
            if let item = heldClub {
                L02Menu(
                    title: CheinCopy(zh: "俱乐部", en: "Club").l02(lang),
                    rows: [
                        (L02Copy.share.l02(lang), false, { heldClub = nil; clubShare = item }),
                        (CheinCopy(zh: "收藏", en: "Save").l02(lang), false, {
                            heldClub = nil
                            session.say(CheinCopy(zh: "已收藏，可在 我的 → 收藏 查看", en: "Saved. Find it in Me → Saved"), lang)
                        }),
                        (L02Copy.copyLink.l02(lang), false, {
                            heldClub = nil
                            session.say(L02Copy.linkCopied, lang)
                        }),
                        (CheinCopy(zh: "预览", en: "Preview").l02(lang), false, {
                            heldClub = nil
                            zoomOpen(item)
                        }),
                        (CheinCopy(zh: "不感兴趣", en: "Not interested").l02(lang), false, {
                            heldClub = nil
                            session.say(CheinCopy(zh: "将减少类似内容", en: "You'll see less like this"), lang)
                        })
                    ],
                    onClose: { heldClub = nil }
                )
                .l02Pop(onDismiss: { heldClub = nil })
                .transition(.scale.combined(with: .opacity))
            }
            if clubShare != nil {
                L02SharePanel(onClose: { clubShare = nil }) { outcome in
                    clubShare = nil
                    session.say(outcome, lang)
                }
                .l02Sheet(sunk: false, onDismiss: { clubShare = nil })
                .transition(.move(edge: .bottom))
            }
        }
        .animation(CheinMotion.pop, value: heldClub?.id)
        .animation(CheinMotion.sheet, value: clubShare?.id)
        .l02Screen()
        .l02EdgeBack { session.pop() }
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
                title: CheinCopy(zh: "没能完成搜索", en: "Couldn't complete the search").l02(lang),
                detail: L02Copy.net.l02(lang),
                action: { phase = "normal" },
                actionTitle: L02Copy.retry.l02(lang)
            )
        } else if live == "empty" || shown.isEmpty {
            L02StateBox(
                title: CheinCopy(zh: "没有找到", en: "Not found").l02(lang),
                detail: CheinCopy(zh: "没有和「\(query)」相关的主题、活动、帖文、俱乐部或商家", en: "Nothing about “\(L02ProtoEnglish.keyword(query, .en))” in themes, events, posts, clubs, or shops").l02(lang),
                action: { session.pop() },
                actionTitle: CheinCopy(zh: "换个关键词", en: "Try another keyword").l02(lang),
                primary: false
            )
        } else {
            if live == "club-denied" {
                L02Banner(text: CheinCopy(zh: "俱乐部搜索暂不可用，其余结果正常显示", en: "Club search is unavailable; other results show normally").l02(lang))
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                resultCard(item)
                    .l02Settle(index)
            }
            if failedMore {
                L02Banner(text: CheinCopy(zh: "这一页没有加载出来", en: "This page didn't load").l02(lang), actionTitle: CheinCopy(zh: "重试本页", en: "Retry this page").l02(lang)) {
                    loadMore()
                }
            }
            if !loadedMore, !failedMore {
                CheinButton(CheinCopy(zh: "加载更多", en: "Load more").l02(lang), kind: .secondary) { loadMore() }
                    .padding(.horizontal, CheinSpace.side)
            }
            if loadedMore {
                Text(L02Copy.noMore.l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(maxWidth: .infinity)
            }
            L02TextButton(title: CheinCopy(zh: "重新搜索", en: "Search again").l02(lang)) {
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
                .buttonStyle(L02SearchPressStyle())
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "查看主题：\(item.title.zh)", en: "View theme: \(item.title.en)").l02(lang)))
        case "template":
            Button { openResult(item) } label: { templateCard(item) }
                .buttonStyle(L02SearchPressStyle())
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text(CheinCopy(zh: "查看玩法模板：\(item.title.zh)", en: "View template: \(item.title.en)").l02(lang)))
        case "club":
            clubCard(item)
                .padding(.horizontal, CheinSpace.side)
                .scaleEffect(zoomID == item.id ? 1.04 : 1)
                .animation(CheinMotion.push, value: zoomID)
                .l02Hold(onTap: { zoomOpen(item) }, onHold: { heldClub = item })
                .accessibilityLabel(Text(CheinCopy(zh: "查看俱乐部：\(item.title.zh)", en: "View club: \(item.title.en)").l02(lang)))
        case "merchant":
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Button { openResult(item) } label: { rowBody(item, openNote: CheinCopy(zh: "商家 · 营业中", en: "Merchant · Open")) }
                    .buttonStyle(L02SearchPressStyle())
                CheinButton(CheinCopy(zh: "到店权益", en: "In-store benefits").l02(lang), kind: .secondary) {
                    session.open(CheinLink.to("poi-detail"))
                }
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "查看商家：\(item.title.zh)", en: "View merchant: \(item.title.en)").l02(lang)))
        default:
            Button { openResult(item) } label: { rowBody(item, openNote: item.label) }
                .buttonStyle(L02SearchPressStyle())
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
                Text(CheinCopy(zh: "主题", en: "Themes").l02(lang))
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
                Text(item.title.l02(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.detail.l02(lang))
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
                Text(item.label.l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.cardGap / 2)
                    .background(CheinColor.ground.opacity(0.55), in: CheinRadius.continuous(CheinRadius.xs))
                Text(item.title.l02(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(item.detail.l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l02Wrap()
                    Spacer(minLength: CheinSpace.side)
                    Text(L02Copy.view.l02(lang))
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
                Text(CheinCopy(zh: "俱乐部", en: "Club").l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.ground.opacity(0.45), in: Capsule())
                Text(item.title.l02(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.detail.l02(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l02Wrap()
                HStack(spacing: CheinSpace.side) {
                    if let tag = item.tags.first {
                        Text(tag.l02(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    Spacer(minLength: CheinSpace.side)
                    Text(L02Copy.view.l02(lang))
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
                Text(openNote.l02(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l02Wrap()
                Text(item.title.l02(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l02Wrap()
                Text(item.detail.l02(lang))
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
            L02SearchFlow(spacing: CheinSpace.cardGap) {
                ForEach(tags, id: \.zh) { tag in
                    Text(tag.l02(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.sectionTop)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
            }
        }
    }

    private var queryField: Binding<String> {
        Binding(
            get: { L02ProtoEnglish.keyword(query, lang) },
            set: { incoming in
                if lang == .en, incoming == "Route" { query = "路线" }
                else { query = incoming }
            }
        )
    }

    private var filterChip: String {
        let title = session.filter.summary(lang)
        guard lang == .en else { return title }
        return title.replacingOccurrences(of: "Custom dates", with: "Choose dates")
    }

    private func zoomOpen(_ item: L02Result) {
        withAnimation(CheinMotion.push) { zoomID = item.id }
        Task {
            try? await Task.sleep(nanoseconds: 280_000_000)
            openResult(item)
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
            L02Cover(title: L02Copy.filter.l02(lang), onClose: onClose) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    if map {
                        Text(CheinCopy(zh: "商家发现", en: "Discover merchants").l02(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Button { showCategories = true } label: {
                            optionRow(draft.category.isEmpty ? CheinCopy(zh: "全部品类", en: "All categories").l02(lang) : draft.category, on: !draft.category.isEmpty)
                        }
                        .buttonStyle(L02SearchPressStyle())
                        CheinField(CheinCopy(zh: "探索标签", en: "Exploration tags").l02(lang), text: $draft.tag)
                        CheinField(CheinCopy(zh: "城市角色", en: "City characters").l02(lang), text: $draft.role)
                    }
                    Text(CheinCopy(zh: "日期", en: "Date").l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    VStack(spacing: 0) {
                        dateRow("1", L02Copy.today.l02(lang))
                        dateRow("2", L02Copy.tomorrow.l02(lang))
                        dateRow("3", L02Copy.pickDate.l02(lang))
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
                    Text(L02Copy.price.l02(lang))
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
                        Text(CheinCopy(zh: "最低", en: "Lowest").l02(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        Slider(value: Binding(get: { Double(draft.minPrice) }, set: { new in
                            draft.minPrice = min(Int(new), draft.maxPrice - 10)
                            minText = "\(draft.minPrice)"
                        }), in: 0...500, step: 10)
                        .tint(CheinColor.accent)
                        .accessibilityLabel(Text(CheinCopy(zh: "最低价格滑块", en: "Minimum price slider").l02(lang)))
                        Text(CheinCopy(zh: "最高", en: "Highest").l02(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                        Slider(value: Binding(get: { Double(draft.maxPrice) }, set: { new in
                            draft.maxPrice = max(Int(new), draft.minPrice + 10)
                            maxText = "\(draft.maxPrice)"
                        }), in: 0...500, step: 10)
                        .tint(CheinColor.accent)
                        .accessibilityLabel(Text(CheinCopy(zh: "最高价格滑块", en: "Maximum price slider").l02(lang)))
                    }
                    .accessibilityElement(children: .contain)
                    Text(CheinCopy(zh: "价格区间：¥\(draft.minPrice) - ¥\(draft.maxPrice)", en: "Price range: ¥\(draft.minPrice) - ¥\(draft.maxPrice)").l02(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l02Wrap()
                    }
                    Text(CheinCopy(zh: "排序", en: "Sort").l02(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Button { draft.recent.toggle() } label: {
                        optionRow(L02Copy.recent.l02(lang), on: draft.recent)
                    }
                    .buttonStyle(L02SearchPressStyle())
                    HStack(spacing: CheinSpace.cardGap) {
                        CheinButton(L02Copy.reset.l02(lang), kind: .secondary) {
                            draft = L02Filter()
                            minText = "0"
                            maxText = "500"
                            session.filter = draft
                            session.say(CheinCopy(zh: "已重置筛选", en: "Filters reset"), lang)
                        }
                        CheinButton(L02Copy.search.l02(lang)) {
                            session.filter = draft
                            if map {
                                var parts: [String] = []
                                if draft.date == "1" { parts.append(L02Copy.today.l02(lang)) }
                                if draft.date == "2" { parts.append(L02Copy.tomorrow.l02(lang)) }
                                if draft.date == "3" { parts.append(CheinCopy(zh: "自选日期", en: "Choose dates").l02(lang)) }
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
            .scaleEffect(picking != nil || showCategories ? 0.92 : 1)
            .animation(CheinMotion.sheet, value: picking != nil || showCategories)
            if picking != nil {
                L02Cover(
                    title: picking == "start" ? CheinCopy(zh: "开始日期", en: "Start date").l02(lang) : CheinCopy(zh: "结束日期", en: "End date").l02(lang),
                    onClose: { picking = nil }
                ) {
                    HStack(spacing: CheinSpace.side) {
                        L02TextButton(title: L02Copy.cancel.l02(lang)) { picking = nil }
                        Spacer(minLength: CheinSpace.side)
                        L02TextButton(title: L02Copy.confirm.l02(lang)) { commitDate() }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        wheel(CheinCopy(zh: "年", en: "Year").l02(lang), value: year, range: 2026...2027) { year = $0 }
                        wheel(CheinCopy(zh: "月", en: "Month").l02(lang), value: month, range: 1...12) { month = $0 }
                        wheel(CheinCopy(zh: "日", en: "Day").l02(lang), value: day, range: 1...31) { day = $0 }
                    }
                    .padding(CheinSpace.side)
                }
                .l02Sheet(onDismiss: { picking = nil })
                .transition(.move(edge: .bottom))
            }
            if showCategories {
                L02Cover(title: CheinCopy(zh: "选择品类", en: "Choose a category").l02(lang), onClose: { showCategories = false }) {
                    ForEach(Array(( [""] + categories ).enumerated()), id: \.offset) { _, name in
                        let title = name.isEmpty ? CheinCopy(zh: "全部品类", en: "All categories").l02(lang) : name
                        CheinRow(title, value: draft.category == name ? "✓" : nil) {
                            draft.category = name
                            showCategories = false
                        }
                    }
                }
                .l02Sheet(onDismiss: { showCategories = false })
                .transition(.move(edge: .bottom))
            }
        }
        .animation(CheinMotion.sheet, value: picking)
        .animation(CheinMotion.sheet, value: showCategories)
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
        .buttonStyle(L02SearchPressStyle())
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
            Text(value.isEmpty ? placeholder.l02(lang) : value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(value.isEmpty ? CheinColor.textTertiary : CheinColor.textPrimary)
                .l02Wrap()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        }
        .buttonStyle(L02SearchPressStyle())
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
            Text(title.l02(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .l02Wrap()
            TextField(title.l02(lang), text: text)
                .accessibilityLabel(Text(access.l02(lang)))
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
            .buttonStyle(L02SearchPressStyle())
            .foregroundStyle(CheinColor.textPrimary)
            Text("\(value)")
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
            Button { if value > range.lowerBound { set(value - 1) } } label: {
                Image(systemName: "chevron.down")
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L02SearchPressStyle())
            .foregroundStyle(CheinColor.textPrimary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct L02SearchFlow: Layout {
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

enum L02ProtoEnglish {
    static let pair: [String: String] = [
        "上海 · 4 个据点 · 约 4 小时": "Shanghai · 4 stops · About 4 hours",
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
        "城市据点": "City bases",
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
        "玩法模板": "Gameplay templates",
        "夜游": "Night tours",
        "摄影": "Photography",
        "苏州河": "Suzhou Creek",
        "美食": "Food",
        "夜行": "Night walk",
        "咖啡": "Coffee",
        "亲子": "Family",
        "城市定向": "City Orienteering",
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

struct L02SearchPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

extension View {
    func l02Sheet(sunk: Bool = false, onDismiss: @escaping () -> Void) -> some View {
        modifier(L02SheetMotion(sunk: sunk, onDismiss: onDismiss))
    }

    func l02Pop(onDismiss: @escaping () -> Void) -> some View {
        modifier(L02PopScrim(onDismiss: onDismiss))
    }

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
private struct L02SheetMotion: @preconcurrency ViewModifier {
    var sunk: Bool
    let onDismiss: () -> Void
    @State private var drag: CGFloat = 0
    @State private var tracking = false

    func body(content: Content) -> some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            ZStack(alignment: .bottom) {
                Color.black.opacity(Double(0.5 * max(CGFloat(0), CGFloat(1) - max(CGFloat(0), drag) / height)))
                    .ignoresSafeArea()
                    .onTapGesture { dismiss(height) }
                VStack(spacing: CheinSpace.cardGap) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: CheinSpace.sectionTop, height: 5)
                        .padding(.top, CheinSpace.cardGap)
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                        .gesture(pull(height))
                    content
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                .background(CheinColor.ground)
                .clipShape(CheinRadius.continuous(CheinRadius.sheet))
                .scaleEffect(sunk ? 0.92 : 1)
                .offset(y: max(0, drag))
                .overlay(alignment: .top) {
                    Color.clear
                        .frame(height: CheinHit.minimum)
                        .padding(.horizontal, CheinHit.minimum)
                        .contentShape(Rectangle())
                        .gesture(pull(height))
                        .padding(.top, CheinSpace.sectionTop)
                }
            }
            .animation(tracking ? nil : CheinMotion.sheet, value: drag)
            .animation(CheinMotion.sheet, value: sunk)
        }
        .ignoresSafeArea()
    }

    private func pull(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                tracking = true
                let raw = value.translation.height
                if raw < 0 {
                    drag = -CGFloat(pow(Double(-raw), 0.7))
                } else {
                    drag = raw
                }
            }
            .onEnded { value in
                tracking = false
                if value.translation.height > height * 0.5 {
                    dismiss(height)
                } else {
                    withAnimation(CheinMotion.sheet) { drag = 0 }
                }
            }
    }

    private func dismiss(_ height: CGFloat) {
        tracking = false
        withAnimation(CheinMotion.sheet) { drag = height }
        Task {
            try? await Task.sleep(nanoseconds: 360_000_000)
            onDismiss()
        }
    }
}

@MainActor
private struct L02PopScrim: @preconcurrency ViewModifier {
    let onDismiss: () -> Void

    func body(content: Content) -> some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture { onDismiss() }
            content
        }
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
