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

    private func loadGames() async {
        guard let provider else { return }
        gamesPhase = "loading"
        let result = await provider.l17GuideGames()
        switch result {
        case .loaded(let rows):
            let mapped: [L17Game] = rows.prefix(6).map { L17Live.game($0, samples: L17Data.sampleGuideTemplates + L17Data.sampleShelfGames) }
            liveGames = mapped
            L17LiveCache.guideTemplates = mapped
            gamesPhase = mapped.isEmpty ? "empty" : "normal"
        case .empty:
            liveGames = []
            gamesPhase = "empty"
        case .failed:
            gamesPhase = "error"
        case .loading:
            break
        }
    }

    private func loadDocs() async {
        guard let provider else { return }
        docsPhase = "loading"
        let result = await provider.l17GuideDocs()
        switch result {
        case .loaded(let rows):
            let mapped: [L17Doc] = rows.map { L17Live.doc($0) }
            liveDocs = mapped
            L17LiveCache.docs = mapped
            docsPhase = mapped.isEmpty ? "empty" : "normal"
        case .empty:
            liveDocs = []
            docsPhase = "empty"
        case .failed:
            docsPhase = "error"
        case .loading:
            break
        }
    }

    var body: some View {
        L17Screen(title: L17Copy("城瘾玩法", "Chein games"), showsBack: true) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(spacing: L17Metric.stack) {
                    mode(L17Copy("城市定向", "City Orienteering"), "flag", index: 0) { session.go("home") }
                    mode(L17Copy("自由探索", "Free Explore"), "point.topleft.down.to.point.bottomright.curvepath", index: 1) { session.go("home") }
                    mode(L17Copy("漫游", "Roam"), "location.north.line", index: 2) { session.go("roam") }
                }
                .padding(.horizontal, L17Metric.inset)
                L17InfoHeading(title: L17Copy("现成玩法", "Ready-made gameplay"))
                templates
                L17InfoHeading(title: L17Copy("玩法文档", "Gameplay doc"))
                docs
            }
            .padding(.bottom, L17Metric.section + L17Metric.tight)
            .animation(reduceMotion ? nil : CheinMotion.push, value: session.pageState)
            .animation(reduceMotion ? nil : CheinMotion.push, value: gamesPhase)
            .animation(reduceMotion ? nil : CheinMotion.push, value: docsPhase)
        }
        .task {
            await loadGames()
            await loadDocs()
        }
    }

    private func mode(_ title: CheinCopy, _ symbol: String, index: Int, action: @escaping () -> Void) -> some View {
        HStack(spacing: L17Metric.stack) {
            L17Icon(name: symbol)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
                .overlay(Circle().strokeBorder(CheinColor.secondaryFill))
            L17Text(title, style: .body, weight: .bold)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: action) {
                L17ProjPill(title: L17Copy("去看看", "Take a look"), kind: .primary)
                    .frame(minWidth: CheinSpace.rowHeight + L17Metric.block + L17Metric.tight)
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("去看看\(title.zh)", "Take a look at \(title.en)").text(lang)))
        }
        .padding(.vertical, L17Metric.stack)
        .padding(.horizontal, L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.secondaryFill))
        .l17ProjRise(index)
    }

    @ViewBuilder
    private var templates: some View {
        switch templatesState {
        case "loading":
            L17ProjListBones()
                .transition(.opacity)
        case "error":
            L17ProjStateBox.failure(
                L17Copy("现成玩法加载失败", "Couldn’t load ready-made gameplay"),
                detail: L17Copy("网络异常，请重试", "Network error. Please try again"),
                retry: L17Copy("重新加载", "Reload"),
                primary: false
            ) {
                if provider != nil { Task { await loadGames() } } else { session.pageState = "normal" }
            }
            .padding(.vertical, -L17Metric.block)
        case "empty":
            L17ProjStateBox(
                symbol: "sparkles",
                title: L17Copy("还没有上架的现成玩法", "No ready-made game modes listed yet"),
                actionTitle: L17Copy("去发布广场", "Post to the Plaza"),
                primary: false
            ) { session.go("template") }
            .padding(.vertical, -L17Metric.block)
        default:
            VStack(spacing: L17Metric.stack) {
                ForEach(Array(games.enumerated()), id: \.element.id) { index, game in
                    // projects.js TPLS: push template-detail { id } (开始 adds start: 1).
                    L17InfoTemplateCard(game: game) {
                        L17TplHandoff.gameID = game.id
                        session.go("template-detail")
                    } start: {
                        L17TplHandoff.gameID = game.id
                        session.go("template-detail")
                    }
                    .l17ProjRise(index + 3)
                }
                Button(action: { session.go("template") }) {
                    HStack(spacing: CheinRadius.xs / 2) {
                        L17Text(L17Copy("更多玩法", "More games"), style: .footnote, color: CheinColor.textTertiary)
                        L17Icon(name: "arrow.right", style: .caption, color: CheinColor.textTertiary)
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, L17Metric.inset)
        }
    }

    @ViewBuilder
    private var docs: some View {
        switch docsState {
        case "loading":
            VStack(spacing: L17Metric.tight) {
                L17ProjBone(height: CheinSpace.fieldHeight - L17Metric.tight)
                L17ProjBone(height: CheinSpace.fieldHeight - L17Metric.tight)
            }
            .padding(.horizontal, L17Metric.inset)
        case "error":
            L17ProjStateBox.failure(
                L17Copy("玩法文档加载失败", "Couldn’t load gameplay doc"),
                detail: L17Copy("网络异常，请重试", "Network error. Please try again"),
                retry: L17Copy("重试", "Retry"),
                primary: false
            ) {
                if provider != nil { Task { await loadDocs() } } else { session.pageState = "normal" }
            }
            .padding(.vertical, -L17Metric.block)
        case "empty":
            L17ProjStateBox(symbol: "doc.text", title: L17Copy("暂无玩法说明", "No game instructions yet"))
                .padding(.vertical, -L17Metric.block)
        default:
            L17InfoDocGroup(docs: docList, riseFrom: 6) { open($0) }
                .padding(.horizontal, L17Metric.inset)
        }
    }

    private func open(_ doc: L17Doc) {
        L17Handoff.docID = doc.id
        session.go("info-detail", params: ["id": doc.id])
    }
}

/// `.topic-template-ig-h`: 20 pt bold, 28 above, 12 below.
struct L17InfoHeading: View {
    let title: CheinCopy

    var body: some View {
        L17Text(title, style: .title3, weight: .bold)
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.block + L17Metric.tight / 2)
            .padding(.bottom, L17Metric.stack)
    }
}

