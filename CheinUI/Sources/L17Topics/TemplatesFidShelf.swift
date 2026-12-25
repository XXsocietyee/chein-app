import SwiftUI
import CheinDesign
import CheinRoute

private func shelfColor(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
}

/// template-shelf (proto zzz-r2-1219f-a.js over template.js 模板货架): system large title with search and 我的模板,
/// the 主题 / 玩法 strip, the week's pick as a stamp with its seal and a rail of stamp cards, then filter chips that
/// really filter, shelves that open their filter, filtered views, long-press menus and pull to refresh.
struct L17TemplateShelf: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var reading = L17Reading.shared
    @State private var tick = 0
    @State private var refreshTick = 0
    @State private var showingPublish = false
    private enum PublishTarget { case game, theme(String, String) }
    @State private var creatingTheme = false
    @State private var publishTarget: PublishTarget?
    /// Live reads (`L17TopicsData.l17ShelfThemes` / `l17ShelfGames`); the rows land in `L17LiveCache`.
    @State private var themesPhase = "loading"
    @State private var gamesPhase = "loading"

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    /// Prototype state, or the live phase of the tab on screen.
    private var shelfState: String {
        guard provider != nil else { return session.pageState }
        return session.shelfTab == 0 ? themesPhase : gamesPhase
    }

    /// A pull to refresh (`refresh`) keeps the list on screen while it reads and after a failed read.
    /// True when the server answered.
    @discardableResult
    private func loadThemes(refresh: Bool = false) async -> Bool {
        guard let provider else { return false }
        if !refresh { themesPhase = "loading" }
        let result = await provider.l17ShelfThemes()
        switch result {
        case .loaded(let rows):
            let mapped: [L17Theme] = L17Live.themes(rows, samples: L17Data.sampleThemes)
            L17LiveCache.themes = mapped
            themesPhase = mapped.isEmpty ? "empty" : "normal"
            return true
        case .empty:
            themesPhase = "empty"
            return true
        case .failed:
            if !refresh { themesPhase = "error" }
            return false
        case .loading:
            return false
        }
    }

    @discardableResult
    private func loadGames(refresh: Bool = false) async -> Bool {
        guard let provider else { return false }
        if !refresh { gamesPhase = "loading" }
        let result = await provider.l17ShelfGames()
        switch result {
        case .loaded(let rows):
            let mapped: [L17Game] = L17Live.shelf(rows, samples: L17Data.sampleShelfGames)
            L17LiveCache.shelfGames = mapped
            gamesPhase = mapped.isEmpty ? "empty" : "normal"
            return true
        case .empty:
            gamesPhase = "empty"
            return true
        case .failed:
            if !refresh { gamesPhase = "error" }
            return false
        case .loading:
            return false
        }
    }

    @discardableResult
    private func reloadTab(refresh: Bool = false) async -> Bool {
        if session.shelfTab == 0 { return await loadThemes(refresh: refresh) }
        return await loadGames(refresh: refresh)
    }

    var body: some View {
        L17TplPage(title: L17Copy("模板货架", "Templates"), largeTitle: true, hasDock: false, trailing: {
            L17IconButton(name: "magnifyingglass", label: L17Copy("搜索", "Search")) { session.go("search") }
            L17IconButton(name: "person.fill", label: L17Copy("我的模板", "My templates")) { session.go("my-templates") }
        }) { proxy in
            L17TplSegment(titles: [L17Copy("主题", "Themes"), L17Copy("玩法", "Games")], selection: tabBinding)
                .padding(.top, CheinRadius.xs)
            switch shelfState {
            case "loading":
                L17TplSkeleton(list: true)
                    .padding(.top, 18)
            case "error":
                L17TplStateBlock(
                    symbol: "wifi.slash",
                    title: L17Copy("加载失败", "Couldn’t load"),
                    detail: L17Copy("检查网络后重试", "Check your connection and try again"),
                    actionTitle: L17Copy("重试", "Try again")
                ) {
                    if provider != nil {
                        Task { await reloadTab() }
                    } else {
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" }
                    }
                }
            case "empty":
                L17TplStateBlock(
                    symbol: "sparkle",
                    title: session.shelfTab == 0 ? L17Copy("还没有主题", "No themes yet") : L17Copy("还没有玩法", "No games yet"),
                    actionTitle: L17Copy("发布一个", "Publish one")
                ) {
                    if session.shelfTab == 0 {
                        creatingTheme = true
                        showingPublish = true
                    } else {
                        session.go("publish-template")
                    }
                }
            default:
                Group {
                    if session.shelfTab == 0 { topicPane(proxy) } else { gamePane(proxy) }
                }
                .id(session.shelfTab)
                .transition(.opacity)
            }
            Color.clear.frame(height: CheinSpace.sectionTop + L17Metric.stack)
        } dock: {
            EmptyView()
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: session.shelfTab)
        .refreshable {
            // A read that worked says nothing (the success haptic only); a failed one keeps the page and says so.
            let answered: Bool
            if provider != nil {
                answered = await reloadTab(refresh: true)
            } else {
                try? await Task.sleep(nanoseconds: 700_000_000)
                answered = true
            }
            // A cancelled read (the page left, or a new pull) says nothing.
            let cancelled = Task.isCancelled
            await MainActor.run {
                if answered {
                    refreshTick += 1
                } else if !cancelled {
                    session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again"))
                }
            }
        }
        .sheet(isPresented: $showingPublish, onDismiss: {
            creatingTheme = false
            switch publishTarget {
            case .theme(let name, let color):
                session.go("publish-topic", params: ["name": name, "color": color])
            case .game: session.go("publish-template")
            case nil: break
            }
            publishTarget = nil
        }) {
            if creatingTheme {
                L17CreateTheme(onCancel: { showingPublish = false }) { name, color in
                    publishTarget = .theme(name, color)
                    showingPublish = false
                }
                .modifier(L17Detent(full: true))
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: L17Metric.stack) {
                        L17SheetHeader(title: L17Copy("发布模板", "Publish"), onClose: { showingPublish = false })
                        publishOption("flag", L17Copy("发布主题", "Publish theme"),
                                      L17Copy("用模板组织一条城市路线", "Organize a city route with a template")) {
                            creatingTheme = true
                        }
                        publishOption("sparkles", L17Copy("发布玩法模板", "Publish game"),
                                      L17Copy("设计谜题、任务和奖励", "Design puzzles, tasks, and rewards")) {
                            publishTarget = .game
                            showingPublish = false
                        }
                    }
                    .padding(.vertical, L17Metric.inset)
                }
                .modifier(L17Detent(full: false))
            }
        }
        .onAppear(perform: applyHandoff)
        .task {
            await loadThemes()
            await loadGames()
        }
        .cheinHaptic(.selection, trigger: tick)
        .cheinHaptic(.success, trigger: refreshTick)
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, max(typeSize, reading.size))
    }

    /// 主题 / 玩法: the strip's own haptic plays, the shelf keeps its tab in the session.
    private var tabBinding: Binding<Int> {
        Binding(get: { session.shelfTab }, set: { session.shelfTab = $0 })
    }
    private func publishOption(_ symbol: String, _ title: CheinCopy, _ detail: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: L17Metric.stack) {
                L17Icon(name: symbol, style: .title3)
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    L17Text(title, weight: .semibold)
                    L17Text(detail, style: .footnote, color: CheinColor.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .padding(.horizontal, L17Metric.inset).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    // MARK: 主题

    private var featuredTopics: [L17Theme] {
        let curated = ["异常事务局：不存在的坐标", "风味巡游", "末日广播：最后一座中继站", "上海像一部旧电影", "时间污染：被删除的今天", "城市藏宝猎人", "高温末日逃生"].compactMap { key in
            L17Data.themes.first { $0.key == key }
        }
        // Live shelves carry their own themes; the first seven stand in for the curated rail.
        return curated.isEmpty ? Array(L17Data.themes.prefix(7)) : curated
    }

    /// `.r2a-feat` + `.r2a-rail`: the week's pick as a large stamp with its seal, then the other picks as stamp cards.
    private func topicPane(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let first = featuredTopics.first {
                featuredTopic(first)
                    .padding(.top, 20)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(Array(featuredTopics.dropFirst())) { theme in
                            stampCard(symbol: theme.symbol, picture: theme.cover, title: theme.title, line: topicMeta(theme), aspect: 4 / 3) {
                                openTheme(theme)
                            }
                            .l17TplCardMenu($session, title: theme.title) { openTheme(theme) }
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, L17Metric.inset, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .padding(.top, 24)
            }
            tagRow(L17ShelfCatalog.topicRow, selected: session.topicFilter) { pickTopic($0) }
            Group {
                if session.topicFilter == "all" {
                    topicHome(proxy)
                } else {
                    filteredTopics
                }
            }
            .id(session.topicFilter)
            .transition(.opacity.combined(with: .offset(y: CheinRadius.s)))
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: session.topicFilter)
    }

    private func featuredTopic(_ theme: L17Theme) -> some View {
        Button(action: { openTheme(theme) }) {
            VStack(alignment: .leading, spacing: 0) {
                CheinPaperStamp {
                    Color.clear
                        .aspectRatio(16 / 10, contentMode: .fit)
                        .overlay { L17TdArt(symbol: theme.symbol, picture: theme.cover) }
                }
                .overlay(alignment: .bottomTrailing) {
                    CheinPaperSeal(L17TplSeal.glyph(theme.title), size: 48, angle: -6)
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                        .offset(x: 4, y: 16)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(L17Copy("\(theme.kind.zh) · 本周推荐", "\(theme.kind.en) · Featured").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                    Text(theme.title.text(lang))
                        .font(.cheinSerif(26, relativeTo: .title))
                        .foregroundStyle(CheinPaper.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                    Text(topicMeta(theme).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 2)
                .padding(.top, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .combine)
        .l17TplCardMenu($session, title: theme.title) { openTheme(theme) }
        .padding(.horizontal, L17Metric.inset)
    }

    /// `.r2a-tcard`: a 228 pt stamp card, one-line title and a meta line.
    private func stampCard(symbol: String, picture: String?, title: CheinCopy, line: CheinCopy, aspect: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                CheinPaperStamp {
                    Color.clear
                        .aspectRatio(aspect, contentMode: .fit)
                        .overlay { L17TdArt(symbol: symbol, picture: picture) }
                }
                .padding(.bottom, 6)
                Text(title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .l17OneLine()
                Text(line.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .lineLimit(1)
            }
            .frame(width: 228, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityElement(children: .combine)
    }
    private func topicHome(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            shelfHeader(L17Copy("全部主题", "All themes"), proxy: proxy) { pickTopic("solo") }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: L17Metric.stack - 1) {
                    ForEach(Array(stride(from: 0, to: L17Data.themes.count, by: 3)), id: \.self) { start in
                        VStack(alignment: .leading, spacing: 0) {
                            let column = Array(L17Data.themes[start..<min(start + 3, L17Data.themes.count)])
                            ForEach(Array(column.enumerated()), id: \.element.id) { offset, theme in
                                themeRow(theme, last: offset == column.count - 1)
                            }
                        }
                        .frame(width: L17Metric.hero + L17Metric.cover)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, L17Metric.inset, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .padding(.top, 3)
            shelfBlock(L17Copy("两小时内玩完", "Finish within two hours"), key: "t2h", items: L17Data.themes.filter { $0.minutes <= 120 }, proxy: proxy)
            shelfBlock(L17Copy("科幻异常", "Strange science"), key: "scifi", items: themes(for: "scifi"), proxy: proxy)
            shelfBlock(L17Copy("城市记忆", "City memory"), key: "nostalgia", items: themes(for: "nostalgia"), proxy: proxy)
            shelfBlock(L17Copy("一个人也能玩", "Fine on your own"), key: "solo", items: themes(for: "solo"), proxy: proxy)
        }
    }

    private func themeRow(_ theme: L17Theme, last: Bool) -> some View {
        let large = max(typeSize, reading.size).isAccessibilitySize
        let metadata = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 6))
        return Button(action: { openTheme(theme) }) {
            HStack(spacing: L17Metric.stack + 1) {
                L17Mark(symbol: theme.symbol, picture: theme.cover)
                    .frame(width: 111, height: 69)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
                VStack(alignment: .leading, spacing: 2) {
                    L17Text(theme.title, style: .subhead, weight: .semibold)
                        .lineLimit(large ? nil : 1)
                    L17Text(theme.subtitle, style: .footnote, color: CheinColor.textSecondary)
                        .lineLimit(large ? nil : 1)
                    metadata {
                        L17Text(theme.kind, style: .caption, color: kindTint(theme))
                            .lineLimit(large ? nil : 1)
                            .layoutPriority(1)
                            .padding(.horizontal, L17Metric.tight - 2)
                            .padding(.vertical, 1)
                            .background(kindTint(theme).opacity(0.18), in: CheinRadius.continuous(CheinRadius.xs / 2 + 1))
                        L17Text(topicMeta(theme), style: .caption, color: CheinColor.textSecondary)
                            .lineLimit(large ? nil : 1)
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, L17Metric.tight - 1)
            .overlay(alignment: .bottomTrailing) {
                if !last {
                    CheinColor.secondaryFill
                        .frame(height: 0.5)
                        .padding(.leading, L17Metric.cover + CheinSpace.titleToContent + L17Metric.stack + 1)
                }
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .l17TplCardMenu($session, title: theme.title) { openTheme(theme) }
    }

    private var filteredTopics: some View {
        let items = themes(for: session.topicFilter)
        let tag = L17ShelfCatalog.topic(session.topicFilter)
        return VStack(alignment: .leading, spacing: 0) {
            filterHeader(tag, count: L17Copy("\(items.count) 个主题", "\(items.count) themes"), game: false)
            ForEach(Array(items.enumerated()), id: \.element.id) { offset, theme in
                Button(action: { openTheme(theme) }) {
                    VStack(alignment: .leading, spacing: 0) {
                        L17Mark(symbol: theme.symbol, picture: theme.cover)
                            .frame(maxWidth: .infinity)
                            .frame(height: L17Metric.hero - CheinSpace.sectionTop - L17Metric.stack)
                            .clipShape(CheinRadius.continuous(CheinRadius.m))
                        VStack(alignment: .leading, spacing: 2) {
                            L17Text(L17Copy("\(theme.kind.zh) · \(topicMeta(theme).zh)", "\(theme.kind.en) · \(topicMeta(theme).en)"), style: .caption, weight: .semibold, color: kindTint(theme))
                            L17Text(theme.title, style: .title3, weight: .bold)
                            L17Text(theme.subtitle, style: .footnote, color: CheinColor.textSecondary)
                            L17Text(L17Copy("\(theme.subtitle.zh)。整包复制后可以替换任意一站的地点与玩法，剧情会跟着你的路线重新串起来。", "\(theme.subtitle.en). Copy it whole, then swap any stop’s place or game. The story re-threads itself along your route."), style: .footnote, color: CheinColor.textTertiary)
                                .lineLimit(3)
                                .padding(.top, L17Metric.tight / 2)
                        }
                        .padding(.horizontal, 2)
                        .padding(.top, L17Metric.stack - 1)
                        .padding(.bottom, L17Metric.inset - 1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .bottom) { CheinColor.secondaryFill.frame(height: 0.5) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .l17TplCardMenu($session, title: theme.title) { openTheme(theme) }
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, L17Metric.inset + 1)
                .l17TplRise(Double(min(offset, 6)) * 0.05)
            }
        }
    }

    private func shelfBlock(_ title: CheinCopy, key: String, items: [L17Theme], proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            shelfHeader(title, proxy: proxy) { pickTopic(key) }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: L17Metric.stack - 1) {
                    ForEach(Array(items.prefix(8))) { theme in
                        Button(action: { openTheme(theme) }) {
                            VStack(alignment: .leading, spacing: 2) {
                                L17Mark(symbol: theme.symbol, picture: theme.cover)
                                    .frame(width: L17Metric.hero - CheinSpace.titleToContent + 3, height: CheinSpace.rowHeight * 2 + 3)
                                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                                    .padding(.bottom, L17Metric.tight - 2)
                                L17Text(theme.title, style: .subhead, weight: .semibold)
                                    .l17OneLine()
                                L17Text(topicMeta(theme), style: .caption, color: CheinColor.textTertiary)
                                    .lineLimit(1)
                            }
                            .frame(width: L17Metric.hero - CheinSpace.titleToContent + 3, alignment: .leading)
                        }
                        .buttonStyle(L17PressStyle())
                        .l17TplCardMenu($session, title: theme.title) { openTheme(theme) }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, L17Metric.inset, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .padding(.top, L17Metric.stack + 1)
        }
    }

    // MARK: 玩法

    private func gamePane(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // `.r2a-rail` of square stamp cards: the game and its lead line.
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(featuredGames) { game in
                        stampCard(symbol: game.symbol, picture: game.cover, title: game.title, line: game.lead ?? game.short, aspect: 1) {
                            openGame(game)
                        }
                        .l17TplCardMenu($session, title: game.title) { openGame(game) }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, L17Metric.inset, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .padding(.top, 26)
            tagRow(L17ShelfCatalog.gameRow, selected: session.gameFilter) { pickGame($0) }
            Group {
                if session.gameFilter == "all" {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(L17ShelfCatalog.groups, id: \.0) { group in
                            let items = L17Data.shelfGames.filter { $0.group == group.0 }
                            gameSection(group.1, key: group.0, items: items, tint: group.2, proxy: proxy)
                        }
                    }
                } else {
                    filteredGames
                }
            }
            .id(session.gameFilter)
            .transition(.opacity.combined(with: .offset(y: CheinRadius.s)))
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: session.gameFilter)
    }

    private var filteredGames: some View {
        let items = games(for: session.gameFilter)
        let tag = L17ShelfCatalog.game(session.gameFilter)
        return VStack(alignment: .leading, spacing: 0) {
            filterHeader(tag, count: L17Copy("\(items.count) 个玩法", "\(items.count) games"), game: true)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: L17Metric.stack + 1), GridItem(.flexible(), spacing: L17Metric.stack + 1)], alignment: .leading, spacing: L17Metric.inset + 3) {
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, game in
                    Button(action: { openGame(game) }) {
                        VStack(alignment: .leading, spacing: 2) {
                            L17Mark(symbol: game.symbol, picture: game.cover)
                                .aspectRatio(1, contentMode: .fit)
                                .clipShape(CheinRadius.continuous(CheinRadius.m))
                                .padding(.bottom, L17Metric.tight - 2)
                            L17Text(game.title, style: .subhead, weight: .semibold)
                                .l17OneLine()
                            L17Text(game.short, style: .footnote, color: CheinColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .l17TplCardMenu($session, title: game.title) { openGame(game) }
                    .l17TplRise(Double(min(offset, 8)) * 0.04)
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset - 1)
        }
    }

    private func gameSection(_ title: CheinCopy, key: String, items: [L17Game], tint: Color, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            shelfHeader(title, proxy: proxy) { pickGame(key) }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: L17Metric.stack - 1) {
                    ForEach(Array(stride(from: 0, to: items.count, by: 3)), id: \.self) { start in
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(items[start..<min(start + 3, items.count)]) { game in
                                Button(action: { openGame(game) }) {
                                    HStack(spacing: L17Metric.stack + 1) {
                                        L17Mark(symbol: game.symbol, picture: game.cover)
                                            .frame(width: CheinSpace.rowHeight + 2, height: CheinSpace.rowHeight + 2)
                                            .clipShape(Circle())
                                            .overlay(Circle().stroke(CheinColor.secondaryFill, lineWidth: 4))
                                        VStack(alignment: .leading, spacing: 2) {
                                            L17Text(game.title, style: .subhead, weight: .medium)
                                                .l17OneLine()
                                            L17Text(game.short, style: .footnote, color: CheinColor.textSecondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.vertical, L17Metric.tight - 1)
                                    .frame(minHeight: CheinHit.minimum)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(L17PressStyle())
                                .l17TplCardMenu($session, title: game.title) { openGame(game) }
                            }
                        }
                        .frame(width: L17Metric.hero + CheinSpace.rowHeight)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, L17Metric.inset, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .padding(.top, L17Metric.stack + 1)
        }
    }

    private var featuredGames: [L17Game] {
        let curated = ["一桌任务宾果", "分支故事接力", "招牌菜限时盲猜", "闭眼味觉师", "城市取景任务", "小队竞速点亮", "拍下这一刻", "咖啡风味人格"].compactMap { title in
            L17Data.shelfGames.first { $0.title.zh == title }
        }
        // Live shelves carry their own games; the first eight stand in for the curated rail.
        return curated.isEmpty ? Array(L17Data.shelfGames.prefix(8)) : curated
    }

    // MARK: shared rows

    private func shelfHeader(_ title: CheinCopy, proxy: ScrollViewProxy, action: @escaping () -> Void) -> some View {
        Button(action: {
            action()
            withAnimation(reduceMotion ? nil : CheinMotion.push) { proxy.scrollTo("l17tpl-chips", anchor: .top) }
        }) {
            HStack(spacing: 2) {
                L17Text(title, style: .title3, weight: .bold)
                L17Icon(name: "chevron.right", style: .subhead, color: CheinColor.textSecondary)
                Spacer(minLength: 0)
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityAddTraits(.isHeader)
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, 14)
    }

    private func filterHeader(_ tag: L17ShelfTag, count: CheinCopy, game: Bool) -> some View {
        HStack(spacing: L17Metric.stack + 1) {
            L17PicIcon(symbol: tag.symbol, picture: L17Pic.tag(tag.key, game: game), style: .title2)
                .padding(L17Metric.tight)
                .frame(width: CheinSpace.rowHeight + 6, height: CheinSpace.rowHeight + 6)
                .background(RadialGradient(colors: [CheinColor.secondaryFill, .clear], center: .center, startRadius: 0, endRadius: CheinSpace.sectionTop + 4), in: Circle())
            L17Text(tag.title, style: .title2, weight: .bold)
            Spacer(minLength: L17Metric.tight)
            L17Text(count, style: .footnote, color: CheinColor.textTertiary)
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, L17Metric.inset + 1)
        .padding(.bottom, L17Metric.tight - 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func tagRow(_ tags: [L17ShelfTag], selected: String, pick: @escaping (String) -> Void) -> some View {
        ScrollViewReader { chips in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: L17Metric.tight) {
                    shelfChip(L17Copy("全部", "All"), symbol: nil, on: selected == "all") { pick("all") }
                        .id("all")
                    ForEach(tags) { tag in
                        shelfChip(tag.title, symbol: tag.symbol, picture: L17Pic.tag(tag.key, game: session.shelfTab != 0), on: selected == tag.key) { pick(tag.key) }
                            .id(tag.key)
                    }
                    shelfChip(L17Copy("全部分类", "All categories"), symbol: "square.grid.2x2", on: false, muted: true) {
                        tick += 1
                        session.present(.allTags)
                    }
                }
                .padding(.horizontal, L17Metric.inset)
            }
            .onChange(of: selected) { _, key in
                withAnimation(reduceMotion ? nil : CheinMotion.push) { chips.scrollTo(key, anchor: .center) }
            }
        }
        .padding(.top, 8)
        .id("l17tpl-chips")
    }

    private func shelfChip(_ title: CheinCopy, symbol: String?, picture: String? = nil, on: Bool, muted: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: L17Metric.tight - 2) {
                if let picture, let symbol {
                    L17PicIcon(symbol: symbol, picture: picture, style: .caption)
                        .frame(width: 28, height: 28)
                        .padding(.leading, -8)
                        .padding(.trailing, 4)
                        .accessibilityHidden(true)
                } else if let symbol {
                    L17Icon(name: symbol, style: .caption, color: on ? CheinColor.primaryText : (muted ? CheinColor.textSecondary : CheinColor.textPrimary))
                }
                L17Text(title, style: .footnote, weight: on ? .semibold : .medium, color: on ? CheinColor.primaryText : (muted ? CheinColor.textSecondary : CheinColor.textPrimary))
                    .lineLimit(1)
            }
            .padding(.horizontal, L17Metric.stack + 2)
            .frame(minHeight: CheinSpace.sectionTop + 2)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
        .animation(reduceMotion ? nil : CheinMotion.pop, value: on)
    }

    // MARK: actions + data

    private func pickTopic(_ key: String) {
        guard session.topicFilter != key else { return }
        tick += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.topicFilter = key }
    }

    private func pickGame(_ key: String) {
        guard session.gameFilter != key else { return }
        tick += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.gameFilter = key }
    }

    private func openTheme(_ theme: L17Theme) {
        L17TplHandoff.themeID = theme.id
        session.go("topic-preview")
    }

    private func openGame(_ game: L17Game) {
        L17TplHandoff.gameID = game.id
        session.go("template-detail")
    }

    /// A scene tapped on template-detail opens 玩法 on the first tag whose name shares two characters with it.
    private func applyHandoff() {
        guard let scene = L17TplHandoff.shelfTag else { return }
        L17TplHandoff.shelfTag = nil
        let hit = L17ShelfCatalog.gameTags.first { scene.contains(String($0.title.zh.prefix(2))) }
        session.shelfTab = 1
        session.gameFilter = hit?.key ?? "all"
    }

    private func kindTint(_ theme: L17Theme) -> Color {
        theme.productType == 1 ? shelfColor(0xD1D1D6) : shelfColor(0xAEAEB2)
    }

    private func themes(for key: String) -> [L17Theme] {
        switch key {
        case "t1h": return L17Data.themes.filter { $0.minutes <= 60 }
        case "t2h": return L17Data.themes.filter { $0.minutes > 60 && $0.minutes <= 120 }
        case "halfday": return L17Data.themes.filter { $0.minutes > 120 }
        case "solo": return L17Data.themes.filter { $0.key != "生活不掉线" }
        case "multiday": return L17Data.themes.filter { L17ShelfCatalog.freeKeys.contains($0.key) }
        default:
            let names = L17ShelfCatalog.topic(key).names
            return L17Data.themes.filter { names.contains($0.key) }
        }
    }

    private func games(for key: String) -> [L17Game] {
        if key == "shop" || key == "team" || key == "city" {
            return L17Data.shelfGames.filter { $0.group == key }
        }
        let names = L17ShelfCatalog.game(key).names
        return L17Data.shelfGames.filter { names.contains($0.title.zh) }
    }

    private func topicMeta(_ theme: L17Theme) -> CheinCopy {
        var zh: [String] = []
        var en: [String] = []
        if theme.chapters > 1 {
            zh.append("\(theme.chapters) 章")
            en.append("\(theme.chapters) chapters")
        }
        zh.append("\(theme.games) 个玩法")
        en.append("\(theme.games) games")
        zh.append(L17Minutes.zh(theme.minutes))
        en.append(L17Minutes.en(theme.minutes))
        return L17Copy(zh.joined(separator: " · "), en.joined(separator: " · "))
    }
}

/// data.js create-theme stores editable sRGB values. The font is preview-only.
private struct L17ThemeDraft {
    static let palette = [0x8FE388, 0x7FD4C6, 0x9AA0A6, 0xE9E6F5, 0xB8A4F4,
                          0x7C9CF5, 0xF4D35E, 0xF6A57C, 0xF28B9B, 0x2E2E33]
    var input = "" {
        didSet {
            guard input.utf16.count > 16 else { return }
            var length = 0
            input = String(input.prefix { length += $0.utf16.count; return length <= 16 })
        }
    }
    var name: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }
    var position: CGFloat = 0 {
        didSet { position = min(max(0, position), CGFloat(Self.palette.count - 1)) }
    }

    // proto.js bindCreateTheme interpolates the channels under the centre of the strip.
    var rgb: Int {
        let lower = Int(position)
        let a = Self.palette[lower], b = Self.palette[Int(position.rounded(.up))]
        let fraction = position - CGFloat(lower)
        func byte(_ shift: Int) -> Int {
            let x = (a >> shift) & 255, y = (b >> shift) & 255
            return Int((CGFloat(x) + CGFloat(y - x) * fraction).rounded())
        }
        return (byte(16) << 16) | (byte(8) << 8) | byte(0)
    }

    var hex: String { String(format: "#%06X", rgb) }
}

private struct L17CreateTheme: View {
    let onCancel: () -> Void
    let onCreate: (String, String) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var draft = L17ThemeDraft()
    @State private var fontIndex = 0
    @State private var missingName = false

    private let fonts: [(CheinCopy, Font.Design)] = [
        (L17Copy("经典", "Classic"), .default), (L17Copy("优雅", "Elegant"), .serif),
        (L17Copy("趣味", "Fun"), .rounded), (L17Copy("打字机", "Typewriter"), .monospaced),
        (L17Copy("窄体", "Condensed"), .default)
    ]

    private var ink: Color {
        let rgb = draft.rgb
        let luma = 299 * (rgb >> 16) + 587 * ((rgb >> 8) & 255) + 114 * (rgb & 255)
        return luma > 153_000 ? CheinColor.primaryText : CheinColor.textPrimary
    }

    var body: some View {
        form.cheinDirtyGuard(.constant(!draft.name.isEmpty))
    }

    private var form: some View {
        VStack(spacing: L17Metric.stack) {
            HStack {
                Spacer()
                Button(L17Copy("创建", "Create").text(lang), action: create)
                    .font(.chein(.subhead, weight: .semibold))
                    .padding(.horizontal, L17Metric.inset)
                    .frame(minHeight: L17Metric.control)
                    .background(CheinColor.textPrimary.opacity(0.4), in: Capsule())
                    .opacity(draft.name.isEmpty ? 0.55 : 1)
                    .buttonStyle(L17PressStyle())
                CheinRoundButton(systemName: "xmark", label: L17Copy("关闭", "Close").text(lang), action: onCancel)
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset)
            GeometryReader { area in
                ScrollView {
                    VStack(spacing: L17Metric.inset) {
                        Spacer(minLength: L17Metric.tight)
                        nameField
                        fontChips
                        swatches
                    }
                    .padding(.bottom, L17Metric.stack)
                    .frame(minHeight: area.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(.top, L17Metric.inset)
        .foregroundStyle(ink)
        .background(shelfColor(draft.rgb).ignoresSafeArea())
    }

    private var nameField: some View {
        let label = L17Copy("主题名称", "Theme name").text(lang)
        return VStack(spacing: L17Metric.tight) {
            if missingName {
                L17Toast(copy: L17Copy("先给主题起个名字", "Name your theme first"))
                    .task {
                        try? await Task.sleep(for: .seconds(2))
                        if !Task.isCancelled { missingName = false }
                    }
            }
            Text(L17Copy("新建主题", "New theme").text(lang))
                .font(.chein(.footnote, weight: .semibold)).opacity(0.65)
            TextField(label, text: $draft.input, prompt: Text(label).foregroundColor(ink.opacity(0.45)))
                .font(.chein(.title1, weight: .bold))
                .fontDesign(fonts[fontIndex].1)
                .fontWidth(fontIndex == 4 ? .condensed : .standard)
                .multilineTextAlignment(.center)
                .frame(minHeight: L17Metric.control)
                .tint(ink)
                .focused($focused)
                .accessibilityLabel(Text(label))
                .onChange(of: draft.input) { _, _ in missingName = false }
        }
        .padding(.horizontal, L17Metric.block)
    }

    private func create() {
        guard !draft.name.isEmpty else {
            focused = true
            missingName = true
            return
        }
        onCreate(draft.name, draft.hex)
    }

    private var fontChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: L17Metric.tight) {
                ForEach(fonts.indices, id: \.self) { index in
                    Button { fontIndex = index } label: {
                        Text(fonts[index].0.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(index == fontIndex ? CheinColor.primaryText : ink)
                            .padding(.horizontal, L17Metric.stack)
                            .frame(minHeight: L17Metric.row - L17Metric.bar)
                            .background(CheinColor.textPrimary.opacity(index == fontIndex ? 0.75 : 0.28), in: Capsule())
                            .frame(minWidth: L17Metric.control, minHeight: L17Metric.control)
                            .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(index == fontIndex ? .isSelected : [])
                }
            }
            .padding(.horizontal, L17Metric.inset)
        }
        .defaultScrollAnchor(.center)
        .buttonStyle(.plain)
        .cheinHaptic(.selection, trigger: fontIndex)
    }

    private var swatches: some View {
        let step = L17Metric.block * 2
        let side = L17Metric.row - L17Metric.bar
        let selected = Int(draft.position.rounded())
        return GeometryReader { area in
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(L17ThemeDraft.palette.indices, id: \.self) { index in
                            let rgb = L17ThemeDraft.palette[index]
                            Button {
                                withAnimation(reduceMotion ? nil : CheinMotion.sheet) {
                                    proxy.scrollTo(index, anchor: .center)
                                }
                            } label: {
                                Circle().fill(shelfColor(rgb))
                                    .overlay(Circle().strokeBorder(CheinColor.textPrimary.opacity(index == selected ? 1 : 0.55), lineWidth: 3))
                                    .frame(width: side, height: side)
                                    .scaleEffect(index == selected ? 1.28 : 1)
                                    .frame(width: step, height: step)
                                    .contentShape(Rectangle())
                            }
                            .id(index)
                            .accessibilityLabel(Text(L17Copy("颜色", "Color").text(lang) + String(format: " #%06X", rgb)))
                            .accessibilityAddTraits(index == selected ? .isSelected : [])
                        }
                    }
                    .scrollTargetLayout()
                    .background {
                        GeometryReader { rail in
                            Color.clear.preference(key: L17ScrollKey.self, value: rail.frame(in: .named("l17ThemeRail")).minX)
                        }
                    }
                }
                .safeAreaPadding(.horizontal, max(0, (area.size.width - step) / 2))
                .scrollTargetBehavior(.viewAligned)
                .coordinateSpace(name: "l17ThemeRail")
                .onPreferenceChange(L17ScrollKey.self) { x in
                    draft.position = ((area.size.width - step) / 2 - x) / step
                }
            }
        }
        .frame(height: step)
        .buttonStyle(.plain)
        .cheinHaptic(.selection, trigger: selected)
    }
}

/// 全部分类 sheet: grouped icon chips; the selected one is white. A pick filters the shelf and closes the sheet.
struct L17AllTagsSheet: View {
    @Binding var session: L17Session
    @State private var tick = 0
    @Environment(\.cheinLang) private var lang

    var body: some View {
        let topics = session.shelfTab == 0
        return ScrollView {
            sheetBody(topics)
        }
    }

    private func sheetBody(_ topics: Bool) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("全部分类", "All categories"), onClose: { session.dismissSheet() })
            if topics {
                block(L17Copy("类型", "Type"), L17ShelfCatalog.topicTags.filter { ["explore", "story", "survival", "puzzle", "life"].contains($0.key) })
                block(L17Copy("风格", "Style"), L17ShelfCatalog.topicTags.filter { ["scifi", "nostalgia", "calm"].contains($0.key) })
                block(L17Copy("适合谁", "Who it's for"), L17ShelfCatalog.topicTags.filter { ["solo", "date", "newcomer", "local"].contains($0.key) })
                block(L17Copy("时长", "Length"), L17ShelfCatalog.topicTags.filter { ["t1h", "t2h", "halfday", "multiday"].contains($0.key) })
            } else {
                block(L17Copy("用途", "Use"), L17ShelfCatalog.gameTags.filter { ["promo", "plugin", "icebreak", "teambuild"].contains($0.key) })
                block(L17Copy("玩法", "Games"), L17ShelfCatalog.gameTags.filter { ["riddle", "quiz", "blind", "photo", "relay", "roleplay", "collect", "silent"].contains($0.key) })
                block(L17Copy("题材", "Subject"), L17ShelfCatalog.gameTags.filter { ["sport", "versus", "taste", "music", "fashion"].contains($0.key) })
                block(L17Copy("适合的店", "Shops it fits"), L17ShelfCatalog.gameTags.filter { ["cafe", "dining", "bar", "store", "street"].contains($0.key) })
                block(L17Copy("分区", "Section"), L17ShelfCatalog.gameTags.filter { ["shop", "team", "city"].contains($0.key) })
            }
            CheinButton(L17Copy("显示全部", "Show all").text(lang), kind: .secondary, haptic: .selection) {
                pick("all")
            }
            .padding(.top, L17Metric.inset)
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.selection, trigger: tick)
    }

    private func block(_ title: CheinCopy, _ tags: [L17ShelfTag]) -> some View {
        let selected = session.shelfTab == 0 ? session.topicFilter : session.gameFilter
        return VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(title, style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                .padding(.top, L17Metric.tight - 2)
                .accessibilityAddTraits(.isHeader)
            L17Flow(spacing: L17Metric.tight - 2) {
                ForEach(tags) { tag in
                    let on = selected == tag.key
                    Button(action: {
                        tick += 1
                        pick(tag.key)
                    }) {
                        HStack(spacing: L17Metric.tight - 2) {
                            L17Icon(name: tag.symbol, style: .footnote, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                            L17Text(tag.title, style: .footnote, weight: on ? .semibold : .medium, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                        }
                        .padding(.leading, L17Metric.tight)
                        .padding(.trailing, L17Metric.stack + 1)
                        .frame(minHeight: CheinHit.minimum - 10)
                        .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                }
            }
        }
    }

    private func pick(_ key: String) {
        withAnimation(CheinMotion.push) {
            if session.shelfTab == 0 { session.topicFilter = key } else { session.gameFilter = key }
        }
        session.dismissSheet()
    }
}

struct L17ShelfTag: Identifiable {
    let key: String
    var title: CheinCopy
    var symbol: String
    var names: [String]
    var id: String { key }
}

enum L17ShelfCatalog {
    static let freeKeys = ["风味巡游", "不惑之年", "预制人生", "高温末日逃生", "上海像一部旧电影"]
    static let groups: [(String, CheinCopy, Color)] = [
        ("shop", L17Copy("到店互动", "In the shop"), CheinColor.warning),
        ("team", L17Copy("小队协作", "Squad"), CheinColor.accent),
        ("city", L17Copy("城市探索", "City exploring"), CheinColor.success)
    ]

    static let topicTags: [L17ShelfTag] = [
        tag("explore", "城市探索", "City exploring", "building.2", ["风味巡游", "不惑之年", "预制人生", "上海像一部旧电影"]),
        tag("story", "剧情叙事", "Story", "book.closed", ["城市藏宝猎人", "异常事务局：不存在的坐标", "末日广播：最后一座中继站", "时间污染：被删除的今天"]),
        tag("survival", "生存逃脱", "Survival", "figure.run", ["末日广播：最后一座中继站", "高温末日逃生", "异常事务局：不存在的坐标"]),
        tag("puzzle", "解谜推理", "Riddles", "puzzlepiece", ["城市藏宝猎人", "异常事务局：不存在的坐标", "时间污染：被删除的今天"]),
        tag("life", "生活实用", "Everyday", "wrench.and.screwdriver", ["生活不掉线"]),
        tag("scifi", "科幻异常", "Strange science", "antenna.radiowaves.left.and.right", ["异常事务局：不存在的坐标", "末日广播：最后一座中继站", "时间污染：被删除的今天"]),
        tag("nostalgia", "怀旧人文", "City memory", "film", ["上海像一部旧电影", "城市藏宝猎人", "时间污染：被删除的今天"]),
        tag("calm", "治愈放松", "Unwind", "cup.and.saucer", ["不惑之年", "预制人生"]),
        tag("solo", "一个人", "Solo", "figure.walk", []),
        tag("date", "约会", "A date", "heart", ["上海像一部旧电影", "风味巡游", "今天认真约会"]),
        tag("newcomer", "初来上海", "New to Shanghai", "globe", ["风味巡游", "城市藏宝猎人", "上海像一部旧电影"]),
        tag("local", "本地居民", "Locals", "house", ["生活不掉线", "预制人生"]),
        tag("t1h", "一小时内", "Under an hour", "clock", []),
        tag("t2h", "两小时内", "Under two hours", "clock", []),
        tag("halfday", "半天", "Half a day", "sun.max", []),
        tag("multiday", "可以跨天", "Can span days", "calendar", [])
    ]

    static let topicRow: [L17ShelfTag] = ["explore", "story", "survival", "puzzle", "scifi", "nostalgia", "solo", "t2h"].map(topic)

    static let gameTags: [L17ShelfTag] = [
        game("promo", "营销引流", "Bring people in", "megaphone", ["今晚的暗号", "老板的秘密题", "收集这枚风味印章", "新品盲测局", "招牌菜限时盲猜", "咖啡风味人格"]),
        game("plugin", "插件玩法", "Add-on games", "puzzlepiece.extension", ["拍下这一刻", "集合点亮", "今日角色任务", "城市接力棒", "今日城市签", "午夜电台", "治愈音乐角"]),
        game("icebreak", "社交破冰", "Icebreakers", "person.2", ["一桌任务宾果", "分支故事接力", "便利店调酒师", "今日搭配任务"]),
        game("teambuild", "团建", "Team day", "person.3", ["小队能量接力", "小队竞速点亮", "一桌任务宾果", "分支故事接力"]),
        game("riddle", "解谜", "Riddles", "puzzlepiece", ["街角谜题", "今晚的暗号", "老板的秘密题", "细节观察挑战"]),
        game("quiz", "问答抢答", "Quiz", "questionmark.bubble", ["老板的秘密题", "招牌菜限时盲猜", "咖啡风味人格", "小队能量接力"]),
        game("blind", "盲猜盲测", "Blind test", "eye.slash", ["闭眼味觉师", "新品盲测局", "招牌菜限时盲猜"]),
        game("photo", "拍照打卡", "Photo check-in", "camera", ["拍下这一刻", "城市取景任务"]),
        game("relay", "接力", "Relay", "arrow.triangle.swap", ["城市接力棒", "分支故事接力", "小队能量接力"]),
        game("roleplay", "角色扮演", "Role play", "theatermasks", ["今日角色任务", "集合点亮"]),
        game("collect", "收集", "Collecting", "seal", ["收集这枚风味印章", "今日城市签"]),
        game("silent", "无声挑战", "Silent challenge", "speaker.slash", ["沉默点单"]),
        game("sport", "运动", "Movement", "figure.run", ["低碳行动", "小队竞速点亮"]),
        game("versus", "竞技对抗", "Head to head", "flag.checkered", ["小队竞速点亮", "小队能量接力", "招牌菜限时盲猜"]),
        game("taste", "味觉", "Taste", "mouth", ["闭眼味觉师", "便利店调酒师", "咖啡风味人格"]),
        game("music", "音乐", "Music", "music.note", ["治愈音乐角", "午夜电台"]),
        game("fashion", "时尚", "Style", "tshirt", ["今日搭配任务"]),
        game("cafe", "咖啡馆", "Cafés", "cup.and.saucer", ["咖啡风味人格", "闭眼味觉师", "治愈音乐角", "新品盲测局"]),
        game("dining", "餐饮", "Dining", "fork.knife", ["招牌菜限时盲猜", "一桌任务宾果", "沉默点单"]),
        game("bar", "酒吧", "Bars", "wineglass", ["闭眼味觉师", "午夜电台", "便利店调酒师"]),
        game("store", "便利店", "Corner stores", "bag", ["便利店调酒师", "沉默点单"]),
        game("street", "街头户外", "Out on the street", "figure.walk", ["街角谜题", "城市取景任务", "低碳行动", "城市接力棒", "小队竞速点亮"]),
        game("shop", "到店互动", "In the shop", "storefront", []),
        game("team", "小队协作", "Squad", "person.3", []),
        game("city", "城市探索", "City exploring", "building.2", [])
    ]

    static let gameRow: [L17ShelfTag] = ["promo", "plugin", "riddle", "sport", "versus", "icebreak", "taste", "cafe"].map { game($0) }

    static func topic(_ key: String) -> L17ShelfTag {
        topicTags.first { $0.key == key } ?? tag(key, key, key, "tag", [])
    }

    static func game(_ key: String) -> L17ShelfTag {
        gameTags.first { $0.key == key } ?? game(key, key, key, "tag", [])
    }

    private static func tag(_ key: String, _ zh: String, _ en: String, _ symbol: String, _ names: [String]) -> L17ShelfTag {
        L17ShelfTag(key: key, title: L17Copy(zh, en), symbol: symbol, names: names)
    }

    private static func game(_ key: String, _ zh: String, _ en: String, _ symbol: String, _ names: [String]) -> L17ShelfTag {
        L17ShelfTag(key: key, title: L17Copy(zh, en), symbol: symbol, names: names)
    }
}
