import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - 模板 root (proto/pages/core/zzz-a1-roots-1219f.js `template`, over roots.js)
//
// Prototype behaviour carried over:
// - large title 模板 with 我的模板 (tray) and the publish ＋ top-right; ＋ opens 发布主题 / 发布玩法模板 / 导入游戏 /
//   导入 AR 模型 (merchant-locked and publish-error answer with one line instead);
// - the system segmented control 主题 / 玩法 (iOS track + sliding thumb);
// - a featured rail of perforated stamps (252 × 168) with title and tag · meta under each, swiped by hand;
// - tag chips really filter both lists (empty sections hide; nothing left shows the category empty state);
// - `.a1-list` rows (56 pt cover, title, tag · meta, price, chevron), long-press lift + menu (zz-ix);
// - system pull-to-refresh; merchant permission notes are one row each.

struct TemplateRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Live templates (L01FrameData); nil while no provider is registered (previews, CheinHost, tests).
    @State private var live: CheinLoad<L01LiveTemplates>? = nil
    @State private var reloads = 0

    init(state: String) {
        self.state = state
        // Live: the first frame is the loading state, never the sample.
        _live = State(initialValue: L01Live.firstFrame(state))
    }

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
        topic.cover = .live(url: item.coverURL)
        return topic
    }

    private var cards: [L01Fixtures.Topic] {
        if let loaded { return loaded.themes.prefix(3).map(TemplateRoot.topic) }
        return Array(L01Fixtures.topics.prefix(3))
    }

    /// A pull, or coming back from a pushed page, keeps the shown templates when the new read fails (`L01PullKeep`).
    /// true: it came back; false: it failed; nil: cancelled (page left), nothing is said.
    @discardableResult
    private func load() async -> Bool? {
        guard let provider = L01Live.provider else {
            live = nil
            return true
        }
        if live == nil { live = .loading }
        let result = await provider.l01Templates()
        guard !Task.isCancelled else { return nil }
        if L01PullKeep.keepsShown(live, after: result) { return false }
        live = result
        switch result {
        case .loaded, .empty: return true
        case .loading, .failed: return false
        }
    }

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                L01RootChrome(title: CheinCopy(zh: "模板", en: "Templates")) {
                    L01IconButton(system: "tray", label: CheinCopy(zh: "我的模板", en: "My templates")) { session.open("my-templates") }
                        .background(.ultraThinMaterial, in: Circle())
                    L01IconButton(system: "plus", label: CheinCopy(zh: "发布", en: "Publish")) { publish() }
                        .cheinMenuSource()
                        .background(.ultraThinMaterial, in: Circle())
                }
                CheinPaperSegmented(
                    [CheinCopy(zh: "主题", en: "Themes").text(lang), CheinCopy(zh: "玩法", en: "Games").text(lang)],
                    selection: Binding(
                        get: { min(max(session.templateTab, 0), 1) },
                        set: { next in session.templateTab = next }
                    )
                )
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                content
            }
        }
        .refreshable { await pullRefresh() }
        .padding(.top, -CheinSpace.side)
        .background { CheinSealTone.ground.ignoresSafeArea() }
        .task(id: reloads) { await load() }
    }

    /// System pull-to-refresh: a live page reads again; the prototype page settles after a short beat.
    private func pullRefresh() async {
        if live != nil {
            // Native behaviour 7: a failed read keeps the shown templates and says so once; 已刷新 only when it came back.
            guard let cameBack = await load() else { return }
            if !cameBack {
                if case .failed? = live { return }
                session.toast(L01PullKeep.refreshFailed)
                return
            }
        } else {
            try? await Task.sleep(nanoseconds: 600_000_000)
        }
        session.toast(L01TplPullRefresh.refreshed)
    }

    // MARK: publish ＋

    private func publish() {
        if live == nil && shown == "merchant-locked" {
            session.toast(CheinCopy(zh: "仅店主、店长可发布", en: "Only the shop owner and managers can publish"))
        } else if live == nil && shown == "publish-error" {
            session.toast(CheinCopy(zh: "发布信息加载失败", en: "Couldn't load publishing info"))
        } else {
            session.menu = publishMenu
        }
    }

    /// `pubSheet`: 发布主题 / 发布玩法模板 / 导入游戏 (sample-gated in Session) / 导入 AR 模型.
    /// 导入 AR 模型 only where the ar-import page is open (samples), as on 我的模板: a real build would reach a closed page.
    private var publishMenu: L01Menu {
        let base = session.publishMenu()
        let ar: [L01MenuItem] = CheinData.showsSample("ar-import")
            ? [L01MenuItem(title: CheinCopy(zh: "导入 AR 模型", en: "Import AR model")) { session.open("station-reveal") }]
            : []
        return L01Menu(title: CheinCopy(zh: "发布", en: "Publish"), items: base.items + ar)
    }

    /// One `.a1-list` row per merchant note (merchant-error / publish-error / merchant-locked).
    @ViewBuilder
    private var merchantNote: some View {
        if live == nil, let note = noteRow {
            CheinSealList([note])
                .padding(.horizontal, CheinSpace.side - CheinSealMetric.side)
                .padding(.top, CheinSpace.side)
        }
    }

    private var noteRow: CheinSealRowModel? {
        switch shown {
        case "merchant-error":
            return CheinSealRowModel(
                id: "merchant-error",
                lead: .icon("exclamationmark.triangle.fill", tint: L01ClubsTone.warnTile),
                title: CheinCopy(zh: "岗位权限加载失败", en: "Couldn't load role permissions").text(lang),
                subtitle: AnyView(Text(CheinCopy(zh: "点按重试", en: "Tap to retry").text(lang))),
                dense: true
            ) { session.setState("template", "merchant") }
        case "publish-error":
            return CheinSealRowModel(
                id: "publish-error",
                lead: .icon("exclamationmark.triangle.fill", tint: L01ClubsTone.warnTile),
                title: CheinCopy(zh: "发布信息加载失败", en: "Couldn't load publishing info").text(lang),
                subtitle: AnyView(Text(CheinCopy(zh: "点按重试", en: "Tap to retry").text(lang))),
                dense: true
            ) { session.toast(CheinCopy(zh: "已重新加载", en: "Reloaded")) }
        case "merchant-locked":
            return CheinSealRowModel(
                id: "merchant-locked",
                lead: .icon("lock.fill", tint: L01TplTone.lockTile),
                title: CheinCopy(zh: "仅店主、店长可发布", en: "Only the shop owner and managers can publish").text(lang),
                dense: true
            ) { session.toast(CheinCopy(zh: "仅店主、店长可发布", en: "Only the shop owner and managers can publish")) }
        default:
            return nil
        }
    }

    @ViewBuilder
    private var content: some View {
        if shown == "loading" {
            L01ClubsSkeleton(kind: .template)
        } else if shown == "error" {
            failed
        } else if shown == "empty" {
            L01TplStateBox(
                symbol: "sparkles",
                title: CheinCopy(zh: "还没有模板", en: "No templates yet"),
                actionTitle: CheinCopy(zh: "发布", en: "Publish")
            ) { publish() }
        } else {
            merchantNote
            featured
                .padding(.top, CheinRadius.s)
            chips
                .padding(.top, CheinRadius.xs)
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
            L01TplStateBox(
                symbol: "exclamationmark.triangle",
                title: CheinCopy(zh: "模板加载失败", en: "Couldn't load templates"),
                detail: CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again"),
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
        ) {
            live = .loading
            reloads += 1
        }
    }

    // MARK: featured stamps (`.a1-feat`)

    private var featured: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: L01TplMetric.featGap) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { i, topic in
                    featuredCard(topic)
                        .l01TplRise(i)
                }
            }
            .padding(.vertical, CheinRadius.xs)
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    private func featuredCard(_ topic: L01Fixtures.Topic) -> some View {
        let page = L01TemplateCard.detailPage(theme: true)
        return L01Hold(make: { session.cardHoldMenu(page: page, params: ["id": topic.id]) }) {
            Button { session.consumeTap { session.open(page, params: ["id": topic.id]) } } label: {
                VStack(alignment: .leading, spacing: 2) {
                    CheinStamp(width: L01TplMetric.stampWidth, height: L01TplMetric.stampHeight) {
                        L01TplCover(tint: L01TplTint.of(id: topic.id), picture: topic.picture, cover: topic.cover)
                    }
                    .padding(.bottom, CheinRadius.s - 2)
                    .accessibilityHidden(true)
                    L01Text(topic.title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinSealTone.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Text(tagMeta(topic))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinSealTone.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                }
                .frame(width: L01TplMetric.stampWidth, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L01CardTap())
            .accessibilityElement(children: .combine)
        }
    }

    private func tagMeta(_ topic: L01Fixtures.Topic) -> String { L01TemplateCard.line(tag: topic.tag.text(lang), meta: topic.meta.text(lang)) }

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
            .padding(.vertical, CheinRadius.xs / 2)
        }
        .contentMargins(.horizontal, CheinSpace.side, for: .scrollContent)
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
                section(CheinCopy(zh: "全部主题", en: "All themes"), all, theme: true, more: true)
            }
            if !quick.isEmpty {
                section(CheinCopy(zh: "两小时内玩完", en: "Under 2 hours"), quick, theme: true, more: false)
            }
        }
        .padding(.bottom, CheinSpace.rowHeight * 2)
    }

    private var gameList: some View {
        let games = gameRows
        return VStack(alignment: .leading, spacing: 0) {
            if games.isEmpty && loaded?.gamesRead == false {
                liveFailed
            } else if games.isEmpty {
                filterEmpty
            } else {
                section(CheinCopy(zh: "全部玩法", en: "All games"), games, theme: false, more: false)
            }
        }
        .padding(.bottom, CheinSpace.rowHeight * 2)
    }

    private var filterEmpty: some View {
        L01TplStateBox(
            symbol: "sparkles",
            title: CheinCopy(zh: "这个分类还没有模板", en: "No templates in this category yet")
        )
        .transition(.opacity)
    }

    /// `.a1-sec`: `A1.head` (22 bold, 全部 ›) over an `.a1-list` inset card; the kit's 20 pt inset is pulled to
    /// the 16 pt page margin.
    private func section(_ title: CheinCopy, _ topics: [L01Fixtures.Topic], theme: Bool, more: Bool) -> some View {
        let openAll: (() -> Void)? = more ? { session.open("topic-list") } : nil
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            CheinSealSectionHeader(
                title.text(lang),
                more: more ? CheinCopy(zh: "全部", en: "All").text(lang) : nil,
                action: openAll
            )
            CheinSealList(topics.map { row($0, theme: theme) })
        }
        .padding(.horizontal, CheinSpace.side - CheinSealMetric.side)
        .padding(.top, CheinSpace.sectionTop - 2)
    }

    private func row(_ topic: L01Fixtures.Topic, theme: Bool) -> CheinSealRowModel {
        let page = L01TemplateCard.detailPage(theme: theme)
        return CheinSealRowModel(
            id: topic.id,
            lead: .picture(AnyView(L01TplCover(tint: L01TplTint.of(id: topic.id), picture: topic.picture, cover: topic.cover))),
            title: topic.title.text(lang),
            subtitle: AnyView(Text(tagMeta(topic))),
            value: price(topic)
        ) {
            session.open(page, params: ["id": topic.id])
        }
    }

    /// `value: t.price ? '¥' + t.price : '免费'` — prototype prices for the sample topics only; live templates carry
    /// no price yet, so their rows show none.
    private func price(_ topic: L01Fixtures.Topic) -> String? {
        guard live == nil, let yuan = L01TplTone.samplePrice[topic.id] else { return nil }
        return yuan > 0 ? "¥\(yuan)" : CheinCopy(zh: "免费", en: "Free").text(lang)
    }
}

