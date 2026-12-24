import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - info-guide

struct L17InfoGuide: View {
    @Binding var session: L17Session
    /// Live reads (`L17TopicsData.l17GuideGames` / `l17GuideDocs`): phase and rows of each section.
    @State private var gamesPhase = "loading"
    @State private var docsPhase = "loading"
    @State private var liveGames: [L17Game] = []
    @State private var liveDocs: [L17Doc] = []
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    private var templatesState: String {
        if provider != nil { return gamesPhase }
        switch session.pageState {
        case "tpl-error": return "error"
        case "tpl-empty": return "empty"
        case "docs-error", "docs-empty": return "normal"
        default: return session.pageState
        }
    }
    private var docsState: String {
        if provider != nil { return docsPhase }
        switch session.pageState {
        case "docs-error": return "error"
        case "docs-empty": return "empty"
        case "tpl-error", "tpl-empty": return "normal"
        default: return session.pageState
        }
    }
    private var games: [L17Game] { provider == nil ? L17Data.guideTemplates : liveGames }
    private var docList: [L17Doc] { provider == nil ? L17Data.docs : liveDocs }

    /// A pull to refresh (`refresh`) keeps the section on screen while it reads and after a failed read.
    /// True when the server answered.
    @discardableResult
    private func loadGames(refresh: Bool = false) async -> Bool {
        guard let provider else { return false }
        if !refresh { gamesPhase = "loading" }
        let result = await provider.l17GuideGames()
        switch result {
        case .loaded(let rows):
            let mapped: [L17Game] = rows.prefix(6).map { L17Live.game($0, samples: L17Data.sampleGuideTemplates + L17Data.sampleShelfGames) }
            liveGames = mapped
            L17LiveCache.guideTemplates = mapped
            gamesPhase = mapped.isEmpty ? "empty" : "normal"
            return true
        case .empty:
            liveGames = []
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
    private func loadDocs(refresh: Bool = false) async -> Bool {
        guard let provider else { return false }
        if !refresh { docsPhase = "loading" }
        let result = await provider.l17GuideDocs()
        switch result {
        case .loaded(let rows):
            let mapped: [L17Doc] = rows.map { L17Live.doc($0) }
            liveDocs = mapped
            L17LiveCache.docs = mapped
            docsPhase = mapped.isEmpty ? "empty" : "normal"
            return true
        case .empty:
            liveDocs = []
            docsPhase = "empty"
            return true
        case .failed:
            if !refresh { docsPhase = "error" }
            return false
        case .loading:
            return false
        }
    }

    var body: some View {
        L17Screen(title: L17Copy("城瘾玩法", "Chein games"), showsBack: true) {
            VStack(alignment: .leading, spacing: 0) {
                // zzz-r2-1219f-a.js info-guide: the three modes as one grouped card (tile, title + line, chevron).
                L17ProjGroup {
                    mode(L17Copy("城市定向", "City orienteering"), L17Copy("按顺序走完每一站", "Stops in order"), "flag.fill", index: 0) { session.go("home") }
                    mode(L17Copy("自由探索", "Free exploring"), L17Copy("按自己的顺序盖章", "Collect stamps in any order"), "point.topleft.down.to.point.bottomright.curvepath", index: 1) { session.go("home") }
                    mode(L17Copy("漫游", "Roaming"), L17Copy("走过的街区会被点亮", "Streets you walk light up"), "location.fill", index: 2) { session.go("roam") }
                }
                .padding(.top, L17Metric.tight)
                .l17ProjRise(0)
                L17ProjSection(title: L17Copy("现成玩法", "Ready-made games"))
                templates
                if templatesState != "loading" || docsState != "loading" {
                    L17ProjSection(title: L17Copy("玩法文档", "Guides"))
                    docs
                }
            }
            .padding(.bottom, L17Metric.section)
            .animation(reduceMotion ? nil : CheinMotion.push, value: session.pageState)
            .animation(reduceMotion ? nil : CheinMotion.push, value: gamesPhase)
            .animation(reduceMotion ? nil : CheinMotion.push, value: docsPhase)
        }
        .task {
            await loadGames()
            await loadDocs()
        }
        .refreshable { await refresh() }
    }

    /// Pull to refresh: both sections re-read and stay on screen; a failed read says 加载失败 once.
    private func refresh() async {
        guard provider != nil else { return }
        let games = await loadGames(refresh: true)
        let docs = await loadDocs(refresh: true)
        if !(games && docs), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
    }

    private func mode(_ title: CheinCopy, _ line: CheinCopy, _ symbol: String, index: Int, action: @escaping () -> Void) -> some View {
        L17ProjRow(title: title, subtitle: line, line: index > 0, action: action) {
            L17ProjTile(symbol: symbol)
        }
    }

    @ViewBuilder
    private var templates: some View {
        switch templatesState {
        case "loading":
            L17ProjListBones()
                .transition(.opacity)
        case "error":
            L17ProjNoticeRow(
                symbol: "exclamationmark.triangle.fill",
                tint: CheinColor.destructive,
                title: L17Copy("现成玩法加载失败", "Couldn’t load games"),
                subtitle: L17Copy("轻点重试", "Tap to retry")
            ) {
                if provider != nil { Task { await loadGames() } } else { session.pageState = "normal" }
            }
        case "empty":
            L17ProjNoticeRow(
                symbol: "sparkle",
                title: L17Copy("还没有上架的现成玩法", "No ready-made games yet"),
                subtitle: L17Copy("去发布广场", "Go to Publish")
            ) { session.go("template") }
        default:
            L17ProjGroup {
                ForEach(Array(games.enumerated()), id: \.element.id) { index, game in
                    // projects.js TPLS: push template-detail { id }.
                    L17ProjRow(title: game.title, subtitle: gameLine(game), line: index > 0, action: { open(game) }) {
                        L17ProjThumb(symbol: game.symbol, picture: game.cover)
                    }
                    .modifier(L17ProjLift(actions: [
                        L17ProjAction(id: "open", title: L17Copy("查看玩法", "View game"), symbol: "eye") { open(game) },
                        L17ProjAction(id: "start", title: L17Copy("开始", "Start"), symbol: "play") { open(game) }
                    ]))
                }
                L17ProjRow(title: L17Copy("更多玩法", "More games"), line: !games.isEmpty, action: { session.go("template") }) {
                    L17ProjTile(symbol: "arrow.right")
                } sub: {
                    EmptyView()
                } accessory: {
                    L17ProjChevron()
                }
            }
            .l17ProjRise(1)
        }
    }

    private func gameLine(_ game: L17Game) -> CheinCopy {
        game.uses > 0 ? L17Copy("\(game.uses) 次游玩", "\(game.uses) plays") : game.short
    }

    private func open(_ game: L17Game) {
        L17TplHandoff.gameID = game.id
        session.go("template-detail")
    }

    @ViewBuilder
    private var docs: some View {
        switch docsState {
        case "loading":
            L17ProjListBones(rows: 2)
        case "error":
            L17ProjNoticeRow(
                symbol: "exclamationmark.triangle.fill",
                tint: CheinColor.destructive,
                title: L17Copy("玩法文档加载失败", "Couldn’t load guides"),
                subtitle: L17Copy("轻点重试", "Tap to retry")
            ) {
                if provider != nil { Task { await loadDocs() } } else { session.pageState = "normal" }
            }
        case "empty":
            L17ProjNoticeRow(symbol: "doc.text.fill", title: L17Copy("暂无玩法说明", "No guides yet"))
        default:
            L17InfoDocGroup(docs: docList, riseFrom: 2) { open($0) }
        }
    }

    private func open(_ doc: L17Doc) {
        L17Handoff.docID = doc.id
        session.go("info-detail", params: ["id": doc.id])
    }
}

/// `R.list` of documents: doc tile, title, grey summary (wraps), chevron, hairlines from the text column.
struct L17InfoDocGroup: View {
    let docs: [L17Doc]
    var riseFrom: Int = 0
    let open: (L17Doc) -> Void

    var body: some View {
        L17ProjGroup {
            ForEach(Array(docs.enumerated()), id: \.element.id) { index, doc in
                L17ProjRow(title: doc.title, subtitle: doc.summary, line: index > 0, action: { open(doc) }) {
                    L17ProjTile(symbol: "doc.text.fill")
                }
            }
        }
        .l17ProjRise(riseFrom)
    }
}

// MARK: - info-detail

struct L17InfoDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPushedPage) private var pushed
    /// Live read (`L17TopicsData.l17GuideDocs`, the same `informationList` the old detail used): phase of the page.
    @State private var livePhase = "loading"
    @State private var titleInBar = false

