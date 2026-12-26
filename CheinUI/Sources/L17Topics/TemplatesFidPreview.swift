import SwiftUI
import CheinDesign

/// topic-preview (proto zzz-r2-1219f-a.js · Direction A 朱印): a fanned deck of chapter stamps with the seal, the
/// centred serif title, 包含 and 章节 lists, and the 详情 + 用这个模板 dock. A chapter row lifts and flips its card.
struct L17TopicPreview: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var systemSize
    @ObservedObject private var reading = L17Reading.shared
    /// The chapter whose card is open, by id: a refresh can put another chapter at the same place.
    @State private var flip: String?
    /// Where that chapter is now; nil when a refresh took it away (no card open).
    private var flipIndex: Int? { flip.flatMap { id in L17Data.chapters.firstIndex(where: { $0.id == id }) } }
    /// 开始这一章 of a chapter card. A template has no play of its own: play-session needs `topicId` / `activityId`,
    /// else a real play shows 链接已失效, so live leaves the button out; previews push the sample play.
    private var chapterPlay: (() -> Void)? {
        if L17PlayLink.params(topicLaneID: nil) == nil { return nil }
        return {
            flip = nil
            session.go("play-session")
        }
    }
    @State private var turn = 0
    @State private var deckTaps = 0
    @State private var useTaps = 0
    @State private var theme = L17TplHandoff.theme()
    /// The theme id handed over by the opener; nil means `theme` is only the preview fallback.
    @State private var handedID = L17TplHandoff.themeID
    /// Live read (`L17TopicsData.l17Theme`) of the handed-off theme.
    @State private var livePhase = "loading"
    /// 用这个模板 is on its way to the server; the page is on screen (an answer after leaving opens nothing).
    @State private var copying = false
    @State private var onScreen = false

    private var liveMode: Bool {
        L17Live.isLive && handedID != nil && L17Live.themeServerID(theme.id) != nil && session.pageState == "normal"
    }

    private var phase: String {
        // Live without a handed-over server theme (or with the preview fallback): no sample theme drawn as real content.
        if L17Live.isLive && !liveMode && session.pageState == "normal" { return "missing-param" }
        return liveMode ? livePhase : session.pageState
    }

    /// True when the server answered; a failed read keeps what is on screen (`L17Live.readTheme`).
    @discardableResult
    private func loadLive() async -> Bool {
        guard liveMode else { return false }
        let key = theme.id
        if L17LiveCache.themeDetails[key] == nil { livePhase = "loading" }
        let next = await L17Live.readTheme(key)
        if let live = L17LiveCache.themeDetails[key] { theme = live }
        L17LiveCache.chaptersKey = key
        livePhase = next.phase
        return next.answered
    }

    private var typeSize: DynamicTypeSize { max(systemSize, reading.size) }
    private var deck: [L17Chapter] { L17Data.chapters }
    private var chapters: [L17Chapter] { L17Data.slicedChapters(nodeBudget: min(theme.games, 6)) }
    private var stops: [L17Node] { chapters.flatMap(\.nodes) }

    var body: some View {
        Group {
            switch phase {
            case "loading":
                L17TplPage(title: L17Copy("主题模板", "Theme template")) { _ in
                    L17TplSkeleton()
                }
            case "error":
                L17TplPage(title: L17Copy("主题模板", "Theme template")) { _ in
                    L17TplStateBlock(
                        symbol: "wifi.slash",
                        title: L17Copy("主题模板加载失败", "Couldn’t load this template"),
                        detail: L17Copy("检查网络后重试", "Check your connection and try again"),
                        actionTitle: L17Copy("重试", "Try again")
                    ) {
                        if liveMode { Task { await loadLive() } }
                        else { withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" } }
                    }
                }
            case "missing-param":
                L17TplPage(title: L17Copy("主题模板", "Theme template")) { _ in
                    L17TplStateBlock(
                        symbol: "link",
                        title: L17Copy("链接已失效", "This link no longer works"),
                        actionTitle: L17Copy("去模板货架", "Browse templates")
                    ) { session.go("template-shelf") }
                }
            default:
                ZStack {
                    page
                        // On the page only: the chapter card has its own scroll view and does not inherit the pull.
                        .refreshable {
                            if liveMode, !(await loadLive()), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
                        }
                        .accessibilityHidden(flipIndex != nil)
                    if let flipIndex {
                        L17TplFlipCard(
                            chapters: deck,
                            index: flipIndex,
                            onClose: { self.flip = nil },
                            onStart: chapterPlay
                        )
                        .zIndex(10)
                        .transition(.identity)
                    }
                }
                .l17TplHidesNavBar(flipIndex != nil)
            }
        }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, typeSize)
        .onAppear {
            onScreen = true
            L17LiveCache.chaptersKey = liveMode ? theme.id : nil
        }
        .onDisappear { onScreen = false }
        .task { await loadLive() }
    }

    /// 用这个模板: live, the server's copy first, then the editor on that draft (`L17ThemeUse`).
    private func useTemplate() {
        useTaps += 1
        L17TplHandoff.themeID = theme.id
        guard liveMode, let id = L17Live.themeServerID(theme.id), let provider = L17Live.provider else {
            session.go("publish-topic", params: ["fromTemplate": theme.id])
            return
        }
        guard !copying else { return }
        copying = true
        Task { @MainActor in
            let result: L17ThemeUseResult = await provider.l17UseTheme(id: id)
            copying = false
            guard onScreen else { return }
            switch L17ThemeUse.step(result) {
            case .open(let params): session.go("publish-topic", params: params)
            case .signIn: session.go(CheinLink.to("login"))
            case .say(let line): session.report(line)
            case .wait: break
            }
        }
    }

    /// proto zzz-r2-1219f-a.js topic-preview: the fanned deck of chapter stamps with the seal, the centred kicker and
    /// serif title, 包含, 章节, and the 详情 glass capsule + 用这个模板 dock.
    private var page: some View {
        L17TplPage(title: theme.title, hasTrailing: false, titleAfter: 420, trailing: { EmptyView() }) { _ in
            deckView
                .padding(.top, 4)
            VStack(spacing: 6) {
                Text(L17Copy("主题模板 · 可直接套用", "Theme template · ready to use").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .tracking(0.2)
                    .foregroundStyle(CheinPaper.ink2)
                Text(theme.title.text(lang))
                    .font(.cheinSerif(30, relativeTo: .largeTitle))
                    .foregroundStyle(CheinPaper.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, CheinRadius.s)
            L17TplSection(L17Copy("包含", "Inside"))
            L17TplList {
                ForEach(Array(checks.enumerated()), id: \.offset) { index, item in
                    CheinPaperRow(item.text(lang), chevron: false, separator: index > 0 ? 70 : nil, titleWeight: .semibold) {
                        CheinPaperLeadIcon(["flag.fill", "clock", "medal", "sparkles"][min(index, 3)])
                    }
                }
            }
            if !chapters.isEmpty {
                L17TplSection(L17Copy("章节", "Chapters"))
                L17TplTimeline(items: chapters.map { L17TplTimeline.Item(title: $0.title, detail: $0.story) }) { index in
                    flip = chapters.indices.contains(index) ? chapters[index].id : nil
                }
            }
            Color.clear.frame(height: CheinSpace.titleToContent)
        } dock: {
            HStack(spacing: 10) {
                Button(action: {
                    L17TplHandoff.themeID = theme.id
                    session.go("topic-template-detail", params: ["id": theme.id])
                }) {
                    Text(L17Copy("详情", "Details").text(lang))
                }
                .buttonStyle(L17TplGlassCapsuleStyle())
                if L17ThemeUse.shows(live: liveMode) {
                    Button(action: useTemplate) {
                        Text(L17Copy("用这个模板", "Use this template").text(lang))
                    }
                    .buttonStyle(CheinDockButtonStyle(.primary))
                    .disabled(copying)
                    .cheinHaptic(.medium, trigger: useTaps)
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, 10)
            .padding(.bottom, 8)
        }
    }

    // MARK: deck

    /// The theme cover and the first two chapter pictures.
    private var deckFaces: [(symbol: String, picture: String?)] {
        var faces: [(symbol: String, picture: String?)] = [(symbol: theme.symbol, picture: theme.cover)]
        for chapter in deck.prefix(2) {
            faces.append((symbol: L17TplStory.symbol(chapter), picture: chapter.cover))
        }
        return faces
    }

    /// `.r2a-deck`: three 220 pt stamps (3:4) fanned ±86 pt / ±9° at 88 %; a tap sends the front one to the back
    /// (`p k → p (k + 2) % 3`) with a spring. The seal sits over the front stamp's lower-right corner.
    private var deckView: some View {
        let faces = deckFaces
        return Button(action: {
            deckTaps += 1
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { turn += 1 }
        }) {
            ZStack(alignment: .top) {
                ForEach(faces.indices, id: \.self) { index in
                    let slot = (index + 2 * turn) % 3
                    CheinPaperStamp {
                        L17TdArt(symbol: faces[index].symbol, picture: faces[index].picture)
                            .frame(width: 202, height: 269)
                    }
                    .scaleEffect(slot == 0 ? 1 : 0.88)
                    .rotationEffect(.degrees([0, -9, 9][slot]))
                    .offset(x: [0, -86, 86][slot])
                    .opacity(slot == 0 ? 1 : 0.85)
                    .zIndex(slot == 0 ? 2 : 1)
                    .padding(.top, 10)
                }
                CheinPaperSeal(L17TplSeal.glyph(theme.title), size: 52, angle: -7)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                    .offset(x: 96, y: 258)
                    .zIndex(3)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 330, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .cheinHaptic(.selection, trigger: deckTaps)
        .accessibilityLabel(Text(L17Copy("翻看章节卡", "Flip through chapters").text(lang)))
    }

    private var checks: [CheinCopy] {
        let durZH = L17Minutes.zh(theme.minutes)
        let durEN = L17Minutes.en(theme.minutes)
        if theme.productType == 1 {
            var rows = [
                L17Copy("\(chapters.count) 章节 · \(stops.count) 节点", "\(chapters.count) chapters · \(stops.count) stops"),
                L17Copy("约 \(durZH)", "About \(durEN)")
            ]
            // The badge name is the sample theme's; live themes carry no badge.
            if !liveMode { rows.append(L17Copy("勋章「年轮收藏家」", "Badge “Tree Ring Collector”")) }
            return rows
        }
        if stops.count <= 1 {
            return [L17Copy("1 个玩法", "1 game"), L17Copy("约 \(durZH)", "About \(durEN)")]
        }
        let heads = chapters.map { chapter -> CheinCopy in
            let zh = chapter.title.zh.split(separator: " ").first.map(String.init) ?? chapter.title.zh
            let en = chapter.title.en.split(separator: "·").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? chapter.title.en
            return L17Copy(zh, en)
        }
        let each = max(1, Int((Double(theme.minutes) / Double(max(stops.count, 1))).rounded()))
        return [
            L17Copy(heads.map(\.zh).joined(separator: " / "), heads.map(\.en).joined(separator: " / ")),
            L17Copy("\(stops.count) 个小玩法", "\(stops.count) small games"),
            L17Copy("首局约 \(L17Minutes.zh(each))", "First round about \(L17Minutes.en(each))")
        ]
    }
}