/// Colours and sample values of the 模板 root that the kit does not carry.
enum L01TplTone {
    /// `tint: '#7D7265'` on the merchant-locked row.
    static let lockTile = CheinColor.strong
    /// proto data.js `price` of the sample topics (fixture path only).
    static let samplePrice: [String: Int] = ["t1": 39, "t2": 49, "t3": 59, "t4": 29, "t5": 39, "t6": 0]
}

/// 主题 cards open the topic template; 玩法 cards open the play template. MP shelf does the same
/// (`topic-preview` vs `templatedetail`). Passing the live id into `template-detail` for a 主题
/// card loads `/api/template/info` with a topic id and fails.
enum L01TemplateCard {
    /// `tag · meta`; a live template without a game count or a length has no meta, so no dot stands alone.
    static func line(tag: String, meta: String) -> String {
        [tag, meta].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    static func detailPage(theme: Bool) -> String {
        theme ? "topic-template-detail" : "template-detail"
    }
}

/// `.a1-featc` geometry (zzz-a1-roots-1219f.js: stamp 252 × 168, 14 pt gap).
private enum L01TplMetric {
    static let stampWidth: CGFloat = 252
    static let stampHeight: CGFloat = 168
    static let featGap: CGFloat = 14
}

// MARK: - Lane helpers shared by 模板 and 主页 (L01Me.swift)

/// Cover tints standing in for the prototype photos.
enum L01TplTint {
    static let all: [Color] = [CheinColor.success, CheinColor.accent, CheinColor.warning, CheinColor.swipePin]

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
    /// QA-404: a live topic's cover replaces the prototype picture (neutral fill while it loads or when missing).
    var cover: L01Cover = .sample