/// `.topic-template-ig-tpl`: the whole card opens the game; 开始 is its own white pill.
struct L17InfoTemplateCard: View {
    let game: L17Game
    let open: () -> Void
    let start: () -> Void

    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: open) {
            HStack(alignment: .top, spacing: L17Metric.stack) {
                L17Mark(symbol: game.symbol, picture: game.cover)
                    .frame(width: L17Metric.cover, height: L17Metric.cover)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    L17Text(game.title, style: .body, weight: .semibold)
                    L17Text(game.short, style: .footnote, color: CheinColor.textSecondary)
                    Spacer(minLength: L17Metric.tight)
                    HStack(alignment: .center, spacing: L17Metric.tight) {
                        L17Text(
                            game.uses > 0 ? L17Copy("已玩 \(game.uses) 次", "Played \(game.uses) times") : L17Copy("", ""),
                            style: .caption,
                            color: CheinColor.textTertiary
                        )
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Button(action: start) {
                            L17ProjPill(title: L17Copy("开始", "Start"), kind: .primary)
                                .frame(minWidth: CheinSpace.rowHeight + L17Metric.stack)
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("开始\(game.title.zh)", "Start \(game.title.en)").text(lang)))
                    }
                }
                .frame(minHeight: L17Metric.cover, alignment: .top)
            }
            .padding(L17Metric.stack)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
            .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.secondaryFill))
            .contentShape(CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L17ProjCardPress())
        .modifier(L17ProjLift(actions: [
            L17ProjAction(id: "open", title: L17Copy("查看玩法", "View game"), symbol: "eye", run: open),
            L17ProjAction(id: "start", title: L17Copy("开始", "Start"), symbol: "play", run: start)
        ]))
    }
}

