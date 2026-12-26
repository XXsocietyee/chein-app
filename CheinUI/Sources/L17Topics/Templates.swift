import SwiftUI
import CheinDesign
import CheinRoute

struct L17TemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var reading = L17Reading.shared
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var tab = 0
    @State private var heartTick = 0
    @State private var gameID: String
    /// Live read (`L17TopicsData.l17Game`: the library's `api/template/info`, or `myinfo` for my own): loading / normal / error.
    @State private var livePhase = "loading"
    /// My own template's read was refused (taken down, not approved, in review): the row's facts stay on the page and
    /// 复制为新模板 is not offered.
    @State private var ownRefused = false
    /// 复制为新模板 is on its way: one tap is one copy.
    @State private var copying = false
    /// 下架 / 上架 / 删除 of my own template is on its way: no second one.
    @State private var ownWriting = false
    /// 举报 of a live library template: the app's report sheet (`L17TemplateReport`).
    @State private var reportPage: L17TemplateReportPage?

    init(session: Binding<L17Session>) {
        _session = session
        let resolved = L17Live.gameID(params: session.wrappedValue.params, handoff: L17TplHandoff.gameID, samplesAllowed: L17Data.showsSamples)
        _gameID = State(initialValue: resolved ?? "")
        // proto `params.tab === 'capabilities'` opens 能力.
        _tab = State(initialValue: session.wrappedValue.params["tab"] == "capabilities" ? 1 : 0)
    }

    /// Server id of the game on screen: a live id (`live-12`, `live-template-12`) or a curated shelf game the server listed.
    private var serverID: Int? { L17Live.serverID(gameID) ?? L17LiveCache.gameServerIDs[gameID] }

    private var liveMode: Bool {
        L17Live.isLive && serverID != nil && Self.readsLive(pageState: session.pageState)
    }

    /// One of my own templates (member-template id), only when a 我的模板 row put it in `projectRefs`. An id that arrives
    /// by link has no entry and stays a library read.
    private var ownTemplateID: Int? { ownRef?.kind == "template" ? ownRef?.id : nil }

    private var phase: String {
        if L17Live.isLive && gameID.isEmpty { return "missing-param" }
        // Live with a prototype id the server never listed: no sample game drawn as real content.
        if L17Live.isLive && serverID == nil && ["normal", "mine", "signed-out"].contains(session.pageState) { return "missing-param" }
        guard liveMode else { return session.pageState }
        return livePhase == "normal" ? session.pageState : livePhase
    }

    /// The my-project template behind this page (owner writes), if it is one.
    private var ownRef: (kind: String, id: Int)? { L17LiveCache.projectRefs[gameID] }

    /// The read behind a live page. Library templates and own templates have separate numbers: my own one (`own`, the
    /// member-template id) only from `projectRefs`, otherwise the library id of the lane or the shelf.
    nonisolated static func liveRead(gameID: String, ownRef: (kind: String, id: Int)?, shelfID: Int?) -> (id: Int, own: Bool)? {
        if let ownRef, ownRef.kind == "template", ownRef.id > 0 { return (ownRef.id, true) }
        guard let id = L17Live.serverID(gameID) ?? shelfID, id > 0 else { return nil }
        return (id, false)
    }

    /// Reads the page's template and keeps it under its own lane id (`live-12` and `live-template-12` stay two entries).
    static func read(gameID: String, ownRef: (kind: String, id: Int)?, shelfID: Int?,
                     provider: L17TopicsData) async -> CheinLoad<L17LiveGame>? {
        guard let target = liveRead(gameID: gameID, ownRef: ownRef, shelfID: shelfID) else { return nil }
        let answer: CheinLoad<L17LiveGame> = await provider.l17Game(id: target.id, own: target.own)
        if case .loaded(let value) = answer {
            let samples: [L17Game] = target.own ? [] : L17Data.sampleShelfGames + L17Data.sampleGuideTemplates
            L17LiveCache.games[gameID] = L17Live.game(value, samples: samples, id: gameID)
            // The sections of this read only: my own template's from `myinfo`, never the library one with its number.
            L17LiveCache.gameDetails[gameID] = L17Live.detail(value)
            L17LiveCache.gameSeeds.remove(gameID)
        }
        return answer
    }

    /// False only when the read failed (`.failed`): a refused template (`.empty`) or a cancelled read is no failed refresh.
    @discardableResult
    private func loadLive() async -> Bool {
        guard liveMode, let provider = L17Live.provider else {
            // 已下架 / 未通过 is drawn from its 我的模板 row: that stays on screen while 重新上架 brings the read.
            if ownTemplateID != nil, L17LiveCache.games[gameID] != nil { livePhase = "normal" }
            return true
        }
        if L17LiveCache.games[gameID] == nil { livePhase = "loading" }
        let own: Bool = ownTemplateID != nil
        guard let answer = await Self.read(gameID: gameID, ownRef: ownRef, shelfID: L17LiveCache.gameServerIDs[gameID],
                                           provider: provider) else { return true }
        switch answer {
        case .loaded:
            ownRefused = false
            livePhase = "normal"
            return true
        case .empty, .failed:
            livePhase = Self.failedPhase(answer, own: own, cached: L17LiveCache.games[gameID] != nil,
                                         rowOnly: L17LiveCache.gameSeeds.contains(gameID))
            // My own template refused to its author (taken down, not approved, in review): the row's facts stay.
            if own, case .empty = answer { ownRefused = true }
            if case .failed = answer { return false }
            return true
        case .loading:
            return true
        }
    }

    /// The page after a read that brought nothing. My own template: a refusal (`.empty`) keeps the row's facts; a failed
    /// read with nothing but the row is 加载失败 with 重试, one with an earlier read keeps it. A library template: nothing
    /// there is a dead link, a failed read keeps an earlier one or is the error state.
    nonisolated static func failedPhase(_ answer: CheinLoad<L17LiveGame>, own: Bool, cached: Bool, rowOnly: Bool) -> String {
        let refused: Bool
        if case .empty = answer { refused = true } else { refused = false }
        if own {
            if refused { return cached ? "normal" : "missing-param" }
            return cached && !rowOnly ? "normal" : "error"
        }
        if refused { return "missing-param" }
        return cached ? "normal" : "error"
    }

    /// The page reads itself in these states (a live page with a server id).
    nonisolated static func readsLive(pageState: String) -> Bool {
        ["normal", "mine", "signed-out"].contains(pageState)
    }

    /// 复制为新模板 of my own template: the copy Core makes (not an adoption); on success the editor on the new draft.
    private func copyOwn() {
        guard !ownBusy, let id = ownTemplateID, let provider = L17Live.provider else { return }
        copying = true
        Task {
            let result: L17TemplateCopyResult = await provider.l17CopyTemplate(id: id)
            copying = false
            if case .copied(let newID) = result {
                let laneID: String = "live-template-\(newID)"
                L17LiveCache.projectRefs[laneID] = ("template", newID)
                L17LiveCache.projects["template"] = nil
                L17TplHandoff.gameID = laneID
                session.go("template-editor", params: ["id": laneID, "scope": "my"])
            } else if let text = Self.copyFailure(result) {
                session.report(text)
            }
        }
    }

    /// The page's line for a copy that made nothing, or may have made one. No server sentence is shown.
    nonisolated static func copyFailure(_ result: L17TemplateCopyResult) -> CheinCopy? {
        switch result {
        case .copied: return nil
        case .sourceUnavailable: return CheinCopy(zh: "复制失败，请重试", en: "Couldn't copy. Please try again")
        case .rejected: return CheinCopy(zh: "这个模板暂时不能复制", en: "This template can't be copied right now")
        case .unconfirmed: return CheinCopy(zh: "结果未确认，请到我的项目查看", en: "Not confirmed yet. Check My projects")
        }
    }

    private func ownWrite(_ action: L17LiveProjectAction, done: CheinCopy, then: @escaping () -> Void) {
        guard !ownBusy, let provider = L17Live.provider else { return }
        ownWriting = true
        Task {
            defer { ownWriting = false }
            let result: L17LiveWriteResult = await provider.l17ProjectAction(action)
            L17LiveCache.projects["template"] = nil
            // Not a server "done": my list read again decides done, refused (the server's sentence on a Chinese page
            // only) or not confirmed, as on 我的项目 (`L17ProjWrite`).
            var reread: L17ProjWrite.Reread = .arrived
            if case .done = result {} else {
                let rows: [L17LiveProject]? = L17ProjWrite.reread(await provider.l17MyProjects(kind: "template"))
                reread = L17ProjWrite.check(rows, prefix: Self.rereadPrefix(action), laneID: "live-template-\(ownRef?.id ?? 0)")
            }
            session.report(L17ProjWrite.verdict(result, reread: reread, done: done))
            if reread == .arrived { then() }
        }
    }

    /// The `L17ProjWrite` prefix whose re-read shows that `action` arrived.
    nonisolated static func rereadPrefix(_ action: L17LiveProjectAction) -> String {
        switch action {
        case .setTemplateLibrary(_, let published): return published ? "live-on-" : "confirm-off-"
        default: return "confirm-delete-template-"
        }
    }

    /// Live 下架 / 重新上架 / 删除 of my own template only while the app's project writer is on (else nothing is sent).
    private var ownWritesOffered: Bool { !L17Live.isLive || L17Live.projectWrites }

    private var effectiveSize: DynamicTypeSize { max(typeSize, reading.size) }
    private var game: L17Game { L17Data.game(gameID) }
    /// Live: only what the template read sent (`L17Live.detail`); the title-based generator is for the sample pages.
    private var detail: L17GameDetail {
        guard L17Live.isLive else { return L17Data.detail(of: game) }
        return L17LiveCache.gameDetails[gameID] ?? L17Live.detail(L17LiveGame(id: 0, title: "", summary: "", minutes: 0, players: "", difficulty: "", uses: 0))
    }
    /// Live intro is the server summary. The sample generator invents player count and a stock paragraph.
    private var introText: CheinCopy { L17Live.isLive ? game.short : detail.description }
    private var detailStats: [(value: String, labelZH: String, labelEN: String)] {
        L17Live.stats(uses: game.uses, minutes: game.minutes, rating: L17Live.isLive ? game.rating : detail.rating, live: L17Live.isLive)
    }
    /// Live, only one of my own templates (a 我的模板 row) is drawn as mine; a stranger's id by link never is.
    private var mine: Bool {
        guard ["mine", "off-shelf", "rejected"].contains(session.pageState) else { return false }
        return !L17Live.isLive || ownTemplateID != nil
    }
    /// The prototype's signed-out state, or a live read while the provider reports no account
    /// (the page stays readable; apply / save / report ask to log in, like template.js `signed-out`).
    private var signedOut: Bool {
        if session.pageState == "signed-out" { return true }
        guard liveMode, session.pageState == "normal", let provider = L17Live.provider else { return false }
        return !provider.l17SignedIn
    }
    private var saved: Bool { session.favorited.contains(game.id) }

    var body: some View {
        Group {
            switch phase {
            case "loading":
                L17TplPage(title: L17Copy("玩法", "Game")) { _ in
                    L17TplSkeleton()
                }
            case "error":
                L17TplPage(title: L17Copy("玩法", "Game")) { _ in
                    L17TplStateBlock(
                        symbol: "wifi.slash",
                        title: L17Copy("玩法没能打开", "Couldn’t open this game"),
                        detail: L17Copy("检查网络后重试", "Check your connection and try again"),
                        actionTitle: L17Copy("重试", "Try again")
                    ) {
                        if liveMode { Task { await loadLive() } } else { session.pageState = "normal" }
                    }
                }
            case "missing-param":
                L17TplPage(title: L17Copy("玩法", "Game")) { _ in
                    L17TplStateBlock(
                        symbol: "link",
                        title: L17Copy("链接已失效", "This link no longer works"),
                        actionTitle: L17Copy("去模板货架", "Browse templates")
                    ) { session.go("template-shelf") }
                }
            default:
                content
            }
        }
        .onChange(of: session.menuTick) { _, _ in
            // 分享玩法 opens the share sheet: while its menu is still closing that sheet is dropped (QA-386, QA-575).
            guard session.menuPick == "tpl-share" else { return handleMenu() }
            Task { @MainActor in
                await CheinSystemPopupGate.closed()
                handleMenu()
            }
        }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
        // Again whenever the state changes: a page opened 已下架 reads itself once 重新上架 made it mine.
        .task(id: session.pageState) { await loadLive() }
        // A failed pull keeps the template and says so; the error page speaks for itself.
        .refreshable {
            if !(await loadLive()), !Task.isCancelled, livePhase == "normal" { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
        }
        .onAppear {
            // Review state: the page with its report sheet up.
            guard session.pageState == "report" else { return }
            session.pageState = "normal"
            session.present(.report)
        }
        .sheet(item: $reportPage) { $0.page }
        .cheinHaptic(.light, trigger: heartTick)
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, effectiveSize)
    }

    /// proto zzz-r2-1219f-a.js template-detail: stamp hero, status line, three stats, 详情 / 能力 strip, the panes,
    /// and the share + 应用 dock.
    private var content: some View {
        L17TplPage(title: game.title, hasTrailing: hasNavRight, trailing: { navRight }) { _ in
            L17TplStampHero(
                symbol: game.symbol,
                picture: game.cover,
                seal: L17TplSeal.glyph(game.title),
                kicker: kicker,
                title: game.title,
                onCover: {
                    L17TplHandoff.viewerPicture = game.cover
                    session.present(.viewer(L17TplCaption.pack(game.title)))
                }
            ) {
                heroMeta
            }
            .padding(.top, CheinRadius.xs)
            statusLine
            if !L17LiveCache.gameSeeds.contains(gameID) {
                // A page drawn only from its 我的模板 row has no read numbers to show.
                L17TplStats(items: stats)
                    .padding(.top, 26)
            }
            if showsCapabilities {
                L17TplSegment(titles: [L17Copy("详情", "Details"), L17Copy("能力", "Capabilities")], selection: $tab)
                    .padding(.top, 30)
            }
            Group {
                if tab == 0 || !showsCapabilities { details } else { capabilities }
            }
            .id(tab)
            .transition(.opacity)
            Color.clear.frame(height: CheinSpace.titleToContent)
        } dock: {
            L17TplDock(mine ? L17Copy("继续编辑", "Keep editing") : L17Copy("应用", "Use"), action: apply) {
                if showsShare {
                    L17TplDockShare(label: L17Copy("分享玩法", "Share game"),
                                    share: CheinData.samplesAllowed ? nil : L17Share(text: shareLine(game.title), link: shareLink)) {
                        session.present(.share(shareLine(game.title), link: shareLink))
                    }
                }
            }
        }
    }

    private var publisher: CheinCopy {
        mine ? L17Copy("我的作品", "My work") : L17Copy("城瘾", "Chein")
    }

    /// `pub · 官方` (an own template has no 官方 badge).
    private var kicker: CheinCopy {
        mine ? publisher : L17Copy("\(publisher.zh) · 官方", "\(publisher.en) · Official")
    }

    /// The library template 应用 adopts: its library id in the live app (the editor has the server copy it into a draft
    /// of mine), the shelf id in previews. Never one of my own templates: their numbers are member-template ids.
    private var sourceParam: String? {
        Self.sourceParam(live: L17Live.isLive, serverID: serverID, gameID: game.id, own: ownTemplateID != nil)
    }

    /// The template's own link: the page the app's link router opens as template-detail
    /// (`pages/templatedetail/templatedetail?id=`, `NativeContentTarget.template`), by its library id. Live library
    /// templates only: my own ones (member-template ids) have no public page.
    private var shareLink: String? {
        guard L17Live.isLive, let id = sourceParam else { return nil }
        return CheinShareLink.link("pages/templatedetail/templatedetail?id=\(id)")
    }

    /// Release: 分享玩法 (dock and menu row) only with the template's own link; previews keep the approved share.
    private var showsShare: Bool { CheinData.samplesAllowed || shareLink != nil }

    /// Live 举报 (mini-program templatedetail.js): a library template, with the app's report sheet behind it.
    private var reportOffered: Bool {
        L17TemplateReport.offered(live: L17Live.isLive, libraryID: sourceParam, mine: mine || ownTemplateID != nil,
                                  hasProvider: L17TemplateReport.provider != nil)
    }

    /// Something stands in the bar: 管理 on my own template, the preview heart, or ⋯ while it has a share or 举报 row.
    private var hasNavRight: Bool { mine || !L17Live.isLive || showsShare || reportOffered }

    nonisolated static func sourceParam(live: Bool, serverID: Int?, gameID: String, own: Bool) -> String? {
        guard live else { return gameID.isEmpty ? nil : gameID }
        guard !own, let serverID, serverID > 0 else { return nil }
        return String(serverID)
    }

    private func apply() {
        if signedOut {
            session.go("login")
        } else if mine {
            L17TplHandoff.gameID = game.id
            // template.js: 继续编辑 → { id, scope: 'my' }; 应用 → { from: id }.
            session.go("template-editor", params: ["id": game.id, "scope": "my"])
        } else if let from = sourceParam {
            L17TplHandoff.gameID = game.id
            session.go("template-editor", params: ["from": from])
        }
    }

    // MARK: hero meta + stats

    /// The live score (or the sample one); the review count is sample-only.
    private var rating: String? {
        let value = L17Live.isLive ? game.rating : detail.rating
        guard let value, !value.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return value
    }

    private var heroMetaLayout: AnyLayout {
        effectiveSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 10))
    }

    /// `stars · 4.6 · 142 条来自真实玩家`; a tap opens the reviews sheet (sample only).
    @ViewBuilder
    private var heroMeta: some View {
        if let rating {
            let line = L17Live.isLive
                ? L17Copy(rating, rating)
                : L17Copy("\(rating) · \(detail.comments) 条来自真实玩家", "\(rating) · \(detail.comments) reviews from players")
            Button(action: { if !L17Live.isLive { session.present(.reviews(game.id)) } }) {
                // Largest text: the stars over the score, never a column of single characters beside them.
                heroMetaLayout {
                    L17TplStars(rating: Double(rating) ?? 0)
                    Text(line.text(lang))
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(CheinPaper.ink2)
                        .multilineTextAlignment(.leading)
                }
                // proto .r2-hero-meta{margin-top:14px}: the line keeps its own height; the hit area reaches past it.
                .padding(.vertical, L17TplHit.outset)
                .contentShape(Rectangle())
                .padding(.vertical, -L17TplHit.outset)
            }
            .buttonStyle(L17PressStyle())
            .disabled(L17Live.isLive)
            .padding(.top, 14)
            .accessibilityLabel(Text(L17Copy("评分 \(rating)", "Rated \(rating)").text(lang)))
        }
    }

    /// 采用次数 / 评分 / 预计时长; the minutes carry the unit beside the figure.
    private var stats: [L17TplStat] {
        detailStats.map { row in
            if row.value.hasSuffix(" 分钟") {
                let figure = String(row.value.dropLast(3))
                return L17TplStat(value: figure, unit: L17Copy("分钟", "min"), label: L17Copy(row.labelZH, row.labelEN))
            }
            return L17TplStat(value: row.value, label: L17Copy(row.labelZH, row.labelEN))
        }
    }

    // MARK: status line (mine / off-shelf / rejected / signed-out)

    @ViewBuilder
    private var statusLine: some View {
        if mine, session.pageState == "off-shelf" {
            L17TplStatusLine(tint: CheinColor.warning, word: L17Copy("已下架", "Off the shelf"), link: L17Copy("重新上架", "Relist"), action: relist)
                .disabled(ownBusy)
        } else if mine, session.pageState == "rejected" {
            // Live: the row knows only that review didn't pass; the sample's reason is not drawn as a real one.
            L17TplStatusLine(tint: CheinPaper.coral, diamond: true, word: L17Live.isLive ? L17Copy("未通过", "Not approved") : L17Copy("未通过 · 封面含第三方商标", "Not approved · cover has a trademark"), link: L17Copy("去修改", "Edit it")) {
                L17TplHandoff.gameID = game.id
                session.go("template-editor", params: ["id": game.id, "scope": "my"])
            }
        } else if mine {
            // Drawn from the row only (no read answer): no listing or count is claimed.
            L17TplStatusLine(tint: CheinColor.success, word: L17LiveCache.gameSeeds.contains(gameID) ? L17Copy("我的作品", "My work") : L17Copy("已上架 · \(game.uses) 次采用", "Live · \(game.uses) adoptions"), link: L17Copy("我的模板", "My templates")) {
                session.go("my-projects", params: ["tab": "template"], state: "templates")
            }
        } else if signedOut {
            L17TplStatusLine(tint: CheinPaper.ink3, word: L17Copy("未登录", "Signed out"), link: L17Copy("登录", "Sign in")) {
                session.go("login")
            }
        }
    }

    // MARK: 详情

    /// Difficulty, players and the supplies, as one chip row (proto 所需物料).
    private var supplies: [CheinCopy] {
        var items: [CheinCopy] = []
        if !game.difficulty.zh.isEmpty { items.append(L17Copy("难度 \(game.difficulty.zh)", "Difficulty \(game.difficulty.en)")) }
        if !game.people.zh.isEmpty { items.append(game.people) }
        return items + detail.materials
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            if session.pageState == "rejected", !L17Live.isLive {
                L17Banner(symbol: "exclamationmark.triangle", text: L17Copy("审核反馈：封面图包含第三方商标，请替换后重新提交", "Review note: the cover includes a third-party logo. Replace it and submit again"), tone: CheinColor.destructive)
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, CheinSpace.titleToContent)
            }
            Text(introText.text(lang))
                .font(.chein(.body))
                .lineSpacing(9)
                .foregroundStyle(CheinPaper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, CheinSpace.titleToContent)
            if !detail.rules.isEmpty {
                L17TplSection(L17Copy("规则", "How it works"))
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(detail.rules.enumerated()), id: \.offset) { index, rule in
                        HStack(alignment: .top, spacing: CheinRadius.s) {
                            Text(numeral(index))
                                .font(.cheinSerif(14, relativeTo: .footnote))
                                .foregroundStyle(CheinPaper.onSeal)
                                .frame(minWidth: 26, minHeight: 26)
                                .background(CheinPaper.seal, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .rotationEffect(.degrees(-3))
                                .accessibilityHidden(true)
                            Text(rule.text(lang))
                                .font(.chein(.body))
                                .lineSpacing(4)
                                .foregroundStyle(CheinPaper.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 10)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, L17Metric.inset)
            }
            if !verifyRows.isEmpty {
                L17TplSection(L17Copy("怎么验证", "How it’s checked"))
                L17TplKV(rows: verifyRows)
            }
            if !detail.scenes.isEmpty {
                L17TplSection(L17Copy("适用场景", "Good for"))
                L17Flow(spacing: CheinRadius.xs) {
                    ForEach(Array(detail.scenes.enumerated()), id: \.offset) { index, scene in
                        Button(action: {
                            L17TplHandoff.shelfTag = scene.zh
                            session.go("template-shelf")
                        }) {
                            HStack(spacing: 6) {
                                L17PicIcon(symbol: index < detail.sceneIcons.count ? detail.sceneIcons[index] : "tag", picture: L17Pic.scene(scene.zh), style: .footnote)
                                    .frame(width: 18, height: 18)
                                    .accessibilityHidden(true)
                                Text(scene.text(lang))
                                    .font(.chein(.subhead, weight: .medium))
                                    .foregroundStyle(CheinPaper.ink)
                                    .l17OneLine()
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 34)
                            .background(CheinPaper.card, in: Capsule())
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L17PressStyle())
                    }
                }
                .padding(.horizontal, L17Metric.inset)
            }
            if !supplies.isEmpty {
                L17TplSection(L17Copy("所需物料", "You’ll need"))
                L17Flow(spacing: CheinRadius.xs) {
                    ForEach(Array(supplies.enumerated()), id: \.offset) { _, item in
                        Text(item.text(lang))
                            .font(.chein(.footnote, weight: .medium))
                            .foregroundStyle(CheinPaper.ink)
                            .l17OneLine()
                            .padding(.horizontal, CheinRadius.s)
                            .frame(minHeight: 30)
                            .background(CheinPaper.card, in: Capsule())
                    }
                }
                .padding(.horizontal, L17Metric.inset)
            }
            // The creator's note is the sample's; live games carry none.
            if !L17Live.isLive {
                L17TplSection(L17Copy("创作者说", "From the creator"))
                VStack(alignment: .leading, spacing: 10) {
                    Text(detail.story.text(lang))
                        .font(.chein(.body))
                        .lineSpacing(5)
                        .foregroundStyle(CheinPaper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(publisher.text(lang))
                        .font(.chein(.footnote, weight: .medium))
                        .foregroundStyle(CheinPaper.ink2)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.listRadius, style: .continuous))
                .padding(.horizontal, L17Metric.inset)
                .accessibilityElement(children: .combine)
            }
            notice
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, CheinSpace.sectionTop)
        }
    }

    private var verifyRows: [(CheinCopy, CheinCopy)] {
        var rows: [(CheinCopy, CheinCopy)] = []
        if !detail.methodName.zh.isEmpty { rows.append((L17Copy("核验方式", "Check"), detail.methodName)) }
        if let question = detail.question { rows.append((L17Copy("节点题面", "Prompt"), question)) }
        return rows
    }

    private func numeral(_ index: Int) -> String {
        let marks = ["一", "二", "三", "四", "五", "六", "七", "八"]
        return lang == .en || index >= marks.count ? "\(index + 1)" : marks[index]
    }

    private var notice: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L17Copy("关于玩法模板", "About game templates").text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
            Text((mine
                  ? L17Copy("这是你的玩法模板，可以继续编辑；玩家要在活动发布后才能玩到。", "This is your game template. You can keep editing it. Players can play it once an event is published.")
                  : L17Copy("「应用」会把这个玩法复制成你自己的玩法模板；玩家要在活动发布后才能玩到。", "“Use” copies this game into your own templates; players can play it once an event is published.")).text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: 能力

    private var capabilityRows: [(CheinCopy, CheinCopy)] {
        var rows: [(CheinCopy, CheinCopy)] = []
        if !detail.methodName.zh.isEmpty { rows.append((L17Copy("方式", "Method"), detail.methodName)) }
        rows.append((L17Copy("来源", "Source"), publisher))
        // Version history is the sample's; live games carry none.
        if !L17Live.isLive {
            rows.append((L17Copy("版本", "Version"), L17Copy("v1.3 · 更新于 12月1日 · 2 次修订", "v1.3 · Updated Dec 1 · 2 revisions")))
        }
        return rows
    }

    /// The 能力 tab is drawn only with something in it.
    private var showsCapabilities: Bool { !L17Live.isLive || !capabilityRows.isEmpty }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !capabilityRows.isEmpty {
                L17TplKV(rows: capabilityRows)
                    .padding(.top, CheinSpace.titleToContent)
            }
            // Live: no 节点预览 (it plays the sample prompt) and no 评价 (sample reviews).
            if !L17Live.isLive {
                L17TplList {
                    CheinPaperRow(L17Copy("节点预览", "Preview a stop").text(lang), subtitle: L17Copy("看玩家在这一站看到什么", "See what players see here").text(lang), action: {
                        session.present(.preview(game.id))
                    }) {
                        CheinPaperLeadIcon("eye")
                    }
                    CheinPaperRow(L17Copy("评价", "Reviews").text(lang), subtitle: "\(detail.rating) · " + L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) reviews from players").text(lang), separator: 70, action: {
                        session.present(.reviews(game.id))
                    }) {
                        CheinPaperLeadIcon("star")
                    }
                }
                .padding(.top, 14)
            }
        }
    }

    private func shareLine(_ title: CheinCopy) -> String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(title.text(lang))"
    }

    // MARK: nav

    /// 复制为新模板: previews always; live only for my own template that its read answered (not taken down, not refused,
    /// not in review) and while no copy is on its way.
    /// A write or a copy of my own template is on its way: ⋯, 重新上架 and every own-template action wait for it.
    private var ownBusy: Bool { ownWriting || copying }

    private var copyOffered: Bool {
        guard L17Live.isLive else { return true }
        return ownTemplateID != nil && session.pageState == "mine" && !ownRefused && !copying
            && !L17LiveCache.gameSeeds.contains(gameID)
    }

    @ViewBuilder
    private var navRight: some View {
        if mine {
            L17IconButton(name: "ellipsis", label: L17Copy("管理", "Manage")) {
                let rows: [L17MenuItem?] = [
                    L17MenuItem(id: "tpl-edit", title: L17Copy("继续编辑", "Continue editing")),
                    copyOffered ? L17MenuItem(id: "tpl-copy", title: L17Copy("复制为新模板", "Copy as new template")) : nil,
                    !ownWritesOffered ? nil : L17MenuItem(id: session.pageState == "off-shelf" ? "tpl-relist" : "tpl-unlist", title: session.pageState == "off-shelf" ? L17Copy("重新上架", "Relist") : L17Copy("下架", "Unpublish")),
                    showsShare ? L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")) : nil,
                    ownWritesOffered ? L17MenuItem(id: "tpl-delete", title: L17Copy("删除", "Delete"), destructive: true) : nil
                ]
                session.present(.menu(L17Menu(id: "tpl-manage", title: game.title, items: rows.compactMap { $0 })))
            }
            .cheinMenuSource()
            // 下架 / 上架 / 删除 or a copy on its way: the menu waits for its answer (one write at a time, LATE L17-3).
            .disabled(ownBusy)
        } else {
            // Live: no favourite write, template report target or per-template link in the contract, so the
            // local-only heart, 复制链接 and 举报 are hidden (分享玩法 uses the real share sheet).
            if !L17Live.isLive {
                Button(action: toggleSave) {
                    L17Icon(name: saved ? "heart.fill" : "heart", color: CheinColor.textPrimary)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: heartTick)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("收藏", "Save").text(lang)))
                .accessibilityAddTraits(saved ? .isSelected : [])
            }
            // Release: 分享玩法 with the template's own link and 举报 with the app's report sheet; neither, no ⋯.
            if showsShare {
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) { presentMore() }
                .cheinMenuSource()
            } else if reportOffered {
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) { presentMore() }
                .cheinMenuSource()
            }
        }
    }

    private func presentMore() {
        let rows: [L17MenuItem] = L17Live.isLive || !CheinData.samplesAllowed ? liveMoreRows : [
            L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game")),
            L17MenuItem(id: "tpl-link", title: L17Copy("复制链接", "Copy link")),
            L17MenuItem(id: signedOut ? "tpl-login" : "tpl-report", title: L17Copy("举报", "Report"), destructive: !signedOut)
        ]
        session.present(.menu(L17Menu(id: "tpl-more", title: nil, items: rows)))
    }

    private var liveMoreRows: [L17MenuItem] {
        var rows: [L17MenuItem] = []
        if showsShare { rows.append(L17MenuItem(id: "tpl-share", title: L17Copy("分享玩法", "Share game"))) }
        if reportOffered {
            rows.append(L17MenuItem(id: signedOut ? "tpl-login" : "tpl-report", title: L17Copy("举报", "Report"), destructive: !signedOut))
        }
        return rows
    }

    private func toggleSave() {
        heartTick += 1
        if signedOut {
            session.go("login")
            return
        }
        if saved {
            session.favorited.remove(game.id)
            session.report(L17Copy("已取消收藏", "Removed from saved"))
        } else {
            session.favorited.insert(game.id)
            session.report(L17Copy("已收藏", "Saved"))
        }
    }

    // MARK: actions

    private func report() {
        if signedOut {
            session.go("login")
            return
        }
        if L17Live.isLive {
            // One sheet per tap; it reads the reasons and sends the report itself (`L17TemplateReport`).
            guard reportPage == nil, reportOffered, let id = sourceParam.flatMap({ Int($0) }) else { return }
            guard let page = L17TemplateReport.provider?.l17TemplateReportPage(id: id, title: game.title.text(lang)) else {
                // The app has no account for the sheet: sign in first, as the mini-program does.
                session.go("login")
                return
            }
            reportPage = L17TemplateReportPage(id: id, page: page)
            return
        }
        session.ask(L17Dialog(
            title: L17Copy("举报内容", "Report this"),
            message: L17Copy("确认举报这条内容？举报后将提交平台审核。", "Report this? It goes to the platform for review."),
            confirmTitle: L17Copy("举报", "Report"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "tpl-report-go"
        ))
    }

    private func relist() {
        session.ask(L17Dialog(
            title: L17Copy("重新上架这个模板？", "Relist this template?"),
            message: L17Copy("上架后其他人可以在模板广场看到并应用它。", "Once listed, other people can see it on the template plaza and use it."),
            confirmTitle: L17Copy("上架", "List"),
            cancelTitle: L17Copy("取消", "Cancel"),
            confirmID: "tpl-relist-go"
        ))
    }

    private func handleMenu() {
        switch session.menuPick {
        case "tpl-edit":
            L17TplHandoff.gameID = game.id
            session.go("template-editor", params: ["id": game.id, "scope": "my"])
        case "tpl-copy":
            session.ask(L17Dialog(
                title: L17Copy("复制为新模板？", "Copy as a new template?"),
                message: L17Copy("会生成一份新的草稿，原模板保持不变。", "This makes a new draft. The original template stays as it is."),
                confirmTitle: L17Copy("复制", "Copy"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "tpl-copy-go"
            ))
        case "tpl-relist": relist()
        case "tpl-unlist":
            session.ask(L17Dialog(
                title: L17Copy("下架这个模板？", "Unlist this template?"),
                message: L17Copy("下架后模板广场里看不到它，已经应用的副本不受影响。", "Once unpublished, it won't appear in the template gallery. Copies already applied are not affected."),
                confirmTitle: L17Copy("下架", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "tpl-unlist-go"
            ))
        case "tpl-share":
            session.present(.share(shareLine(game.title), link: shareLink))
        case "tpl-link":
            // Previews only: the row is not in the Release / live menu (nothing is copied).
            if CheinData.samplesAllowed { session.report(L17Copy("链接已复制", "Link copied")) }
        case "tpl-report":
            report()
        case "tpl-login":
            session.go("login")
        case "tpl-delete":
            session.ask(L17Dialog(
                title: L17Copy("删除这个模板？", "Delete this template?"),
                message: L17Copy("删除后不能恢复，已经应用的副本不受影响。", "This cannot be undone. Copies already in use stay as they are."),
                confirmTitle: L17Copy("删除", "Delete"),
                cancelTitle: L17Copy("取消", "Cancel"),
                destructive: true,
                confirmID: "tpl-delete-go"
            ))
        default:
            break
        }
    }

    private func handleDialog() {
        switch session.dialogPick {
        case "tpl-report-go":
            session.present(.report)
        case "tpl-relist-go" where ownRef != nil:
            ownWrite(.setTemplateLibrary(id: ownRef?.id ?? 0, published: true), done: L17Copy("已重新上架", "Listed again")) {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "mine" }
            }
        case "tpl-unlist-go" where ownRef != nil:
            ownWrite(.setTemplateLibrary(id: ownRef?.id ?? 0, published: false), done: L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime")) {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "off-shelf" }
            }
        case "tpl-delete-go" where ownRef != nil:
            ownWrite(.deleteTemplate(id: ownRef?.id ?? 0), done: L17Copy("已删除", "Deleted")) {
                session.back()
            }
        case "tpl-relist-go" where CheinData.samplesAllowed:
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "mine" }
            session.report(L17Copy("已重新上架", "Listed again"))
        case "tpl-unlist-go" where CheinData.samplesAllowed:
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "off-shelf" }
            session.report(L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime"))
        case "tpl-copy-go" where L17Live.isLive:
            copyOwn()
        case "tpl-copy-go":
            L17TplHandoff.gameID = game.id
            session.go("template-editor", params: ["from": game.id, "copy": "1"])
        case "tpl-delete-go" where CheinData.samplesAllowed:
            // template.js: 删除 confirms, then leaves the page (`then: { back: '' }`).
            session.report(L17Copy("已删除", "Deleted"))
            session.back()
        default:
            break
        }
    }
}