    /// The live provider, only for the normal prototype state (other states stay previews).
    private var provider: L17TopicsData? {
        session.pageState == "normal" ? L17Live.provider : nil
    }

    private var phase: String { provider == nil ? session.pageState : livePhase }

    /// A pushed server id (`12`) reads the live doc `info-12`.
    private var docID: String {
        let raw = session.docID
        return Int(raw) != nil ? "info-\(raw)" : raw
    }

    private var doc: L17Doc { L17Data.doc(provider == nil ? session.docID : docID) }

    /// A pull to refresh (`refresh`) re-reads past the cache and keeps the article on screen while it reads and
    /// after a failed read. True when the server answered.
    @discardableResult
    private func load(refresh: Bool = false) async -> Bool {
        guard let provider else { return false }
        if refresh || L17LiveCache.docs == nil {
            if !refresh { livePhase = "loading" }
            switch await provider.l17GuideDocs() {
            case .loaded(let rows):
                L17LiveCache.docs = rows.map { L17Live.doc($0) }
            case .empty:
                L17LiveCache.docs = []
            case .failed:
                if !refresh { livePhase = "error" }
                return false
            case .loading:
                return false
            }
        }
        let docs: [L17Doc] = L17LiveCache.docs ?? []
        if session.docID.isEmpty {
            livePhase = "missing-param"
        } else {
            livePhase = docs.contains(where: { $0.id == docID }) ? "normal" : "unavailable"
        }
        return true
    }