    var body: some View {
        if let picture {
            L01LivePicture(cover, sample: picture)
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
    /// A live cover; the plain ground shows while it loads and when it fails.
    var remote: URL? = nil

    var body: some View {
        if let picture {
            photo { CheinPicture(picture) }
        } else if let remote {
            photo { CheinRemotePicture(url: remote) { _ in Color.clear } }
        } else {
            wash
        }
    }

    /// proto `.amb > i.img > b`: the cover blurred 46 px, saturate 1.35, brightness 0.72 at 0.9, under a
    /// 15% → 45% → ground (78%) wash; the cross-fade is the caller's `.transition(.opacity)`.
    private func photo<Picture: View>(@ViewBuilder _ picture: () -> Picture) -> some View {
        ZStack {
            CheinColor.ground
            picture()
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
                            .foregroundStyle(CheinColor.primaryText)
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

    /// Reference template@empty / @error: the quiet page box (grey glyph, no card); failures show wifi.slash.
    var body: some View {
        L01ClubsStateBox(
            symbol: symbol.hasPrefix("wifi") || symbol.hasPrefix("exclamationmark") ? "wifi.slash" : symbol,
            title: title,
            detail: detail,
            actionTitle: actionTitle,
            action: action
        )
        .l01TplRise(0)
    }
}

/// Shimmering skeleton blocks (proto `ui.skeleton('cards' | 'profile')`).
struct L01TplSkeleton: View {
    enum Kind { case cards, profile }
    let kind: Kind
    @Environment(\.cheinLang) private var lang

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
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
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
                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90 + turn))
            Text("印")
                .font(.chein(.footnote, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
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