struct L17PreviewSheet: View {
    let gameID: String
    @Binding var session: L17Session
    @State private var answer = ""
    @State private var choice: String?
    @State private var pickTick = 0
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var detail: L17GameDetail { L17Data.detail(of: L17Data.game(gameID)) }
    private var ready: Bool { choice != nil || !answer.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.inset) {
            L17SheetHeader(
                title: L17Copy("节点交互预览", "Stop interaction preview"),
                isComplete: detail.method == 0 ? nil : ready,
                missing: detail.method == 0 ? nil : L17Copy("请先作答再完成预览", "Answer before finishing the preview"),
                onConfirm: detail.method == 0 ? nil : finish
            ) { session.dismissSheet() }
            if detail.method == 0 {
                L17Text(L17Copy("该玩法验证方式为「\(detail.methodName.zh)」，请报名参与活动后体验。", "This game checks by “\(detail.methodName.en)”. Join an event to try it."), style: .body, color: CheinColor.textSecondary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, L17Metric.block)
                CheinButton(L17Copy("知道了", "Got it").text(lang), kind: .secondary) { session.dismissSheet() }
            } else if detail.method == 3, let question = detail.question {
                L17Text(question, style: .body, weight: .semibold)
                ForEach(Array(detail.options.enumerated()), id: \.offset) { index, option in
                    let key = ["A", "B", "C", "D"][index % 4]
                    let on = choice == key
                    Button(action: {
                        pickTick += 1
                        withAnimation(reduceMotion ? nil : CheinMotion.press) { choice = key }
                    }) {
                        L17Text(L17Copy("\(key).\(option.zh)", "\(key).\(option.en)"), style: .body, weight: .medium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: CheinSpace.rowHeight - 10)
                            .padding(.horizontal, L17Metric.inset)
                            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                            .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.secondaryFill, lineWidth: 1))
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
                commit
            } else {
                if let question = detail.question { L17Text(question, style: .body, weight: .semibold) }
                CheinField(L17Copy("输入预览答案", "Preview answer").text(lang), text: $answer)
                commit
            }
        }
        .padding(L17Metric.inset)
        .cheinHaptic(.selection, trigger: pickTick)
    }

    private var commit: some View {
        L17Commit(title: L17Copy("完成预览", "Finish preview"), isComplete: ready, missing: L17Copy("请先作答再完成预览", "Answer before finishing the preview"), action: finish)
    }

    private func finish() {
        guard ready else {
            session.report(L17Copy("请先作答再完成预览", "Answer before finishing the preview"))
            return
        }
        session.dismissSheet()
        session.report(L17Copy("预览完成", "Preview complete"))
    }
}