    var body: some View {
        ScrollView {
            Group {
                switch phase {
                case "loading":
                    loading
                case "missing-param":
                    L17ProjStateBox(
                        symbol: "link",
                        title: L17Copy("链接已失效", "This link no longer works"),
                        actionTitle: L17Copy("看全部玩法说明", "All guides"),
                        primary: false,
                        bordered: false
                    ) { session.go("info-guide") }
                    .padding(.top, CheinSpace.rowHeight * 2)
                case "unavailable":
                    L17ProjStateBox(
                        symbol: "doc.text",
                        title: L17Copy("这篇说明暂时没有内容", "This guide is empty for now"),
                        actionTitle: L17Copy("看全部玩法说明", "All guides"),
                        primary: false,
                        bordered: false
                    ) { session.go("info-guide") }
                    .padding(.top, CheinSpace.rowHeight * 2)
                case "error":
                    L17ProjStateBox.failure(L17Copy("加载失败", "Couldn’t load")) {
                        if provider != nil {
                            L17LiveCache.docs = nil
                            Task { await load() }
                        } else {
                            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" }
                        }
                    }
                default:
                    content
                        .id(doc.id)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, L17Metric.section)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(L17InfoScrollKey.space)).minY } action: { y in
                let next = -y > CheinSpace.rowHeight
                if next != titleInBar { titleInBar = next }
            }
        }
        .coordinateSpace(.named(L17InfoScrollKey.space))
        .navigationTitle(phase == "normal" ? doc.title.text(lang) : "")
        .l17InlineTitle()
        .toolbar { toolbarItems }
        .task { await load() }
        .refreshable {
            if provider != nil, !(await load(refresh: true)), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
        }
    }

    /// proto `ifd.nav`: no bar title at rest (the article title is the page's own 28 pt heading), share on the right.
    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if !pushed {
            ToolbarItem(placement: .l17Lead) { L17BackButton() }
        }
        ToolbarItem(placement: .principal) {
            Text(phase == "normal" ? doc.title.text(lang) : "")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1)
                .opacity(titleInBar ? 1 : 0)
                .animation(reduceMotion ? nil : CheinMotion.glass, value: titleInBar)
                .accessibilityHidden(!titleInBar)
        }
        // proto `ifd.nav`: share stays on the loading skeleton and the load error (12-21 pairs).
        // Release: 分享 only with the article's own link, and only once the article itself is read (while it loads or
        // after an error the page has no title of its own to send); previews keep the approved states.
        if CheinData.samplesAllowed ? ["normal", "loading", "error"].contains(phase) : (phase == "normal" && shareLink != nil) {
            ToolbarItem(placement: .l17Trail) {
                L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享", "Share"),
                              share: CheinData.samplesAllowed ? nil : L17Share(text: shareText, link: shareLink)) {
                    session.show(.share(shareText, link: shareLink))
                }
            }
        }
    }

    /// `R.skeleton('detail')` without the hero.
    private var loading: some View {
        L17R2Skeleton(kind: .detail, hero: false)
    }

    /// `2026-11-20 10:00` → `2026-11-20` (proto `d.time.slice(0, 10)`).
    private var date: String {
        String(doc.time.text(lang).prefix(10))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                // `.r2a-h1` 28 bold, `.r2a-date` 15 ink2, 20 pt to the body.
                L17Text(doc.title, style: .title1, weight: .bold)
                    .padding(.top, 4)
                    .accessibilityAddTraits(.isHeader)
                Text(date)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .monospacedDigit()
                    .padding(.top, 6)
                    .padding(.bottom, 20)
                // `.r2a-doc`: 17 pt ink, 1.65 line height; h5 20 bold (26 above, 8 below); p / ul 14 below; li 8 apart.
                ForEach(Array(doc.blocks.enumerated()), id: \.offset) { index, block in
                    blockView(block, index: index)
                        .l17ProjRise(index)
                }
            }
            .padding(.horizontal, L17Metric.inset)
            L17ProjSection(title: L17Copy("更多玩法说明", "More guides"), top: L17Metric.section - 14)
            L17InfoDocGroup(docs: L17Data.docs.filter { $0.id != doc.id }, riseFrom: doc.blocks.count) { other in
                // proto `push: 'info-detail', params: { id }`: a new page on the stack, this one stays put for swipe-back.
                L17Handoff.docID = other.id
                session.go("info-detail", params: ["id": other.id])
            }
        }
    }

    @ViewBuilder
    private func blockView(_ block: L17Block, index: Int) -> some View {
        let blocks = doc.blocks
        if index > 0, case .link = block, case .paragraph = blocks[index - 1] {
            EmptyView()
        } else if case .paragraph(let copy) = block,
                  index + 1 < blocks.count,
                  case .link(let link, let page) = blocks[index + 1] {
            Button(action: { session.go(page) }) {
                // proto `<p>…领取 <a>城市印记</a>。</p>`: one sentence, the accent link inline, the full stop after it.
                (Text(copy.text(lang)).foregroundStyle(CheinColor.textPrimary)
                    + Text(lang == .en ? " " : "")
                    + Text(link.text(lang)).foregroundStyle(CheinColor.accent).underline()
                    + Text(lang == .en ? "." : "。").foregroundStyle(CheinColor.textPrimary))
                    .font(.chein(.body))
                    .lineSpacing(L17Metric.tight)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .padding(.bottom, 14)
            .accessibilityHint(Text(L17Copy("打开\(link.zh)", "Opens \(link.en)").text(lang)))
        } else {
            switch block {
            case .heading(let copy):
                L17Text(copy, style: .title3, weight: .bold)
                    .padding(.top, index == 0 ? 0 : 26 - 14)
                    .padding(.bottom, L17Metric.tight)
                    .accessibilityAddTraits(.isHeader)
            case .paragraph(let copy):
                L17Text(copy, style: .body)
                    .lineSpacing(L17Metric.tight)
                    .padding(.bottom, 14)
            case .bullets(let items):
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .firstTextBaseline, spacing: L17Metric.stack) {
                            Text(verbatim: "•")
                                .font(.chein(.body, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .accessibilityHidden(true)
                            L17Text(item, style: .body)
                                .lineSpacing(L17Metric.tight)
                        }
                        // `.r2a-doc` 17/1.65 = 28 pt lines: 8 pt leading between the lines of a point, its half above and
                        // below a point, then `li{margin:0 0 8px}`: 36 pt from point to point.
                        .padding(.vertical, L17Metric.tight / 2)
                    }
                }
                .padding(.bottom, 14)
            case .link(let copy, let page):
                Button(action: { session.go(page) }) {
                    Text(copy.text(lang))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .padding(.bottom, 14)
            }
        }
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(doc.title.text(lang))"
    }

    /// The article's own link: the guide-article page the app's link router opens as info-detail
    /// (`NativeSessionLinkPage`), by the live article's server id. nil in previews and for a non-server id.
    private var shareLink: String? {
        guard provider != nil, let path = Self.sharePath(docID: session.docID) else { return nil }
        return CheinShareLink.link(path)
    }

    /// The article page's path by its server id, from either form the page gets: `12` (a link) or `info-12` (the list
    /// and 其他文章). A sample id (`d1`) has none.
    nonisolated static func sharePath(docID: String) -> String? {
        let raw = docID.hasPrefix("info-") ? String(docID.dropFirst("info-".count)) : docID
        guard let id = Int(raw), id > 0, String(id) == raw else { return nil }
        return "subpackageA/pages/infomationdetail/infomationdetail?id=\(id)"
    }
}

/// The article's scroll offset, for the bar title that fades in once the heading has scrolled under the bar.
private enum L17InfoScrollKey {
    static let space = "l17-info-scroll"
}