/// `ui.group` of documents: title, grey summary, chevron, hairlines between rows.
struct L17InfoDocGroup: View {
    let docs: [L17Doc]
    var riseFrom: Int = 0
    let open: (L17Doc) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(docs.enumerated()), id: \.element.id) { index, doc in
                if index > 0 { Divider().padding(.leading, L17Metric.inset) }
                Button(action: { open(doc) }) {
                    HStack(spacing: L17Metric.stack) {
                        VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                            L17Text(doc.title, style: .body, weight: .medium)
                            L17Text(doc.summary, style: .footnote, color: CheinColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.vertical, L17Metric.stack)
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .l17ProjRise(riseFrom)
    }
}

// MARK: - info-detail

struct L17InfoDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Live read (`L17TopicsData.l17GuideDocs`, the same `informationList` the old detail used): phase of the page.
    @State private var livePhase = "loading"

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

    private func load() async {
        guard let provider else { return }
        if L17LiveCache.docs == nil {
            livePhase = "loading"
            switch await provider.l17GuideDocs() {
            case .loaded(let rows):
                L17LiveCache.docs = rows.map { L17Live.doc($0) }
            case .empty:
                L17LiveCache.docs = []
            case .failed:
                livePhase = "error"
                return
            case .loading:
                return
            }
        }
        let docs: [L17Doc] = L17LiveCache.docs ?? []
        if session.docID.isEmpty {
            livePhase = "missing-param"
        } else {
            livePhase = docs.contains(where: { $0.id == docID }) ? "normal" : "unavailable"
        }
    }

    var body: some View {
        L17Screen(title: L17Copy("玩法详情", "Gameplay details"), trailing: {
            L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享", "Share")) {
                session.show(.share(shareText))
            }
        }) {
            Group {
                switch phase {
                case "loading":
                    loading
                case "missing-param":
                    L17ProjStateBox(
                        symbol: "info.circle",
                        title: L17Copy("链接已失效", "Link has expired"),
                        actionTitle: L17Copy("返回", "Back"),
                        primary: false,
                        bordered: false
                    ) { dismiss() }
                    .padding(.top, CheinSpace.rowHeight * 2)
                case "unavailable":
                    L17ProjStateBox(
                        symbol: "doc.text",
                        title: L17Copy("这篇玩法说明暂时没有内容", "This game guide has no content yet"),
                        actionTitle: L17Copy("返回玩法列表", "Back to game modes"),
                        primary: false,
                        bordered: false
                    ) { session.go("info-guide") }
                    .padding(.top, CheinSpace.rowHeight * 2)
                case "error":
                    L17ProjStateBox.failure(L17Copy("玩法说明加载失败", "Couldn't load this game guide")) {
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
            .padding(.bottom, L17Metric.section + L17Metric.tight)
        }
        .task { await load() }
    }

    private var loading: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17ProjBone(height: L17Metric.block + L17Metric.tight / 2, fraction: 0.7)
            L17ProjBone(height: CheinRadius.m - CheinRadius.xs / 4, fraction: 0.4)
            L17ProjBone(height: CheinRadius.m)
            L17ProjBone(height: CheinRadius.m)
            L17ProjBone(height: CheinRadius.m, fraction: 0.85)
            L17ProjBone(height: CheinSpace.rowHeight * 2 + CheinRadius.m)
        }
        .padding(.horizontal, L17Metric.inset)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17Text(doc.title, style: .title3, weight: .bold)
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, CheinRadius.xs / 2)
            HStack(alignment: .center) {
                L17Text(doc.time, style: .footnote, color: CheinColor.textTertiary)
                    .monospacedDigit()
                Spacer(minLength: L17Metric.tight)
                Button(action: { session.show(.share(shareText)) }) {
                    L17ProjPill(title: L17Copy("分享", "Share"), kind: .secondary)
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.tight)
            .padding(.bottom, L17Metric.stack)
            .overlay(alignment: .bottom) {
                Divider().padding(.horizontal, L17Metric.inset)
            }
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                ForEach(Array(doc.blocks.enumerated()), id: \.offset) { index, block in
                    blockView(block, index: index)
                        .l17ProjRise(index)
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.stack)
            .padding(.bottom, L17Metric.block)
            L17Text(L17Copy("更多玩法说明", "More game instructions"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.horizontal, L17Metric.inset + L17Metric.tight / 2)
                .padding(.top, L17Metric.section)
                .padding(.bottom, L17Metric.stack)
            L17InfoDocGroup(docs: L17Data.docs.filter { $0.id != doc.id }, riseFrom: doc.blocks.count) { other in
                // proto `push: 'info-detail', params: { id }`: a new page on the stack, this one stays put for swipe-back.
                L17Handoff.docID = other.id
                session.go("info-detail", params: ["id": other.id])
            }
            .padding(.horizontal, L17Metric.inset)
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
                // proto `<p>…领取 <a>城市印记</a>。</p>`: one sentence, the link inline, the full stop after it.
                (Text(copy.text(lang)).foregroundStyle(CheinColor.textSecondary)
                    + Text(lang == .en ? " " : "")
                    + Text(link.text(lang)).fontWeight(.semibold).underline().foregroundStyle(CheinColor.textPrimary)
                    + Text(lang == .en ? "." : "。").foregroundStyle(CheinColor.textSecondary))
                    .font(.chein(.body))
                    .lineSpacing(L17Metric.tight)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityHint(Text(L17Copy("打开\(link.zh)", "Opens \(link.en)").text(lang)))
        } else {
            switch block {
            case .heading(let copy):
                L17Text(copy, style: .body, weight: .semibold)
                    .padding(.top, L17Metric.tight)
                    .accessibilityAddTraits(.isHeader)
            case .paragraph(let copy):
                L17Text(copy, style: .body, color: CheinColor.textSecondary)
                    .lineSpacing(L17Metric.tight)
            case .bullets(let items):
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .firstTextBaseline, spacing: L17Metric.tight) {
                            Circle()
                                .fill(CheinColor.textSecondary)
                                .frame(width: CheinRadius.xs / 2 + CheinRadius.xs / 4, height: CheinRadius.xs / 2 + CheinRadius.xs / 4)
                                .alignmentGuide(.firstTextBaseline) { dimension in dimension[.bottom] + CheinRadius.xs / 2 }
                            L17Text(item, style: .body, color: CheinColor.textSecondary)
                                .lineSpacing(L17Metric.tight)
                        }
                        .padding(.leading, L17Metric.tight)
                    }
                }
            case .link(let copy, let page):
                Button(action: { session.go(page) }) {
                    Text(copy.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .underline()
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
        }
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(doc.title.text(lang))"
    }
}