/// The app's report sheet for a live library template (`L17TemplateReportData`).
struct L17TemplateReportPage: Identifiable {
    let id: Int
    let page: AnyView
}

struct L17ReportSheet: View {
    @Binding var session: L17Session
    @State private var reason: String?
    @State private var busy = false
    @State private var pickTick = 0
    @State private var sentTick = 0
    @Environment(\.cheinLang) private var lang

    private var reasons: [CheinCopy] {
        [
            L17Copy("色情低俗", "Sexual or vulgar"),
            L17Copy("违法违规", "Illegal"),
            L17Copy("侵犯版权或抄袭", "Copyright or copying"),
            L17Copy("虚假宣传", "Misleading claims"),
            L17Copy("引人不适", "Disturbing"),
            L17Copy("其他", "Something else")
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                ForEach(reasons, id: \.zh) { item in
                    row(item)
                }
            }
            .padding(L17Metric.inset)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Both bars take their own space, so the reasons scroll clear of 关闭 and 提交举报 at every text size.
        .l17TopBar {
            L17SheetHeader(title: L17Copy("选择举报原因", "Choose a report reason"), isComplete: reason != nil, missing: L17Copy("请选择举报原因", "Choose a report reason"), onConfirm: submit) {
                session.dismissSheet()
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset)
        }
        .l17BottomBar(overlapping: L17Metric.inset) {
            Group {
                if busy {
                    ProgressView()
                        .tint(CheinColor.primaryText)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                } else {
                    L17Commit(title: L17Copy("提交举报", "Submit report"), isComplete: reason != nil, missing: L17Copy("请选择举报原因", "Choose a report reason"), action: submit)
                }
            }
            .padding(L17Metric.inset)
        }
        .cheinHaptic(.selection, trigger: pickTick)
        .cheinHaptic(.success, trigger: sentTick)
    }

