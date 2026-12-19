import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 模板 root (proto/pages/core/roots.js `template`)
//
// Prototype behaviour carried over:
// - large title 模板 with only a search icon top-right (owner 12-12);
// - Telegram folder tabs 主题 / 玩法: one glass capsule, count badges, a dark see-through pill that travels and
//   swells into a lens for 0.3 s while it moves;
// - the top carousel auto-advances every 3 s, pauses 5 s after a touch, its dots follow the swipe, and the page's
//   blurred background cross-fades to the current cover;
// - tag chips really filter both lists (empty sections hide; nothing left shows the category empty state);
// - rows and cards rise in with a 0.04 s stagger, press feedback, long-press lift + glass menu (zz-ix);
// - pull-to-refresh at the top: the 印 ring inks with the pull, light haptic at 64 pt, 已刷新 + success on release;
// - scrolling hides the dock and shows the publish ＋ (Shell, `dockHide` + `plus`).

struct TemplateRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var carouselPos: Int?
    /// Live templates (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveTemplates>? = nil
    @State private var reloads = 0

    private var loaded: L01LiveTemplates? {
        if case .loaded(let value)? = live { return value }
        return nil
    }

    /// The prototype state, or the one the live read answers.
    private var shown: String {
        guard let live else { return state }
        switch live {
        case .loading: return "loading"
        case .empty: return "empty"
        case .failed: return "error"
        case .loaded(let value): return value.isEmpty ? "empty" : "normal"
        }
    }

    private static func topic(_ item: L01LiveTemplate) -> L01Fixtures.Topic {
        var topic = L01Fixtures.Topic(
            id: item.id,
            title: CheinCopy(zh: item.title, en: item.title),
            sub: CheinCopy(zh: item.sub, en: item.sub),
            tag: CheinCopy(zh: item.tagZh, en: item.tagEn),
            meta: CheinCopy(zh: item.metaZh, en: item.metaEn)
        )
        topic.coverURL = item.coverURL
        return topic
    }

    private var cards: [L01Fixtures.Topic] {
        if let loaded { return loaded.themes.prefix(3).map(TemplateRoot.topic) }
        return Array(L01Fixtures.topics.prefix(3))
    }
    private var ambientIndex: Int { shown == "normal" ? session.carousel : 0 }

    private func load() async {
        guard let provider = L01Live.provider else {
            live = nil
            return
        }
        if live == nil { live = .loading }
        let result = await provider.l01Templates()
        guard !Task.isCancelled else { return }
        live = result
        if case .loaded(let value) = result {
            let count = min(3, value.themes.count)
            session.carouselCount = count
            if session.carousel >= count { session.carousel = 0 }
        }
    }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01RootChrome(title: CheinCopy(zh: "模板", en: "Templates")) {
                    L01IconButton(system: "bell", label: CheinCopy(zh: "消息", en: "Messages")) { session.open("im-list") }
                        .background(.ultraThinMaterial, in: Circle())
                    L01IconButton(system: "tray", label: CheinCopy(zh: "我的模板", en: "My templates")) { session.open("my-templates") }
                        .background(.ultraThinMaterial, in: Circle())
                    L01IconButton(system: "magnifyingglass", label: CheinCopy(zh: "搜索", en: "Search")) { session.open("search") }
                        .background(.ultraThinMaterial, in: Circle())
                }
                merchantNotes
                L01TplFolderTabs(
                    titles: [CheinCopy(zh: "主题", en: "Themes"), CheinCopy(zh: "玩法", en: "Games")],
                    counts: loaded.map { [$0.themes.count, $0.games.count] } ?? [L01Fixtures.topics.count, L01Fixtures.gameBadgeCount],
                    index: $session.templateTab
                )
                .padding(.top, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent)
                content
            }
            .overlay(alignment: .top) {
                L01TplPullRefresh {
                    session.toast(L01TplPullRefresh.refreshed)
                    if live != nil { reloads += 1 }
                }
            }
        }
        .padding(.top, -CheinSpace.side)
        .background {
            ZStack {
                L01TplAmbient(tint: L01TplTint.of(ambientIndex), picture: cards.indices.contains(ambientIndex) ? cards[ambientIndex].picture : nil)
                    .id(ambientIndex)
                    .transition(.opacity)
            }
            .animation(reduce ? nil : CheinMotion.sheet, value: ambientIndex)
        }
        .onAppear { session.startCarousel() }
        .task(id: reloads) { await load() }
    }

    @ViewBuilder
    private var merchantNotes: some View {
        if live == nil && (shown == "merchant" || shown == "merchant-locked" || shown == "merchant-error" || shown == "publish-error") {
            VStack(alignment: .leading, spacing: CheinRadius.s) {
                if shown == "merchant-error" {
                    L01HomeNotice(
                        text: CheinCopy(zh: "岗位权限没加载出来，点此重试", en: "Role permissions didn't load. Tap to retry."),
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) { session.setState("template", "merchant") }
                }
                if shown == "publish-error" {
                    L01HomeNotice(
                        text: CheinCopy(zh: "发布信息没加载出来，点此重试", en: "Publish info didn't load. Tap to retry."),
                        tone: CheinColor.destructive,
                        actionTitle: CheinCopy(zh: "重试", en: "Retry")
                    ) {
                        session.toast(CheinCopy(zh: "发布信息加载失败，请重试", en: "Couldn't load publish info. Retry."))
                    }
                }
                if shown == "merchant-locked" {
                    L01HomeNotice(
                        text: CheinCopy(zh: "仅店主、店长可发布和复制", en: "Only the shop owner and managers can publish and copy"),
                        symbol: "lock.fill"
                    )
                }
                CheinButton(CheinCopy(zh: "发布", en: "Publish").text(lang)) {
                    if shown == "merchant-locked" {
                        session.toast(CheinCopy(zh: "当前身份不能发布项目", en: "This account cannot publish a project"))
                    } else {
                        session.menu = merchantPublishMenu(blocked: shown == "publish-error")
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        }
    }

    private func merchantPublishMenu(blocked: Bool) -> L01Menu {
        let openOrBlock: (String) -> () -> Void = { page in
            {
                if blocked {
                    session.toast(CheinCopy(zh: "发布信息尚未就绪，请稍后重试", en: "Publish info isn't ready. Try again later."))
                } else {
                    session.open(page)
                }
            }
        }
        return L01Menu(
            title: CheinCopy(zh: "发布", en: "Publish"),
            items: [
                L01MenuItem(title: CheinCopy(zh: "自由探索", en: "Free Explore"), action: openOrBlock("publish-topic")),
                L01MenuItem(title: CheinCopy(zh: "城市定向", en: "City Orienteering"), action: openOrBlock("publish-topic")),
                L01MenuItem(title: CheinCopy(zh: "互动", en: "Social"), action: openOrBlock("publish-template"))
            ]
        )
    }

    @ViewBuilder
    private var content: some View {
        if shown == "loading" {
            L01TplSkeleton(kind: .cards)
        } else if shown == "error" {
            failed
        } else if shown == "empty" {
            L01TplStateBox(
                symbol: "sparkles",
                title: CheinCopy(zh: "还没有可用的模板", en: "No templates available yet"),
                detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own"),
                actionTitle: CheinCopy(zh: "发布模板", en: "Publish")
            ) { session.menu = session.publishMenu() }
        } else {
            carousel
            chips
                .padding(.top, CheinSpace.side)
            Group {
                if session.templateTab == 0 { themeLists } else { gameList }
            }
            .id(session.templateTab)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var failed: some View {
        if live == nil {
            // Prototype error state: 加载失败 + the template detail; 重试 settles back to normal.
            L01TplStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "加载失败", en: "Couldn't load"),
                detail: CheinCopy(zh: "模板没有加载出来，检查网络后重试", en: "Templates didn't load. Check your connection and try again."),
                actionTitle: CheinCopy(zh: "重试", en: "Retry")
            ) {
                session.setState("template", "normal")
            }
        } else {
            liveFailed
        }
    }

    /// A failed live read: one forward action, retry.
    private var liveFailed: some View {
        let message: String
        if case .failed(let text)? = live { message = text } else { message = "" }
        let copy = L01Live.failedCopy(message)
        return L01TplStateBox(
            symbol: "wifi.exclamationmark",
            title: CheinCopy(zh: "模板加载失败", en: "Couldn't load templates"),
            detail: CheinCopy(zh: copy.zh, en: copy.en),
            actionTitle: CheinCopy(zh: "重试", en: "Retry")
        ) { reloads += 1 }
    }

    // MARK: carousel

    private var carousel: some View {
        VStack(spacing: CheinRadius.s) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinRadius.s) {
                    ForEach(cards.indices, id: \.self) { i in
                        carouselCard(cards[i], index: i)
                            .l01TplRise(i)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $carouselPos)
            .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in session.holdCarousel() })
            dots
                .padding(.top, CheinRadius.xs)
        }
        .onAppear { carouselPos = session.carousel }
        .onChange(of: session.carousel) { _, next in
            guard carouselPos != next else { return }
            withAnimation(reduce ? nil : CheinMotion.push) { carouselPos = next }
        }
        .onChange(of: carouselPos) { _, next in
            guard let next, next != session.carousel else { return }
            session.carousel = next
        }
    }

    private func carouselCard(_ topic: L01Fixtures.Topic, index: Int) -> some View {
        L01Hold(make: { session.cardHoldMenu(page: L01TemplateCard.detailPage(theme: true), params: ["id": topic.id]) }) {
            Button { session.consumeTap { session.open(L01TemplateCard.detailPage(theme: true), params: ["id": topic.id], fromCard: true) } } label: {
                ZStack(alignment: .bottomLeading) {
                    L01TplCover(tint: L01TplTint.of(index), picture: topic.picture, coverURL: topic.coverURL)
                    L01APictureBlur(picture: topic.picture)
                    // proto `.pcard::after`: clear to 78% black from 35% down.
                    LinearGradient(
                        stops: [
                            .init(color: Color.clear, location: 0.45),
                            .init(color: CheinColor.ground.opacity(0.42), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        L01TplTag(topic.tag)
                            .padding(.bottom, CheinRadius.xs / 2)
                        L01Text(topic.title)
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .padding(.top, CheinRadius.xs / 2)
                        L01Text(topic.meta)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinSpace.side)
                }
                // `.pcard` on 模板: 300 × 190.
                .frame(width: L01TplMetric.cardWidth, height: L01TplMetric.cardHeight)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
            }
            .buttonStyle(L01CardTap())
            .accessibilityLabel(Text("\(topic.title.text(lang)), \(topic.tag.text(lang)), \(topic.meta.text(lang))"))
        }
    }

    private var dots: some View {
        HStack(spacing: CheinRadius.xs / 2 + 1) {
            ForEach(cards.indices, id: \.self) { i in
                Capsule()
                    .fill(i == session.carousel ? CheinColor.textPrimary : CheinColor.textPrimary.opacity(0.3))
                    .frame(width: i == session.carousel ? CheinRadius.m : CheinRadius.xs * 0.75, height: CheinRadius.xs * 0.75)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(reduce ? nil : CheinMotion.push, value: session.carousel)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(
            zh: "第 \(session.carousel + 1) 张，共 \(cards.count) 张",
            en: "Card \(session.carousel + 1) of \(cards.count)"
        ).text(lang)))
    }

    // MARK: chips + lists

    /// 全部 + the live categories, or the prototype chips.
    private var chipTitles: [CheinCopy] {
        guard let loaded else { return L01Fixtures.templateChips }
        return [L01Fixtures.templateChips[0]] + loaded.chips.map { CheinCopy(zh: $0.name, en: $0.name) }
    }

    private var chips: some View {
        let titles = chipTitles
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.s - 2) {
                ForEach(titles.indices, id: \.self) { i in
                    CheinChip(titles[i].text(lang), isOn: session.templateChip == i) {
                        withAnimation(reduce ? nil : CheinMotion.push) { session.templateChip = i }
                    }
                    .accessibilityAddTraits(session.templateChip == i ? .isSelected : [])
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        .cheinHaptic(.selection, trigger: session.templateChip)
    }

    private var allow: [String]? {
        L01Fixtures.templateAllow[min(max(session.templateChip, 0), L01Fixtures.templateAllow.count - 1)]
    }

    private func matches(_ id: String) -> Bool {
        guard let allow else { return true }
        return allow.contains(id)
    }

    /// Live chip filter: 全部 (0) keeps everything; a chip index past the list also keeps everything.
    private func liveMatches(_ item: L01LiveTemplate, in value: L01LiveTemplates) -> Bool {
        let index = session.templateChip - 1
        guard index >= 0, index < value.chips.count else { return true }
        return item.categoryIDs.contains(value.chips[index].id)
    }

    private var themeRows: (all: [L01Fixtures.Topic], quick: [L01Fixtures.Topic]) {
        if let loaded {
            let themes = loaded.themes.filter { liveMatches($0, in: loaded) }
            return (Array(themes.prefix(5)).map(TemplateRoot.topic), themes.filter { $0.quick }.map(TemplateRoot.topic))
        }
        return (Array(L01Fixtures.topics.prefix(5)).filter { matches($0.id) }, Array(L01Fixtures.topics.dropFirst(3)).filter { matches($0.id) })
    }

    private var gameRows: [L01Fixtures.Topic] {
        if let loaded {
            return loaded.games.filter { liveMatches($0, in: loaded) }.map(TemplateRoot.topic)
        }
        return (Array(L01Fixtures.topics.dropFirst(5)) + Array(L01Fixtures.topics.prefix(2))).filter { matches($0.id) }
    }

    private var themeLists: some View {
        let rows = themeRows
        let all = rows.all
        let quick = rows.quick
        return VStack(alignment: .leading, spacing: 0) {
            if all.isEmpty && quick.isEmpty { filterEmpty }
            if !all.isEmpty {
                L01TplSectionHead(title: CheinCopy(zh: "全部主题", en: "All themes"), linkTitle: CheinCopy(zh: "更多", en: "More")) {
                    session.open("topic-list")
                }
                ForEach(Array(all.enumerated()), id: \.element.id) { i, topic in row(topic, rank: i, theme: true) }
            }
            if !quick.isEmpty {
                L01TplSectionHead(title: CheinCopy(zh: "两小时内玩完", en: "Done playing within two hours"))
                ForEach(Array(quick.enumerated()), id: \.element.id) { i, topic in row(topic, rank: all.count + i, theme: true) }
            }
        }
        .padding(.bottom, CheinSpace.rowHeight * 2)
    }

    private var gameList: some View {
        let games = gameRows
        return VStack(alignment: .leading, spacing: 0) {
            if games.isEmpty {
                filterEmpty
            } else {
                L01TplSectionHead(title: CheinCopy(zh: "全部玩法", en: "All games"))
                ForEach(Array(games.enumerated()), id: \.element.id) { i, topic in row(topic, rank: i, theme: false) }
            }
        }
        .padding(.bottom, CheinSpace.rowHeight * 2)
    }

    private var filterEmpty: some View {
        L01TplStateBox(
            symbol: "sparkles",
            title: CheinCopy(zh: "这个分类还没有模板", en: "No templates in this category yet"),
            detail: CheinCopy(zh: "换个分类看看，或者自己发布一个", en: "Try another category, or publish your own")
        )
        .transition(.opacity)
    }

    private func row(_ topic: L01Fixtures.Topic, rank: Int, theme: Bool) -> some View {
        let page = L01TemplateCard.detailPage(theme: theme)
        return L01Hold(make: { session.cardHoldMenu(page: page, params: ["id": topic.id]) }) {
            Button { session.consumeTap { session.open(page, params: ["id": topic.id], fromCard: true) } } label: {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L01TplCover(tint: L01TplTint.of(id: topic.id), picture: topic.picture, coverURL: topic.coverURL)
                        .frame(width: CheinSpace.rowHeight * 1.8, height: CheinSpace.rowHeight + CheinRadius.xs)
                        .clipShape(CheinRadius.continuous(CheinRadius.m))
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        L01Text(topic.title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        // `.lrow .s`: one line, ellipsis.
                        Text(topic.sub.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        HStack(spacing: CheinRadius.xs * 0.75) {
                            L01TplTag(topic.tag)
                            L01Text(topic.meta)
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .padding(.top, CheinRadius.xs * 0.75)
                    }
                    .multilineTextAlignment(.leading)
                    .padding(.bottom, CheinRadius.xs + 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // `.lrow .tx{border-bottom:.5px solid var(--line);padding-bottom:10px}`
                    .overlay(alignment: .bottom) { L01ClubsHairline() }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01CardTap())
        }
        .l01TplRise(rank)
        .transition(.opacity)
    }
}

/// 主题 cards open the topic template; 玩法 cards open the play template. MP shelf does the same
/// (`topic-preview` vs `templatedetail`). Passing the live id into `template-detail` for a 主题
/// card loads `/api/template/info` with a topic id and fails.
enum L01TemplateCard {
    static func detailPage(theme: Bool) -> String {
        theme ? "topic-template-detail" : "template-detail"
    }
}

/// `.pcard` size on 模板 (roots.js: `width:300px;height:190px`).
private enum L01TplMetric {
    static let cardWidth: CGFloat = 300
    static let cardHeight: CGFloat = 190
}

// MARK: - Lane helpers shared by 模板 and 主页 (L01Me.swift)

/// Cover tints standing in for the prototype photos.
enum L01TplTint {
    static let all: [Color] = [CheinColor.success, CheinColor.accent, CheinColor.warning, CheinColor.sealInk]

    static func of(_ index: Int) -> Color {
        let n = all.count
        return all[((index % n) + n) % n]
    }

    static func of(id: String) -> Color {
        of(L01Fixtures.topics.firstIndex { $0.id == id } ?? 0)
    }
}

/// A cover: the prototype picture (`t.img`, aspect-fill) when given, else a tinted wash with a soft highlight.
struct L01TplCover: View {
    let tint: Color
    var picture: String? = nil
    /// Live cover (L01FrameData) over the prototype picture.
    var coverURL: String? = nil

    var body: some View {
        if let picture {
            L01LivePicture(local: picture, url: coverURL)
                .accessibilityHidden(true)
        } else {
            wash
        }
    }

    private var wash: some View {
        ZStack {
            CheinColor.surface
            LinearGradient(
                colors: [tint.opacity(0.85), tint.opacity(0.28), CheinColor.surface],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
            RadialGradient(
                colors: [CheinColor.textPrimary.opacity(0.16), Color.clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: CheinSpace.rowHeight * 3
            )
        }
        .accessibilityHidden(true)
    }
}

/// The page's blurred background (proto `.amb`), following a cover.
struct L01TplAmbient: View {
    let tint: Color
    var picture: String? = nil

    var body: some View {
        if let picture {
            photo(picture)
        } else {
            wash
        }
    }

    /// proto `.amb > i.img > b`: the cover blurred 46 px, saturate 1.35, brightness 0.72 at 0.9, under a
    /// 15% → 45% → ground (78%) wash; the cross-fade is the caller's `.transition(.opacity)`.
    private func photo(_ path: String) -> some View {
        ZStack {
            CheinColor.ground
            CheinPicture(path)
                .padding(-CheinSpace.rowHeight * 1.8)
                .blur(radius: 46)
                .saturation(1.35)
                .brightness(-0.28)
                .opacity(0.9)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.15), location: 0),
                    .init(color: CheinColor.ground.opacity(0.45), location: 0.38),
                    .init(color: CheinColor.ground, location: 0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var wash: some View {
        L01TplCover(tint: tint)
            .frame(maxWidth: .infinity)
            .frame(height: CheinSpace.rowHeight * 7)
            .blur(radius: CheinRadius.sheet)
            .opacity(0.6)
            .mask(LinearGradient(colors: [CheinColor.ground, Color.clear], startPoint: .top, endPoint: .bottom))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }
}

/// Progressive blur under a card caption (proto `.pcard .pb`).
struct L01TplProgressiveBlur: View {
    var body: some View {
        Rectangle()
            .fill(.ultraThinMaterial)
            .mask(LinearGradient(colors: [Color.clear, CheinColor.ground, CheinColor.ground], startPoint: .top, endPoint: .bottom))
            .overlay(LinearGradient(colors: [Color.clear, CheinColor.ground.opacity(0.5)], startPoint: .top, endPoint: .bottom))
            .frame(maxHeight: CheinSpace.rowHeight * 1.7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Green tag chip (proto `.chip.green`).
struct L01TplTag: View {
    let copy: CheinCopy
    init(_ copy: CheinCopy) { self.copy = copy }

    var body: some View {
        L01Text(copy)
            .font(.chein(.caption, weight: .semibold))
            .foregroundStyle(CheinColor.success)
            .padding(.horizontal, CheinRadius.xs)
            .padding(.vertical, CheinRadius.xs / 4)
            .background(CheinColor.success.opacity(0.18), in: Capsule())
    }
}

/// Telegram folder tabs: one glass capsule, count badges, a dark see-through pill that travels as a lens.
struct L01TplFolderTabs: View {
    let titles: [CheinCopy]
    let counts: [Int]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var lens
    @State private var moving = false
    @State private var token = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Button { select(i) } label: {
                    HStack(spacing: CheinRadius.xs) {
                        Text(titles[i].text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(counts.indices.contains(i) ? counts[i] : 0)")
                            .font(.chein(.caption, weight: .bold))
                            .monospacedDigit()
                            .padding(.horizontal, CheinRadius.xs * 0.6)
                            .frame(minWidth: CheinRadius.l * 0.65)
                            .background(CheinColor.accent, in: CheinRadius.continuous(CheinRadius.xs))
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .opacity(index == i ? 1 : 0.92)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .background {
                        if index == i {
                            pill.matchedGeometryEffect(id: "lens", in: lens)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(L01PressStyle(scale: 0.97))
                .accessibilityAddTraits(index == i ? .isSelected : [])
                .accessibilityLabel(Text("\(titles[i].text(lang)), \(counts.indices.contains(i) ? counts[i] : 0)"))
            }
        }
        .padding(CheinRadius.xs / 2)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: index)
    }

    private var pill: some View {
        CheinRadius.continuous(CheinRadius.card)
            .fill(moving ? CheinColor.textPrimary.opacity(0.04) : CheinColor.ground.opacity(0.55))
            .overlay(
                CheinRadius.continuous(CheinRadius.card)
                    .stroke(CheinColor.textPrimary.opacity(moving ? 0.38 : 0), lineWidth: 1)
            )
            .shadow(color: CheinColor.ground.opacity(moving ? 0.35 : 0), radius: CheinRadius.s, y: CheinRadius.xs * 0.75)
            .scaleEffect(x: moving ? 1.18 : 1, y: moving ? 1.08 : 1)
    }

    private func select(_ i: Int) {
        guard i != index else { return }
        token += 1
        let mine = token
        withAnimation(reduce ? nil : CheinMotion.pop) {
            index = i
            moving = !reduce
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard mine == token else { return }
            withAnimation(reduce ? nil : CheinMotion.glass) { moving = false }
        }
    }
}

/// Section header (proto `.sec`): title, optional count, optional link with a chevron.
struct L01TplSectionHead: View {
    let title: CheinCopy
    var count: String? = nil
    var linkTitle: CheinCopy? = nil
    var top: CGFloat = CheinSpace.sectionTop
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        HStack(alignment: .center, spacing: CheinRadius.xs) {
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let count {
                Text(count)
                    .font(.chein(.footnote, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinRadius.xs)
                    .padding(.vertical, CheinRadius.xs / 4)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            Spacer(minLength: CheinSpace.side)
            if let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    HStack(spacing: CheinRadius.xs / 2) {
                        if let linkTitle {
                            Text(linkTitle.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Image(systemName: "chevron.right")
                            .font(.chein(.caption, weight: .semibold))
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L01PressStyle())
                .accessibilityLabel(Text((linkTitle ?? title).text(lang)))
                .cheinHaptic(.selection, trigger: taps)
            }
        }
        .frame(minHeight: CheinHit.minimum)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, top)
    }
}

/// Row press: the row's background lights up while touched (proto `.lrow:active` / `.cell:active`).
struct L01TplRowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? CheinColor.textPrimary.opacity(0.06) : Color.clear)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

/// Stagger rise (proto.js `stagger`): the first ten items rise 14 pt and fade in, 0.04 s apart.
struct L01TplRise: ViewModifier {
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var shown = false

    func body(content: Content) -> some View {
        let settled = shown || reduce || index > 9
        return content
            .opacity(settled ? 1 : 0)
            .offset(y: settled ? 0 : CheinRadius.s + 2)
            .scaleEffect(settled ? 1 : 0.985)
            .onAppear {
                guard !shown else { return }
                withAnimation(CheinMotion.pop.delay(0.04 * Double(max(0, index)))) { shown = true }
            }
    }
}

extension View {
    func l01TplRise(_ index: Int) -> some View { modifier(L01TplRise(index: index)) }
}

/// Centred state box (proto `stateBox`): icon well, title, detail, optional white pill.
struct L01TplStateBox: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy? = nil
    var actionTitle: CheinCopy? = nil
    var action: (() -> Void)? = nil
    @Environment(\.cheinLang) private var lang
    @State private var taps = 0

    var body: some View {
        VStack(spacing: CheinRadius.s + 2) {
            Image(systemName: symbol)
                .font(.chein(.title3, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinSpace.cta + 4, height: CheinSpace.cta + 4)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L01Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                L01Text(detail)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button {
                    taps += 1
                    action()
                } label: {
                    Text(actionTitle.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side + 6)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L01PressStyle())
                .padding(.top, CheinRadius.xs / 2)
                .cheinHaptic(.medium, trigger: taps)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop + 2)
        .padding(.horizontal, CheinSpace.side + 6)
        .overlay(CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.12), lineWidth: 0.5))
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.titleToContent)
        .l01TplRise(0)
    }
}

/// Shimmering skeleton blocks (proto `ui.skeleton('cards' | 'profile')`).
struct L01TplSkeleton: View {
    enum Kind { case cards, profile }
    let kind: Kind

    var body: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            switch kind {
            case .cards:
                ForEach(0..<3, id: \.self) { _ in
                    L01TplSkeletonBlock(height: CheinSpace.rowHeight * 3 - CheinRadius.xs)
                }
            case .profile:
                HStack(spacing: CheinRadius.s) {
                    L01TplSkeletonBlock(height: CheinSpace.rowHeight + CheinRadius.s, circle: true)
                        .frame(width: CheinSpace.rowHeight + CheinRadius.s)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        L01TplSkeletonBlock(height: CheinSpace.titleToContent - 2)
                            .containerRelativeFrame(.horizontal) { length, _ in length * 0.42 }
                        L01TplSkeletonBlock(height: CheinRadius.m - 2)
                            .containerRelativeFrame(.horizontal) { length, _ in length * 0.28 }
                    }
                }
                L01TplSkeletonBlock(height: CheinSpace.cta)
                L01TplSkeletonBlock(height: CheinSpace.rowHeight * 2 + CheinRadius.m)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

struct L01TplSkeletonBlock: View {
    let height: CGFloat
    var circle = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        RoundedRectangle(cornerRadius: circle ? height / 2 : CheinRadius.s, style: .continuous)
            .fill(CheinColor.textPrimary.opacity(0.08))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .phaseAnimator(reduce ? [true] : [false, true]) { view, bright in
                view.opacity(bright ? 1 : 0.5)
            } animation: { _ in
                CheinMotion.sheet.delay(0.45)
            }
    }
}

/// Pull-to-refresh as a real pull (zz-flow #9): at the top of a root page the 印 ring inks with the pull, gives a
/// light haptic at 64 pt, and on release spins, reports 已刷新 and gives a success haptic. Place it as an overlay on
/// the content of an `L01Scroll`. `onScroll` reports the content's offset (negative when scrolled up).
struct L01TplPullRefresh: View {
    static let refreshed = CheinCopy(zh: "已刷新", en: "Up to date")
    var onScroll: ((CGFloat) -> Void)? = nil
    let onRefresh: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var rest: CGFloat?
    @State private var pull: CGFloat = 0
    @State private var armed = false
    @State private var spinning = false
    @State private var turn: Double = 0
    @State private var armTick = 0
    @State private var doneTick = 0

    private static let threshold: CGFloat = 64
    private static let ring: CGFloat = 34

    init(onScroll: ((CGFloat) -> Void)? = nil, onRefresh: @escaping () -> Void) {
        self.onScroll = onScroll
        self.onRefresh = onRefresh
    }

    var body: some View {
        GeometryReader { geo in
            let y = geo.frame(in: .named("l01scroll")).minY
            Color.clear
                .onAppear { track(y) }
                .onChange(of: y) { _, next in track(next) }
        }
        .overlay(alignment: .top) { ringView }
        .allowsHitTesting(false)
        .cheinHaptic(.light, trigger: armTick)
        .cheinHaptic(.success, trigger: doneTick)
    }

    private var progress: CGFloat { spinning ? 1 : min(1, pull / Self.threshold) }

    private var ringView: some View {
        let centre = spinning ? max(pull * 0.5, Self.ring) : min(pull, 110) * 0.6
        return ZStack {
            Circle()
                .stroke(CheinColor.textPrimary.opacity(0.18), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(CheinColor.sealInk, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90 + turn))
            Text("印")
                .font(.chein(.footnote, weight: .heavy))
                .foregroundStyle(CheinColor.sealInk)
                .opacity(Double(progress))
        }
        .frame(width: Self.ring, height: Self.ring)
        .scaleEffect(0.6 + 0.4 * progress)
        .opacity(spinning ? 1 : Double(min(1, pull / 24)))
        .offset(y: centre - pull - Self.ring / 2)
        .accessibilityHidden(true)
    }

    private func track(_ raw: CGFloat) {
        if rest == nil { rest = raw }
        let y = raw - (rest ?? 0)
        onScroll?(y)
        let next = max(0, y)
        if next != pull { pull = next }
        guard !spinning else { return }
        if !armed, next >= Self.threshold {
            armed = true
            armTick += 1
        } else if armed, next < Self.threshold * 0.5 {
            armed = false
            refresh()
        }
    }

    private func refresh() {
        spinning = true
        onRefresh()
        withAnimation(reduce ? nil : CheinMotion.sheet.speed(0.5)) { turn += 360 }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            doneTick += 1
            withAnimation(reduce ? nil : CheinMotion.push) { spinning = false }
            turn = 0
        }
    }
}