    private func row(_ item: CheinCopy) -> some View {
        let on = reason == item.zh
        return Button(action: {
            pickTick += 1
            reason = item.zh
        }) {
            L17Text(item, style: .body, weight: .medium)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: CheinSpace.rowHeight - 10)
                .padding(.horizontal, L17Metric.inset)
                .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
                .overlay(CheinRadius.continuous(CheinRadius.s).stroke(on ? CheinColor.primaryFill : CheinColor.secondaryFill, lineWidth: 1))
        }
        .buttonStyle(L17PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func submit() {
        guard reason != nil else {
            session.report(L17Copy("请选择举报原因", "Choose a report reason"))
            return
        }
        guard !busy else { return }
        busy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            busy = false
            sentTick += 1
            session.dismissSheet()
            session.report(L17Copy("已提交举报", "Report submitted"))
        }
    }
}

/// Full image viewer. Tap the image to close it; pinch to look closer, it springs back on release.
struct L17ViewerSheet: View {
    let caption: String
    @Binding var session: L17Session
    @State private var zoom: CGFloat = 1
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var copy: CheinCopy { L17TplCaption.unpack(caption) }

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy(" ", " "), onClose: { session.dismissSheet() })
            L17Mark(symbol: "photo", picture: L17TplHandoff.viewerPicture)
                .frame(height: L17Metric.poster * 0.8)
                .frame(maxWidth: .infinity)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .scaleEffect(zoom)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in zoom = max(1, min(3, value.magnification)) }
                        .onEnded { _ in
                            withAnimation(reduceMotion ? nil : CheinMotion.pop) { zoom = 1 }
                        }
                )
                .onTapGesture { session.dismissSheet() }
                .accessibilityLabel(Text(copy.text(lang)))
                .accessibilityHint(Text(L17Copy("点按关闭", "Tap to close").text(lang)))
                .zIndex(1)
            L17Text(copy, style: .footnote, color: CheinColor.textSecondary, alignment: .center)
                .frame(maxWidth: .infinity)
            // The prototype save only shows a banner; Release and live sessions hide it rather than claim a save.
            if CheinData.samplesAllowed {
                CheinButton(L17Copy("保存图片", "Save image").text(lang), kind: .secondary, haptic: .success) {
                    session.report(L17Copy("已保存到相册", "Saved to Photos"))
                }
                .padding(.top, L17Metric.tight)
            }
        }
        .padding(L17Metric.inset)
    }
}

struct L17ReviewsSheet: View {
    let gameID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var detail: L17GameDetail { L17Data.detail(of: L17Data.game(gameID)) }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("评价 · \(detail.rating)", "Reviews · \(detail.rating)"), onClose: { session.dismissSheet() })
            HStack {
                L17Stars(rating: Double(detail.rating) ?? 0, size: .subhead)
                Spacer()
                L17Text(L17Copy("\(detail.comments) 条来自真实玩家", "\(detail.comments) from players who went"), style: .footnote, color: CheinColor.textTertiary)
            }
            review(L17Copy("阿柚", "Ayou"), L17Copy("店员接暗号的时候自己先笑场了，整桌人都很放松。", "The staff laughed before they finished the code word, and the whole table relaxed."))
                .l17TplRise(0.05)
            review(L17Copy("城市漫步者", "City walker"), L17Copy("「\(L17Data.game(gameID).title.zh)」十几分钟就能玩完，适合等餐时来一局。", "“\(L17Data.game(gameID).title.en)” takes a few minutes, which is right while you wait for food."))
                .l17TplRise(0.1)
            review(L17Copy("小鹿", "Xiaolu"), L17Copy("规则一看就懂，下次带朋友再来。", "The rules are obvious. Next time I will bring friends."))
                .l17TplRise(0.15)
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.dismissSheet() }
                .padding(.top, L17Metric.tight / 2)
        }
        .padding(L17Metric.inset)
    }

    private func review(_ name: CheinCopy, _ text: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: L17Metric.tight / 2) {
            L17Text(name, style: .footnote, weight: .semibold)
            L17Text(text, style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, L17Metric.stack + 2)
        .padding(.vertical, L17Metric.stack)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }
}

struct L17TopicTemplateDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    /// The reading size only ever enlarges the system text size (`max`), never shrinks it.
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var reading = L17Reading.shared
    @State private var tab: Int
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
    @State private var theme: L17Theme
    /// Lane id of the theme on screen (a pushed server id `12` reads as `live-12`).
    @State private var themeKey: String
    /// Live read (`L17TopicsData.l17Theme`, the public topic template detail the old screen used).
    @State private var livePhase = "loading"
    /// 用这个模板 is on its way to the server; the page is on screen (an answer after leaving opens nothing).
    @State private var copying = false
    @State private var onScreen = false

    init(session: Binding<L17Session>) {
        _session = session
        let params = session.wrappedValue.params
        let pushed: String? = params["id"].map { Int($0) != nil ? "live-\($0)" : $0 }
        let initial = L17TplHandoff.theme(pushed)
        _theme = State(initialValue: initial)
        _themeKey = State(initialValue: (pushed.flatMap { L17Live.serverID($0) } != nil ? pushed : nil) ?? initial.id)
        // proto `tt.tabs(['详情', '能力'], params.tab === 'capabilities' ? 1 : 0)`.
        _tab = State(initialValue: params["tab"] == "capabilities" ? 1 : 0)
    }

    private var chapters: [L17Chapter] { L17Data.slicedChapters(nodeBudget: min(theme.games, 6)) }
    private var stops: [L17Node] { chapters.flatMap(\.nodes) }
    private var free: Bool { theme.productType != 1 }

    private var liveMode: Bool {
        L17Live.isLive && L17Live.themeServerID(themeKey) != nil && session.pageState == "normal"
    }

    private var phase: String {
        // Live with a prototype theme id (or the first-sample fallback): no sample theme drawn as real content.
        if L17Live.isLive && !liveMode && session.pageState == "normal" { return "missing-param" }
        guard liveMode else { return session.pageState }
        return livePhase
    }

    /// True when the server answered; a failed read keeps what is on screen (`L17Live.readTheme`).
    @discardableResult
    private func loadLive() async -> Bool {
        guard liveMode else { return false }
        if L17LiveCache.themeDetails[themeKey] == nil { livePhase = "loading" }
        let next = await L17Live.readTheme(themeKey)
        if let live = L17LiveCache.themeDetails[themeKey] { theme = live }
        L17LiveCache.chaptersKey = themeKey
        livePhase = next.phase
        return next.answered
    }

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
                        title: L17Copy("主题模板没能打开", "Couldn’t open this template"),
                        detail: L17Copy("检查网络后重试", "Check your connection and try again"),
                        actionTitle: L17Copy("重试", "Try again")
                    ) {
                        if liveMode { Task { await loadLive() } } else { session.pageState = "normal" }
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
                    content
                        // On the page only: the chapter card has its own scroll view and does not inherit the pull.
                        .refreshable {
                            if liveMode, !(await loadLive()), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
                        }
                        .accessibilityHidden(flipIndex != nil)
                    if let flipIndex {
                        L17TplFlipCard(
                            chapters: L17Data.chapters,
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
        .onAppear { L17LiveCache.chaptersKey = liveMode ? themeKey : nil }
        .task { await loadLive() }
        .onChange(of: session.menuTick) { _, _ in
            switch session.menuPick {
            case "td-share":
                // Release: only with the template's own link (`shareLink`); the row is not drawn without it.
                if CheinData.samplesAllowed || shareLink != nil { session.present(.share(shareLine, link: shareLink)) }
            case "td-link":
                // Previews only: the row is not in the Release / live menu (nothing is copied).
                if CheinData.samplesAllowed { session.report(L17Copy("链接已复制", "Link copied")) }
            case "td-report":
                session.ask(L17Dialog(
                    title: L17Copy("举报内容", "Report this"),
                    message: L17Copy("确认举报这条内容？举报后将提交平台审核。", "Report this? It goes to the platform for review."),
                    confirmTitle: L17Copy("举报", "Report"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "td-reported"
                ))
            default:
                break
            }
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "td-reported" { session.report(L17Copy("已提交举报", "Report submitted")) }
        }
        .onAppear { onScreen = true }
        .onDisappear { onScreen = false }
        .l17Chrome($session)
        .environment(\.dynamicTypeSize, max(typeSize, reading.size))
    }

    private var shareLine: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(theme.title.text(lang))"
    }

    /// The theme template's own link, in the form `PublicContentShareLink.topicTemplate(id:)` builds
    /// (`pages/templatedetail/topic-detail/index?id=`, mini-program `onShareAppMessage`), on the app's share base. Live
    /// server templates only, and only while a share base is set; nil leaves 分享主题模板 out.
    private var shareLink: String? {
        guard liveMode, let id = L17Live.themeServerID(themeKey) else { return nil }
        return L17TplShareLink.topicTemplate(id: id)
    }

    /// Release: 分享主题模板 (dock and ⋯) only with the template's own link; previews keep the approved share.
    private var showsShare: Bool { CheinData.samplesAllowed || shareLink != nil }

    /// proto zzz-r2-1219f-a.js topic-template-detail: stamp hero, three stats, 详情 / 能力 strip, panes, share + 用这个模板.
    private var content: some View {
        // A live theme docks 用这个模板 only while the app can send the copy (`L17ThemeUse`).
        L17TplPage(title: theme.title, hasTrailing: showsShare, hasDock: L17ThemeUse.shows(live: liveMode), trailing: {
            // Release: the ⋯ holds 分享主题模板 alone, and only while the template has its own link (`shareLink`); no
            // report target. Previews keep the approved menu.
            if showsShare {
                L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                    session.present(.menu(L17Menu(id: "td-more", title: nil, items: L17Live.isLive ? [
                        L17MenuItem(id: "td-share", title: L17Copy("分享主题模板", "Share theme template"))
                    ] : [
                        L17MenuItem(id: "td-share", title: L17Copy("分享主题模板", "Share theme template")),
                        L17MenuItem(id: "td-link", title: L17Copy("复制链接", "Copy link")),
                        L17MenuItem(id: "td-report", title: L17Copy("举报", "Report"), destructive: true)
                    ])))
                }
                .cheinMenuSource()
            }
        }) { _ in
            L17TplStampHero(
                symbol: theme.symbol,
                picture: theme.cover,
                seal: L17TplSeal.glyph(theme.title),
                kicker: L17Copy("\(mode.zh) · \(theme.author.zh)", "\(mode.en) · \(theme.author.en)"),
                title: theme.title,
                subtitle: theme.subtitle,
                onCover: {
                    L17TplHandoff.viewerPicture = theme.cover
                    session.present(.viewer(L17TplCaption.pack(theme.title)))
                }
            )
            .padding(.top, CheinRadius.xs)
            if !stops.isEmpty {
                L17TplStats(items: [
                    L17TplStat(value: "\(chapters.count)", label: L17Copy("章节", "Chapters")),
                    L17TplStat(value: "\(stops.count)", label: L17Copy("站点", "Stops")),
                    L17TplStat(value: compact(theme.minutes), label: L17Copy("总时长", "Total"))
                ])
                .padding(.top, 26)
            }
            L17TplSegment(titles: [L17Copy("详情", "Details"), L17Copy("能力", "Capabilities")], selection: $tab)
                .padding(.top, 30)
            Group {
                if tab == 0 { details } else { capabilities }
            }
            .id(tab)
            .transition(.opacity)
            Color.clear.frame(height: CheinSpace.titleToContent)
        } dock: {
            L17TplDock(L17Copy("用这个模板", "Use this template"), action: useTemplate) {
                // Release: only with the template's own link (see the ⋯ above), which opens the system share at once.
                if showsShare {
                    L17TplDockShare(label: L17Copy("分享主题模板", "Share theme template"),
                                    share: CheinData.samplesAllowed ? nil : L17Share(text: shareLine, link: shareLink)) {
                        session.present(.share(shareLine, link: shareLink))
                    }
                }
            }
            .disabled(copying)
        }
    }

    /// 用这个模板: live, the server's copy first, then the editor on that draft (`L17ThemeUse`).
    private func useTemplate() {
        L17TplHandoff.themeID = theme.id
        guard liveMode, let id = L17Live.themeServerID(themeKey), let provider = L17Live.provider else {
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

    private var mode: CheinCopy {
        free ? L17Copy("自由探索", "Free explore") : L17Copy("城市定向", "City orienteering")
    }

    /// `4 小时` → `4h`, `90 分钟` → `90m` (proto R2.stats).
    private func compact(_ minutes: Int) -> String {
        minutes >= 60 && minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes)m"
    }

    // MARK: 详情

    private var details: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !chapters.isEmpty {
                L17TplSection(L17Copy("剧情", "Story"))
                L17TplTimeline(items: chapters.map { L17TplTimeline.Item(title: $0.title, detail: $0.story) }) { index in
                    flip = chapters.indices.contains(index) ? chapters[index].id : nil
                }
            }
            if !stops.isEmpty {
                L17TplSection(L17Copy("站点", "Stops")) {
                    Text("\(stops.count)").monospacedDigit()
                }
                L17TplList {
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                        // A stop without a game id opens nothing: a plain row, no chevron.
                        CheinPaperRow(
                            stop.name.text(lang),
                            subtitle: L17Copy("\(stop.game.zh) · \(stop.minutes) 分钟", "\(stop.game.en) · \(stop.minutes) min").text(lang),
                            chevron: !stop.gameID.isEmpty,
                            separator: index > 0 ? 70 : nil,
                            action: stop.gameID.isEmpty ? nil : {
                                L17TplHandoff.gameID = stop.gameID
                                session.go("template-detail", params: ["id": stop.gameID])
                            }
                        ) {
                            CheinPaperSeal(String(stop.name.zh.prefix(1)), size: 40, angle: [-5, 3, -2, 6, -4, 2][index % 6])
                        }
                    }
                }
            }
            // The badge name is the sample theme's; live themes carry no badge.
            if !liveMode {
                L17TplSection(L17Copy("通关勋章", "Finisher badge"))
                L17TplList {
                    CheinPaperRow(
                        L17Copy("年轮收藏家", "Tree Ring Collector").text(lang),
                        subtitle: L17Copy("走完全部站点时点亮", "Lights up when every stop is done").text(lang),
                        action: { session.go("badges") }
                    ) {
                        L17PicIcon(symbol: "star.fill", picture: L17Pic.icon("3d/star"), style: .title2, color: CheinColor.warning)
                            .frame(width: 40, height: 40)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    // MARK: 能力

    private var summaryRows: [(CheinCopy, CheinCopy)] {
        var rows: [(CheinCopy, CheinCopy)] = [(L17Copy("模式", "Mode"), mode)]
        if free { rows.append((L17Copy("时间", "Time"), L17Copy("可以跨天", "Can span days"))) }
        rows += [
            (L17Copy("章节", "Chapters"), L17Copy("\(chapters.count)", "\(chapters.count)")),
            (L17Copy("站点", "Stops"), L17Copy("\(stops.count)", "\(stops.count)")),
            (L17Copy("玩法", "Games"), L17Copy("\(Set(stops.map(\.game.zh)).count)", "\(Set(stops.map(\.game.zh)).count)")),
            (L17Copy("总时长", "Total time"), L17Copy(L17Minutes.zh(theme.minutes), L17Minutes.en(theme.minutes)))
        ]
        return rows
    }

    /// 采用条件; rows the template has not filled in yet are left out (proto filters 待补充 / 待核实 / 未提供).
    private var conditionRows: [(CheinCopy, CheinCopy)] {
        var rows: [(CheinCopy, CheinCopy)] = [
            (L17Copy("地点", "Place"), L17Copy("需要到现场 · \(stops.count) 个地点", "On site · \(stops.count) places"))
        ]
        // Hosting time and edition are samples; the live theme detail carries neither.
        if !liveMode {
            rows.append((L17Copy("运营资料", "Running it"), L17Copy("需预约 · 主持约 20 分钟", "Booking required · about 20 minutes to host")))
        }
        rows.append((L17Copy("语言", "Language"), L17Copy("简体中文", "Simplified Chinese")))
        if !liveMode {
            rows.append((L17Copy("版本", "Version"), L17Copy("第 3 版", "Edition 3")))
        }
        return rows
    }

    private var capabilities: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17TplKV(rows: summaryRows)
                .padding(.top, CheinSpace.titleToContent)
            L17TplSection(L17Copy("采用条件", "Requirements"))
            L17TplKV(rows: conditionRows)
        }
    }
}

struct L17ChapterDeck: View {
    let chapters: [L17Chapter]
    @Binding var index: Int
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.stack) {
            ZStack {
                ForEach(Array(chapters.enumerated()), id: \.element.id) { offset, chapter in
                    let depth = (offset - index + max(chapters.count, 1)) % max(chapters.count, 1)
                    if depth < 3 {
                        deckCard(chapter)
                            .scaleEffect(depth == 0 ? 1 : (depth == 1 ? 0.92 : 0.84))
                            .offset(y: CGFloat(depth) * -14)
                            .opacity(depth == 0 ? 1 : 0.72)
                            .zIndex(Double(4 - depth))
                    }
                }
            }
            .frame(height: L17Metric.hero)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !chapters.isEmpty else { return }
                index = (index + 1) % chapters.count
            }
            .accessibilityLabel(Text(L17Copy("章节卡，点按切换", "Chapter cards, tap to switch").text(lang)))
            .accessibilityAddTraits(.isButton)
            HStack(spacing: L17Metric.tight) {
                ForEach(chapters.indices, id: \.self) { dot in
                    Button(action: { index = dot }) {
                        Capsule()
                            .fill(dot == index ? CheinColor.textPrimary : CheinColor.secondaryFill)
                            .frame(width: dot == index ? 20 : 7, height: 7)
                            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(split(chapters[dot].title).0.text(lang)))
                }
            }
        }
        .animation(CheinMotion.push, value: index)
    }

    private func deckCard(_ chapter: L17Chapter) -> some View {
        let parts = split(chapter.title)
        let mins = chapter.nodes.reduce(0) { $0 + $1.minutes }
        return VStack(alignment: .leading, spacing: L17Metric.tight) {
            L17Text(parts.0, style: .caption, weight: .semibold)
            L17Text(parts.1, style: .title3, weight: .bold)
            Spacer(minLength: L17Metric.stack)
            HStack {
                L17Text(L17Copy("约 \(mins) 分钟 · \(chapter.nodes.count) 个节点", "About \(mins) min · \(chapter.nodes.count) stops"), style: .caption, color: CheinColor.textSecondary)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .caption)
            }
        }
        .padding(L17Metric.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .allowsHitTesting(false)
    }

    private func split(_ title: CheinCopy) -> (CheinCopy, CheinCopy) {
        func pair(_ text: String) -> (String, String) {
            let bits = text.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
            if bits.count >= 2 { return (bits[0], bits[1]) }
            return (text, text)
        }
        let zh = pair(title.zh)
        let en = pair(title.en)
        return (L17Copy(zh.0, en.0), L17Copy(zh.1, en.1))
    }
}

enum L17Minutes {
    static func zh(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) 分钟" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) 小时" : "\(hours) 小时\(rest) 分"
    }

    static func en(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min"
    }
}

@MainActor
final class L17Reading: ObservableObject {
    static let shared = L17Reading()
    @Published var step = 0

    var size: DynamicTypeSize {
        switch step {
        case 1: return .xLarge
        case 2: return .xxxLarge
        default: return .large
        }
    }
}

struct L17Stars: View {
    var rating: Double
    var size: CheinTextStyle = .caption

    var body: some View {
        let filled = Int(rating.rounded())
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { index in
                L17Icon(
                    name: index < filled ? "star.fill" : "star",
                    style: size,
                    color: index < filled ? CheinColor.warning : CheinColor.textTertiary
                )
            }
        }
        .accessibilityHidden(true)
    }
}

struct L17Flow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let rows = rows(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        var cursor = 0
        for row in rows {
            var x = bounds.minX
            for _ in 0..<row.count {
                let subview = subviews[cursor]
                let size = measure(subview, width: bounds.width)
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
                cursor += 1
            }
            y += row.height + spacing
        }
    }

    /// A chip at its own width, but never wider than the row: a longer one (English, largest text) wraps inside it
    /// instead of running past the screen edge.
    private func measure(_ subview: LayoutSubview, width: CGFloat) -> CGSize {
        let ideal: CGSize = subview.sizeThatFits(.unspecified)
        guard ideal.width > width else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [(count: Int, height: CGFloat)] {
        var rows: [(count: Int, height: CGFloat)] = []
        var count = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = measure(subview, width: width)
            let next = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if count > 0, next > width {
                rows.append((count, rowHeight))
                count = 1
                rowWidth = size.width
                rowHeight = size.height
            } else {
                count += 1
                rowWidth = next
                rowHeight = max(rowHeight, size.height)
            }
        }
        if count > 0 { rows.append((count, rowHeight)) }
        return rows
    }
}
