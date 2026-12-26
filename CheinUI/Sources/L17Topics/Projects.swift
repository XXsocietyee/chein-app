import CheinAssets
import SwiftUI
import CheinDesign
import CheinRoute

// MARK: - my-projects

struct L17MyProjects: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab = 0
    @State private var undo: L17ProjUndoItem?
    @State private var deleteTick = 0
    @State private var undoTick = 0
    /// 发布 (the page's main action) gives the medium tap like the kit's buttons.
    @State private var publishTaps = 0
    /// Live read (`L17TopicsData.l17MyProjects`, `api/project/my` like the old list): phase per tab.
    @State private var livePhase: [Int: String] = [:]
    /// Counts the reads that landed. The rows live in `L17LiveCache`, which the view does not observe: without this a
    /// new read over shown rows (same phase) would not be drawn (QA-492).
    @State private var rowsRead = 0
    /// A card write is on its way: the cards take no tap until its answer and the re-read are in.
    @State private var writing = false
    /// 审核记录 of a live row the server keeps a record for (`L17ProjReviewSheet`).
    @State private var reviewTarget: L17ProjReviewTarget?

    /// The live provider, only for the list prototype states (other states stay previews).
    private var provider: L17TopicsData? {
        ["normal", "templates", "activities"].contains(session.pageState) ? L17Live.provider : nil
    }

    /// The page state, or the live phase of the current tab.
    private var phase: String {
        guard let provider else { return session.pageState }
        if !provider.l17SignedIn { return "signed-out" }
        return livePhase[tab] ?? "loading"
    }

    private static func kind(_ tab: Int) -> String {
        tab == 1 ? "activity" : tab == 2 ? "template" : "topic"
    }

    /// False when the read failed.
    @discardableResult
    private func load(_ tab: Int) async -> Bool {
        guard let provider, provider.l17SignedIn else { return true }
        let kind = Self.kind(tab)
        if tab == 2, U3MyProjectsTemplatesGate.enabled { return true }
        if L17LiveCache.projects[kind] == nil { livePhase[tab] = "loading" }
        switch await provider.l17MyProjects(kind: kind) {
        case .loaded(let rows):
            L17LiveCache.projects[kind] = rows.map { L17Live.project($0) }
            for row in rows { L17LiveCache.projectRefs["live-\(row.kind)-\(row.id)"] = (row.kind, row.id) }
            livePhase[tab] = "normal"
            rowsRead += 1
        case .empty:
            L17LiveCache.projects[kind] = []
            livePhase[tab] = "normal"
            rowsRead += 1
        case .failed:
            livePhase[tab] = L17LiveCache.projects[kind] == nil ? "error" : "normal"
            return false
        case .loading:
            break
        }
        return true
    }

    /// The list read again after a write: the rows, or nil when the read failed (the tab then shows 加载失败 with 重试).
    private func reread(_ tab: Int) async -> [L17LiveProject]? {
        guard let provider else { return nil }
        let kind = Self.kind(tab)
        let rows: [L17LiveProject]? = L17ProjWrite.reread(await provider.l17MyProjects(kind: kind))
        if let rows {
            L17LiveCache.projects[kind] = rows.map { L17Live.project($0) }
            for row in rows { L17LiveCache.projectRefs["live-\(row.kind)-\(row.id)"] = (row.kind, row.id) }
            livePhase[tab] = "normal"
            rowsRead += 1
        } else {
            livePhase[tab] = "error"
        }
        return rows
    }

    init(session: Binding<L17Session>) {
        _session = session
        let state = session.wrappedValue.pageState
        let initial = ["templates", "tpl-denied", "tpl-loading", "tpl-error"].contains(state) ? 2 : (state == "activities" || state == "activities-plain") ? 1 : 0
        _tab = State(initialValue: initial)
    }

    var body: some View {
        L17Screen(title: L17Copy("我的项目", "My projects"), refresh: { await refresh() }) {
            if phase != "signed-out" && phase != "no-permission" {
                // proto `ui.seg(['主题', '活动', '模板'])` on the card fill with the underline thumb (12-20 pair), the
                // same strip as 收益明细 / 分析.
                L17EarnSegment(titles: [L17Copy("主题", "Themes"), L17Copy("活动", "Events"), L17Copy("模板", "Templates")], selection: $tab, filled: true)
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, CheinRadius.xs / 2)
            }
            bodyForState
                .u3MyProjectsTemplates(tab: tab, phase: phase, session: $session)
                .disabled(writing)
                .padding(.bottom, L17Metric.section)
        }
        .task(id: tab) { await load(tab) }
        // An event saved in 编辑: the row reads its new title, time and status.
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("cy.fix1128b.activityEditSaved"))) { _ in
            Task { await load(tab) }
        }
        .overlay(alignment: .bottom) { undoLayer }
        .l17BottomBar(overlapping: 10) {
            if showsDock { dock }
        }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
        .sheet(item: $reviewTarget) { (target: L17ProjReviewTarget) in L17ProjReviewSheet(target: target) }
        .cheinHaptic(.medium, trigger: deleteTick)
        .cheinHaptic(.light, trigger: undoTick)
    }

    /// `R.cta(R.btn('发布', { push: 'publish-topic' }, { icon: 'plus' }))`: only under a tab that has rows.
    private var showsDock: Bool {
        guard !["signed-out", "no-permission", "loading", "error"].contains(phase) else { return false }
        if tab == 2 && ["tpl-denied", "tpl-loading", "tpl-error"].contains(session.pageState) { return false }
        if session.pageState == "empty" { return false }
        if tab == 2, U3MyProjectsTemplatesGate.enabled { return false }
        switch tab {
        // 发布活动 has no way in for a US account (`activityPublishShown`).
        case 1: return CheinSessionPage.activityPublishShown && !live("activity").isEmpty
        case 2: return !live("template").isEmpty || !saved.isEmpty
        default: return !live("topic").isEmpty
        }
    }

    /// The tab decides what 发布 starts (主题 → publish-topic, 活动 → publish-activity, 模板 → publish-template).
    private var dock: some View {
        Button(action: {
            publishTaps += 1
            session.go(tab == 1 ? "publish-activity" : tab == 2 ? "publish-template" : "publish-topic")
        }) {
            Label(L17Copy("发布", "Publish").text(lang), systemImage: "plus")
                .labelStyle(.titleAndIcon)
        }
        .buttonStyle(CheinDockButtonStyle(.primary))
        .cheinHaptic(.medium, trigger: publishTaps)
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var bodyForState: some View {
        switch phase {
        case "no-permission":
            L17Cuv.noPermission(L17Copy("当前身份不能查看这些项目", "You can’t see these projects")) { session.go("me") }
        case "signed-out":
            L17Cuv.signedOut { session.go("login") }
        case "loading":
            L17ProjListBones()
                .padding(.top, 18)
                .transition(.opacity)
        case "error":
            L17ProjStateBox.failure(L17Copy("项目没能加载", "Couldn’t load projects")) {
                if provider != nil { Task { await load(tab) } } else { session.pageState = "normal" }
            }
        default:
            list(for: tab)
                .id(tab)
                .transition(.opacity)
        }
    }

    /// proto `refreshing` / `capped`: a sync line above the rows, a cap note under them.
    @ViewBuilder
    private func rowsFrame<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if session.pageState == "refreshing" {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinColor.textSecondary)
                    L17Text(L17Copy("正在同步", "Syncing"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                }
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, L17Metric.inset)
                .accessibilityElement(children: .combine)
            }
            rows()
                .padding(.top, 18)
            if session.pageState == "capped" {
                L17Text(L17Copy("仅显示最近 200 条", "Showing the latest 200"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
            }
        }
    }

    @ViewBuilder
    private func list(for tab: Int) -> some View {
        let empty = session.pageState == "empty"
        switch tab {
        case 1:
            let items = empty ? [] : live("activity")
            if items.isEmpty { emptyBox(1) } else { rowsFrame { cards(items) } }
        case 2:
            if session.pageState == "tpl-denied" {
                L17Cuv.noPermission(L17Copy("当前身份不能查看这些模板", "You can’t see these templates")) { session.go("me") }
            } else if session.pageState == "tpl-loading" {
                L17ProjListBones()
                    .padding(.top, 18)
            } else if session.pageState == "tpl-error" {
                L17ProjStateBox.failure(L17Copy("节点玩法没能加载", "Couldn’t load games")) {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "templates" }
                }
            } else {
            let templates = empty ? [] : live("template")
            let shelf = empty ? [] : saved
            if templates.isEmpty && shelf.isEmpty {
                emptyBox(2)
            } else {
                rowsFrame {
                    L17ProjGroup {
                        ForEach(Array(shelf.enumerated()), id: \.element.id) { index, item in
                            topicTemplateRow(item, line: index > 0)
                                .l17ProjRise(index)
                                .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97)), removal: .opacity))
                        }
                        ForEach(Array(templates.enumerated()), id: \.element.id) { index, project in
                            L17TemplateCard(project: project, session: $session, line: index + shelf.count > 0, onSwipeDelete: { swipeDelete(project) })
                                .l17ProjRise(index + shelf.count)
                                .transition(removal)
                        }
                    }
                }
            }
            }
        default:
            let items = empty ? [] : live("topic")
            if items.isEmpty { emptyBox(0) } else { rowsFrame { cards(items) } }
        }
    }

    private var removal: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.97)),
            removal: .opacity.combined(with: .offset(x: -L17Metric.block))
        )
    }

    /// `.r2-list.r2a-pjl`: every project of the tab as one grouped card of rows.
    private func cards(_ items: [L17Project]) -> some View {
        L17ProjGroup {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, project in
                L17ProjectCard(project: project, session: $session, line: index > 0, onSwipeDelete: { swipeDelete(project) })
                    .l17ProjRise(index)
                    .transition(removal)
            }
        }
    }

    private var saved: [L17Project] {
        // Live: the server's template rows are the whole tab (no sample topic templates, no local copies).
        if provider != nil { return [] }
        var items = L17Data.topicTemplates.filter { !session.removed.contains($0.id) }
        for id in session.savedTemplateIDs {
            let project = L17Data.project(id)
            items.append(L17Project(id: "tt-\(id)", kind: "topic-template", title: project.title, status: "已上架", when: L17Copy("", ""), address: nil, signups: 0, views: 0, symbol: project.symbol))
        }
        return items
    }

    private func emptyBox(_ tab: Int) -> some View {
        switch tab {
        case 1:
            guard CheinSessionPage.activityPublishShown else {
                return L17ProjStateBox(symbol: "calendar", title: L17Copy("还没有活动", "No events yet"))
            }
            return L17ProjStateBox(symbol: "calendar", title: L17Copy("还没有活动", "No events yet"), actionTitle: L17Copy("发布单场活动", "Publish an event")) { session.go("publish-activity") }
        case 2:
            return L17ProjStateBox(symbol: "sparkle", title: L17Copy("还没有模板", "No templates yet"), actionTitle: L17Copy("做一个玩法", "Make a game")) { session.go("publish-template") }
        default:
            return L17ProjStateBox(symbol: "flag", title: L17Copy("还没有主题", "No themes yet"), actionTitle: L17Copy("发布主题", "Publish a theme")) { session.go("publish-topic") }
        }
    }

    private func live(_ kind: String) -> [L17Project] {
        _ = rowsRead
        return L17Data.projects
            .filter { $0.kind == kind && !session.removed.contains($0.id) }
            .map { project in
                var copy = project
                if let status = session.statusOverride[project.id] { copy.status = status }
                if let market = session.market[project.id] { copy.market = market }
                return copy
            }
            .sorted { rank($0.status) < rank($1.status) }
    }

    private func rank(_ status: String) -> Int {
        switch status {
        case "未通过": return 0
        case "草稿": return 1
        case "审核中": return 2
        default: return 9
        }
    }

    /// projects.js topicTplCard as an `.r2-row`: thumb, title, 主题模板, chevron.
    private func topicTemplateRow(_ item: L17Project, line: Bool) -> some View {
        L17ProjRow(title: item.title, subtitle: L17Copy("主题模板", "Theme template"), line: line, action: {
            // projects.js topicTplCard: push topic-template-detail { id: t.id }; an id the
            // shelf does not know (tt1, tt-pj…) opens the default theme, like findTopicAny.
            L17TplHandoff.themeID = item.id
            session.go("topic-template-detail", params: ["id": item.id])
        }) {
            L17ProjThumb(symbol: item.symbol, picture: item.cover)
        }
    }

    // MARK: swipe delete + undo

    @ViewBuilder
    private var undoLayer: some View {
        if let undo {
            L17ProjUndoBar(label: undo.label) { restore(undo) }
                .padding(.horizontal, L17Metric.inset)
                .padding(.bottom, L17Metric.section)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: undo.token) {
                    try? await Task.sleep(for: .seconds(CheinUndo.window))
                    guard self.undo?.token == undo.token else { return }
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { self.undo = nil }
                }
        }
    }

    private func swipeDelete(_ project: L17Project) {
        // A live row is deleted on the server only after the confirm dialog (no local delete + undo).
        if provider != nil, L17LiveCache.projectRefs[project.id] != nil {
            session.ask(project.kind == "template"
                ? L17Dialog(
                    title: L17Copy("删除节点玩法「\(project.title.zh)」？", "Delete node game “\(project.title.en)”?"),
                    message: L17Copy("此操作不可撤销。", "This can't be undone."),
                    confirmTitle: L17Copy("删除玩法", "Delete game"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "confirm-delete-template-\(project.id)"
                )
                : L17ProjOps.deleteDialog(project))
            return
        }
        deleteTick += 1
        let token = (undo?.token ?? 0) + 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            session.removed.insert(project.id)
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            undo = L17ProjUndoItem(id: project.id, label: deletedCopy(project), token: token)
        }
    }

    private func restore(_ item: L17ProjUndoItem) {
        undoTick += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            session.removed.remove(item.id)
            undo = nil
        }
    }

    private func deletedCopy(_ project: L17Project) -> CheinCopy {
        switch project.kind {
        case "activity": return L17Copy("场次已删除", "Session deleted")
        case "template": return L17Copy("节点玩法已删除", "Stop gameplay deleted")
        default: return L17Copy("路线已删除", "Route deleted")
        }
    }

    private func refresh() async {
        if tab == 2, U3MyProjectsTemplatesGate.enabled { NotificationCenter.default.post(name: U3MyProjectsTemplatesRefresh.name, object: nil); return }
        if provider != nil {
            // The rows stay after a failed read; the page says so.
            if !(await load(tab)), !Task.isCancelled, livePhase[tab] == "normal" { session.report(L17Refresh.failed) }
            return
        }
        try? await Task.sleep(for: .milliseconds(900))
        session.report(L17Copy("项目已是最新", "Projects are up to date"))
    }

    // MARK: live writes

    /// Sends a confirmed card action through the app's my-project writer; the list re-reads after a server "done".
    /// Returns false when the card is not a live row (the prototype's local behaviour applies).
    private func liveWrite(_ dialogID: String) -> Bool {
        guard let provider else { return false }
        let prefixes = ["live-on-", "live-market-on-", "live-market-review-", "live-market-none-", "confirm-delete-template-", "confirm-withdraw-", "confirm-off-", "confirm-cancel-", "confirm-delete-", "market-off-", "confirm-save-"]
        guard let prefix = prefixes.first(where: { dialogID.hasPrefix($0) }) else { return false }
        let projectID = String(dialogID.dropFirst(prefix.count))
        guard let ref = L17LiveCache.projectRefs[projectID] else {
            // Live with no server ref: never fall through to the local sample write and its success banner.
            session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
            return true
        }
        let action: L17LiveProjectAction?
        switch prefix {
        case "live-on-": action = .setOnline(kind: ref.kind, id: ref.id, online: true)
        case "live-market-on-", "live-market-review-": action = .setTemplateLibrary(id: ref.id, published: true)
        case "live-market-none-": action = .setTemplateLibrary(id: ref.id, published: false)
        case "confirm-delete-template-": action = .deleteTemplate(id: ref.id)
        case "confirm-off-": action = .setOnline(kind: ref.kind, id: ref.id, online: false)
        case "confirm-cancel-": action = ref.kind == "activity" ? .cancelActivity(id: ref.id) : nil
        case "confirm-delete-": action = ref.kind == "template" ? .deleteTemplate(id: ref.id) : .delete(kind: ref.kind, id: ref.id)
        case "market-off-": action = .setTemplateLibrary(id: ref.id, published: false)
        default: action = nil
        }
        guard let action else {
            // 撤回审核 has no my-project writer in Core; 取消主题并退款 and 另存为模板 go through their own writers.
            session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
            return true
        }
        guard !writing else { return true }
        writing = true
        // The list of the tapped row, also when another tab is open by the time the answer comes.
        let writeTab: Int = tab
        Task {
            let result: L17LiveWriteResult = await provider.l17ProjectAction(action)
            // Never a local edit: the list is read again after every answer, and the message waits for that read.
            let rows: [L17LiveProject]? = await reread(writeTab)
            let check: L17ProjWrite.Reread = L17ProjWrite.check(rows, prefix: prefix, laneID: projectID)
            session.report(L17ProjWrite.verdict(result, reread: check, done: L17ProjWrite.doneCopy(prefix)))
            writing = false
        }
        return true
    }

    /// 另存为模板 (a confirmed `confirm-save-`) and 提交广场 (`live-market-submit-`) of a live row: one request at a time,
    /// success only from the server (or a read after an unclear answer); 提交广场 then reads 我的模板 again.
    /// Returns false when the pick is neither, or the row is not live.
    private func liveSave(_ dialogID: String) -> Bool {
        guard let data = L17ProjReview.data else { return false }
        let save: String = "confirm-save-"
        let market: String = "live-market-submit-"
        let isSave: Bool = dialogID.hasPrefix(save)
        guard isSave || dialogID.hasPrefix(market) else { return false }
        let laneID: String = String(dialogID.dropFirst(isSave ? save.count : market.count))
        guard let ref = L17LiveCache.projectRefs[laneID] else { return false }
        guard !writing else { return true }
        writing = true
        let writeTab: Int = tab
        Task {
            let result: L17LiveSaveResult
            let done: CheinCopy
            if isSave {
                result = await data.l17SaveAsTemplate(topicID: ref.id)
                done = L17Copy("已另存为主题模板", "Saved as a theme template")
            } else {
                result = await data.l17MarketSubmit(templateID: ref.id)
                done = L17Copy("已提交广场审核", "Submitted for Plaza review")
                _ = await reread(writeTab)
            }
            session.report(L17ProjSaveWords.copy(result, done: done))
            writing = false
        }
        return true
    }

    /// 取消主题并退款 of a live theme: the refund count first, then the red confirmation, then one cancel. Only a DONE
    /// answer reads the list again; a lost one offers 查回结果. Returns false when the pick is not one of its steps.
    private func liveTopicCancel(_ dialogID: String) -> Bool {
        guard let picked = L17ProjCancel.step(dialogID) else { return false }
        guard let data = L17ProjCancel.data, let ref = L17LiveCache.projectRefs[picked.laneID], ref.kind == "topic" else {
            session.report(L17ProjCancelWords.unsupported)
            return true
        }
        guard !writing else { return true }
        writing = true
        let writeTab: Int = tab
        let laneID: String = picked.laneID
        let title: CheinCopy = L17Data.project(laneID).title
        Task {
            switch picked.step {
            case .ask:
                let answer: L17TopicCancelAsk = await data.l17TopicCancelAsk(topicID: ref.id)
                writing = false
                if case .confirm(let count, let resumed) = answer {
                    session.ask(L17ProjCancelWords.confirmation(title: title, count: count, resumed: resumed, laneID: laneID))
                } else if let line: CheinCopy = L17ProjCancelWords.ask(answer) {
                    session.report(line)
                }
            case .send:
                let result: L17TopicCancelResult = await data.l17TopicCancel(topicID: ref.id)
                if case .done = result { _ = await reread(writeTab) }
                writing = false
                if case .unconfirmed = result {
                    session.ask(L17ProjCancelWords.unconfirmed(laneID: laneID))
                } else if let line: CheinCopy = L17ProjCancelWords.result(result) {
                    session.report(line)
                }
            }
        }
        return true
    }

    // MARK: dialogs

    private func handleDialog() {
        guard let id = session.dialogPick else { return }
        if let target = L17ProjReview.picked(id) {
            reviewTarget = target
            return
        }
        if liveTopicCancel(id) { return }
        if liveSave(id) { return }
        if liveWrite(id) { return }
        if id.hasPrefix("confirm-save-") {
            let projectID = String(id.dropFirst("confirm-save-".count))
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                if !session.savedTemplateIDs.contains(projectID) { session.savedTemplateIDs.append(projectID) }
            }
            session.report(L17Copy("已另存为主题模板", "Saved as a theme template"))
        } else if id.hasPrefix("confirm-withdraw-") {
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                session.statusOverride[String(id.dropFirst("confirm-withdraw-".count))] = "草稿"
            }
            session.report(L17Copy("已撤回，回到草稿", "Withdrawn, back to drafts"))
        } else if id.hasPrefix("confirm-off-") {
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                session.statusOverride[String(id.dropFirst("confirm-off-".count))] = "已下架"
            }
            session.report(L17Copy("操作成功", "Done"))
        } else if id.hasPrefix("confirm-cancel-") {
            let projectID = String(id.dropFirst("confirm-cancel-".count))
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                session.statusOverride[projectID] = "已取消"
            }
            let project = L17Data.project(projectID)
            session.report(project.kind == "activity" ? L17Copy("活动已取消", "Event canceled") : L17Copy("主题已取消", "Theme canceled"))
        } else if id.hasPrefix("confirm-delete-template-") {
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                session.removed.insert(String(id.dropFirst("confirm-delete-template-".count)))
            }
            session.report(L17Copy("节点玩法已删除", "Stop gameplay deleted"))
        } else if id.hasPrefix("confirm-delete-") {
            let projectID = String(id.dropFirst("confirm-delete-".count))
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                session.removed.insert(projectID)
            }
            let project = L17Data.project(projectID)
            session.report(project.kind == "activity" ? L17Copy("场次已删除", "Session deleted") : L17Copy("路线已删除", "Route deleted"))
        } else if id.hasPrefix("market-off-") {
            withAnimation(reduceMotion ? nil : CheinMotion.push) {
                session.market[String(id.dropFirst("market-off-".count))] = "off"
            }
            session.report(L17Copy("已从广场下架，可随时重新上架", "Removed from Plaza; you can relist anytime"))
        }
    }
}

// MARK: - live card writes

/// The reason of a refused write: the server's (or the app's own) sentence when a reader can use it, else our general
/// line. A Chinese sentence is for the Chinese page only; a code or a raw error never shows.
enum L17Reason {
    static func words(_ message: String?, else general: CheinCopy) -> CheinCopy {
        let text: String = (message ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let low: String = text.lowercased()
        guard !text.isEmpty, text.count <= 80, !low.contains("exception"), !low.contains("error") else { return general }
        if hasChinese(text) { return CheinCopy(zh: text, en: general.en) }
        guard let first = text.first, first.isUppercase, text.contains(" "), !text.contains("(") else { return general }
        return CheinCopy(zh: general.zh, en: text)
    }

    /// True when the text holds a CJK ideograph.
    static func hasChinese(_ text: String) -> Bool {
        text.unicodeScalars.contains { (scalar: Unicode.Scalar) -> Bool in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
    }
}

/// What a page says after a live card write, decided after the list was read again: only a server "done" or a re-read
/// that shows the change says done; a re-read with the old state says the write failed (with the server's own
/// sentence when it refused); a re-read that fails too says the result is not confirmed.
enum L17ProjWrite {
    /// What the re-read after the write shows.
    enum Reread: Equatable {
        /// The row has the wanted state (or is gone after 删除).
        case arrived
        /// The row still has the old state.
        case unchanged
        /// The re-read failed as well.
        case failed
    }

    static func verdict(_ result: L17LiveWriteResult, reread: Reread, done: CheinCopy) -> CheinCopy {
        if case .done = result { return done }
        switch reread {
        case .arrived:
            return done
        case .failed:
            return L17Copy("结果待确认", "Result not confirmed")
        case .unchanged:
            // Why it was refused, when the answer says so; else our general line.
            var reason: String?
            if case .failed(let message) = result { reason = message }
            return L17Reason.words(reason, else: L17Copy("操作失败，请重试", "Couldn't finish. Please try again"))
        }
    }

    /// Whether `row` (nil: no longer in the list) shows what the dialog `prefix` asked for.
    static func arrived(_ prefix: String, row: L17LiveProject?) -> Bool {
        switch prefix {
        case "confirm-delete-", "confirm-delete-template-":
            return row == nil
        case "live-on-":
            guard let row else { return false }
            return row.state != "offline"
        case "confirm-off-":
            return row?.state == "offline"
        case "live-market-on-":
            return row?.state == "running"
        case "market-off-":
            guard let row else { return false }
            return row.state != "running"
        case "confirm-cancel-":
            guard let row else { return true }
            return row.state == "cancelled" || row.stateText.contains("取消")
        default:
            return false
        }
    }

    /// The re-read of a load: the rows, or nil when it failed.
    static func reread(_ load: CheinLoad<[L17LiveProject]>) -> [L17LiveProject]? {
        switch load {
        case .loaded(let rows): return rows
        case .empty: return []
        case .failed, .loading: return nil
        }
    }

    static func check(_ rows: [L17LiveProject]?, prefix: String, laneID: String) -> Reread {
        guard let rows else { return .failed }
        let row: L17LiveProject? = rows.first { "live-\($0.kind)-\($0.id)" == laneID }
        return arrived(prefix, row: row) ? .arrived : .unchanged
    }

    /// The confirmed outcome of a dialog id prefix.
    static func doneCopy(_ prefix: String) -> CheinCopy {
        switch prefix {
        case "live-on-": return L17Copy("已上架", "Published")
        case "confirm-off-": return L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime")
        case "confirm-delete-", "confirm-delete-template-": return L17Copy("已删除", "Deleted")
        case "confirm-cancel-": return L17Copy("活动已取消", "Event canceled")
        case "market-off-": return L17Copy("已从广场下架", "Removed from Plaza")
        case "live-market-on-": return L17Copy("已上架广场", "Listed on Plaza")
        default: return L17Copy("操作成功", "Done")
        }
    }
}

// MARK: - card actions (prototype `opsFor`)

enum L17ProjOps {
    /// Where a tap on an event row goes. The publish form can't open an event the server holds, so a live one in review
    /// or turned down shows its 审核记录.
    enum EventTap: Equatable { case page(String), audit }

    static func eventTap(status: String, live: Bool) -> EventTap {
        guard status == "审核中" || status == "未通过" else { return .page("activity-detail") }
        return live ? .audit : .page("publish-activity")
    }

    @MainActor
    static func actions(for project: L17Project, session: Binding<L17Session>) -> [L17ProjAction] {
        actions(for: project, session: session, writes: L17Live.projectWrites, cancel: L17Live.cancelActivity,
                save: L17ProjReview.data?.l17SaveAsTemplateOpen ?? false, topicCancel: L17ProjCancel.open)
    }

    /// `writes`: the app's writer answers; `cancel`: 取消活动 may be sent (China, refund switch); `topicCancel`: 取消主题并退款
    /// may be sent (the same rule). A card with no action left has no ⋯ button and no long-press menu.
    static func actions(for project: L17Project, session: Binding<L17Session>, writes: Bool, cancel mayCancel: Bool,
                        save maySave: Bool = false, topicCancel mayCancelTopic: Bool = false) -> [L17ProjAction] {
        let id = project.id
        let activity = project.kind == "activity"
        let edit = L17ProjAction(id: "edit-\(id)", title: L17Copy("编辑", "Edit"), symbol: "pencil") {
            session.wrappedValue.go(activity ? "publish-activity" : "project-edit", params: ["id": id])
        }
        let audit = L17ProjAction(id: "audit-\(id)", title: L17Copy("审核记录", "Review history"), symbol: "clock") {
            MainActor.assumeIsolated { L17ProjReview.open(id, session: session) }
        }
        let delete = L17ProjAction(id: "delete-\(id)", title: L17Copy("删除", "Delete"), symbol: "trash", destructive: true) {
            session.wrappedValue.ask(deleteDialog(project))
        }
        let off = L17ProjAction(id: "off-\(id)", title: L17Copy("下架", "Unpublish"), symbol: "arrow.down.circle") {
            session.wrappedValue.ask(L17Dialog(
                title: L17Copy("下架「\(project.title.zh)」？", "Unpublish “\(project.title.en)”?"),
                message: L17Copy("下架后玩家看不到它，已售出的票不受影响，随时可以重新上架。", "Once unpublished, players can't see it; tickets already sold are unaffected, and you can republish anytime."),
                confirmTitle: L17Copy("下架", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "confirm-off-\(id)"
            ))
        }
        let on = L17ProjAction(id: "on-\(id)", title: L17Copy("上架", "Publish"), symbol: "arrow.up.circle") {
            // A live row goes through the page's writer (handleDialog), never a local status flip.
            if L17LiveCache.projectRefs[id] != nil {
                session.wrappedValue.dialogPick = "live-on-\(id)"
                session.wrappedValue.dialogTick += 1
                return
            }
            withAnimation(CheinMotion.push) {
                session.wrappedValue.statusOverride[id] = activity ? "报名中" : "进行中"
            }
            session.wrappedValue.report(L17Copy("操作成功", "Done"))
        }
        let save = L17ProjAction(id: "save-\(id)", title: L17Copy("另存为模板", "Save as template"), symbol: "square.on.square") {
            session.wrappedValue.ask(L17Dialog(
                title: L17Copy("另存为模板", "Save as template"),
                message: L17Copy("「\(project.title.zh)」会出现在主题模板货架上，其他人可以复制它作为草稿起点。", "“\(project.title.en)” will appear on the theme template shelf, where others can copy it as a starting draft."),
                confirmTitle: L17Copy("另存为模板", "Save as template"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "confirm-save-\(id)"
            ))
        }
        let cancel = L17ProjAction(
            id: "cancel-\(id)",
            title: activity ? L17Copy("取消活动", "Cancel event") : L17Copy("取消主题并退款", "Cancel theme and refund"),
            symbol: "xmark.circle",
            destructive: true
        ) {
            session.wrappedValue.ask(cancelDialog(project))
        }
        let applies = L17ProjAction(id: "applies-\(id)", title: L17Copy("收到的申请", "Received requests"), symbol: "tray") {
            session.wrappedValue.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: id))
        }
        let withdraw = L17ProjAction(id: "withdraw-\(id)", title: L17Copy("取消发布", "Unpublish"), symbol: "arrow.uturn.backward") {
            session.wrappedValue.ask(L17Dialog(
                title: L17Copy("取消发布「\(project.title.zh)」？", "Unpublish “\(project.title.en)”?"),
                message: L17Copy("撤回审核后回到草稿，可以继续编辑再提交。", "After withdrawing from review, it returns to draft. Keep editing, then resubmit."),
                confirmTitle: L17Copy("取消发布", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "confirm-withdraw-\(id)"
            ))
        }
        let all: [L17ProjAction]
        switch project.status {
        // The approved cards have no 编辑 here; a live event does, as in the mini-program.
        case "进行中" where activity && L17LiveCache.projectRefs[id] != nil: all = [edit, off, cancel]
        case "审核中" where activity && L17LiveCache.projectRefs[id] != nil: all = [edit, audit]
        case "进行中": all = project.acceptsApplications ? [applies, off, cancel, save] : [off, cancel, save]
        case "报名中": all = [edit, off, cancel]
        case "审核中": all = [withdraw, audit]
        case "草稿": all = [edit, delete]
        case "未通过": all = [edit, audit, delete]
        case "已下架": all = project.kind == "topic" ? [edit, on, save, audit, delete] : [edit, on, audit, delete]
        case "已取消": all = [delete]
        default: all = []
        }
        guard let ref = L17LiveCache.projectRefs[id] else { return all }
        return live(all, kind: ref.kind, serverID: ref.id, sold: project.signupsKnown && project.signups > 0, writes: writes, cancel: mayCancel,
                    save: maySave, topicCancel: mayCancelTopic, session: session)
    }

    /// A live card offers only what reaches the server: 上架 / 下架 / 删除 / 取消活动 while the app has a writer; 另存为模板
    /// where the app can send it (`save`, China host); 取消主题并退款 where it may be sent (`topicCancel`); 撤回审核 has no writer;
    /// 收到的申请 is the merchant's page (a host sees no permission there);
    /// 编辑 opens the route's own edit (`project-edit?topicId=`, #931) or the event in 发布活动; an event with sign-ups is
    /// not edited (mini-program 我的项目), and an account without event publishing has no 编辑 either.
    static func live(_ all: [L17ProjAction], kind: String, serverID: Int, sold: Bool, writes: Bool, cancel: Bool,
                     save: Bool = false, topicCancel: Bool = false, session: Binding<L17Session>) -> [L17ProjAction] {
        all.compactMap { (action: L17ProjAction) -> L17ProjAction? in
            let name: String = action.id.components(separatedBy: "-").first ?? ""
            switch name {
            case "edit":
                var opened: L17ProjAction = action
                if kind == "activity" {
                    guard writes, CheinSessionPage.activityPublishShown else { return nil }
                    opened.run = {
                        if sold {
                            session.wrappedValue.report(L17Copy("已有人买票，不能再改这场活动", "Tickets are sold, so this event can't be edited"))
                        } else {
                            session.wrappedValue.go("publish-activity", params: ["activityId": String(serverID)])
                        }
                    }
                    return opened
                }
                guard kind == "topic" else { return nil }
                opened.run = { session.wrappedValue.go("project-edit", params: ["id": "live-topic-\(serverID)", "topicId": String(serverID)]) }
                return opened
            case "audit": return action
            // 另存为模板: the confirm goes to the page's writer (`confirm-save-`), which reads before a second try.
            case "save": return save && kind == "topic" ? action : nil
            case "off", "on", "delete": return writes ? action : nil
            // 取消活动: only where it may be sent (signed in, China, reviewed host, refund switch). QA-558: the event page
            // cancels it. Its form reads who would be refunded, asks for the reason, and names no refund on a free event.
            case "cancel":
                // 取消主题并退款: the page asks the server for the refund count first (`L17ProjCancel`).
                if kind == "topic" {
                    guard topicCancel else { return nil }
                    var asked: L17ProjAction = action
                    asked.run = {
                        session.wrappedValue.dialogPick = L17ProjCancel.ask + "live-topic-\(serverID)"
                        session.wrappedValue.dialogTick += 1
                    }
                    return asked
                }
                guard cancel, kind == "activity" else { return nil }
                var opened: L17ProjAction = action
                opened.run = { session.wrappedValue.go("activity-detail", params: ["id": String(serverID), "cancel": "1"]) }
                return opened
            default: return nil
            }
        }
    }

    static func deleteDialog(_ project: L17Project) -> L17Dialog {
        let activity = project.kind == "activity"
        return L17Dialog(
            title: activity
                ? L17Copy("删除场次「\(project.title.zh)」？", "Delete session “\(project.title.en)”?")
                : L17Copy("删除路线「\(project.title.zh)」？", "Delete route “\(project.title.en)”?"),
            message: activity
                ? L17Copy("只是想停止售卖的话，下架就够了。这一场的时间、名额和报名记录会一起删掉，此操作不可撤销。", "If you only want to stop selling, unlisting is enough. This session's time, spots, and sign-up records will be deleted together. This can't be undone.")
                : L17Copy("只是想让它不再出现在列表里的话，下架就够了。路线下的节点、玩法配置和已排的场次会一起删掉，此操作不可撤销。", "If you just want it out of the list, unlisting is enough. Nodes, game settings, and scheduled sessions under the route will be deleted together. This can't be undone."),
            confirmTitle: activity ? L17Copy("删除场次", "Delete session") : L17Copy("删除路线", "Delete route"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "confirm-delete-\(project.id)"
        )
    }

    static func cancelDialog(_ project: L17Project) -> L17Dialog {
        let sold = project.sold > 0 ? project.sold : project.signups
        let activity = project.kind == "activity"
        // No count from the server: the message names no number (never 0).
        let known: Bool = project.signupsKnown || project.sold > 0
        return L17Dialog(
            title: activity
                ? L17Copy("取消这场活动并退款？", "Cancel this event and refund?")
                : L17Copy("取消「\(project.title.zh)」并退款？", "Cancel “\(project.title.en)” and refund?"),
            message: activity
                ? (known
                    ? L17Copy("将给 \(sold) 位已付款玩家全额退款，不可撤销。活动同时下架。", "\(sold) paid players will be fully refunded. This can't be undone. The event is also unpublished.")
                    : L17Copy("将给已付款玩家全额退款，不可撤销。活动同时下架。", "Paid players will be fully refunded. This can't be undone. The event is also unpublished."))
                : (known
                    ? L17Copy("将给 \(sold) 位已付款玩家全额退款，不可撤销。主题同时停售，名下场次一并取消。", "\(sold) paid players will be fully refunded. This can't be undone. The theme is also taken off sale and its sessions are canceled.")
                    : L17Copy("将给已付款玩家全额退款，不可撤销。主题同时停售，名下场次一并取消。", "Paid players will be fully refunded. This can't be undone. The theme is also taken off sale and its sessions are canceled.")),
            confirmTitle: L17Copy("取消并退款", "Cancel and refund"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "confirm-cancel-\(project.id)"
        )
    }

    /// project-detail's status from the row's: the approved page knows the on-sale and unlisted ones (anything else reads
    /// 进行中 there); a live row keeps its own (已结束, 未开始, 状态未知), never 售票中 for a route that is not on sale.
    static func detailStatus(base: String, live: Bool) -> String {
        if ["进行中", "报名中", "已上架", "已下架"].contains(base) { return base }
        return live ? base : "进行中"
    }

    /// Prototype `PSTATE`: a topic card opens project-detail in the state that matches its status.
    static func detailState(for status: String) -> String? {
        switch status {
        case "审核中": return "review"
        case "未通过": return "rejected"
        case "草稿": return "draft"
        default: return nil
        }
    }

    /// `api/project/my` carries no review reason.
    static let liveRejectReason = L17Copy("请查看平台通知，修改后重新提交", "Check the platform notice, then edit and resubmit")

    /// A live project's review history: its current review step only (the read has no review timestamps).
    static func liveAuditRows(status: String, reason: CheinCopy) -> [L17ProjTimelineItem] {
        switch status {
        case "草稿":
            return []
        case "未通过":
            return [L17ProjTimelineItem(tone: CheinColor.destructive, title: L17Copy("审核未通过", "Not approved"), detail: reason)]
        case "审核中":
            return [L17ProjTimelineItem(tone: CheinColor.warning, title: L17Copy("等待平台审核", "Awaiting platform review"), detail: L17Copy("通常 1 个工作日内完成", "Usually done within 1 business day"))]
        default:
            return [L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("平台审核通过", "Platform review passed"), detail: L17StatusCopy(status))]
        }
    }
}

// MARK: - project card

/// `R.dot` colours of a project status (proto `ST_C`).
func L17ProjStatusTone(_ status: String) -> Color {
    switch status {
    case "进行中", "报名中", "已上架", "通过": return CheinColor.success
    case "审核中": return CheinColor.warning
    case "未通过": return CheinColor.destructive
    case "招募中": return CheinColor.accent
    default: return CheinColor.textTertiary
    }
}

/// zzz-r2-1219f-a.js my-projects `card`: an `.r2-row` in the tab's grouped card — 44 pt thumb, title, status dot ·
/// address (or date), and the ··· menu when the status has actions (chevron otherwise). Long-press opens the same
/// actions; swipe left deletes where 删除 is one of them.
struct L17ProjectCard: View {
    let project: L17Project
    @Binding var session: L17Session
    var line: Bool = false
    var onSwipeDelete: (() -> Void)? = nil

    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    /// `hs-addr`: the map apps on this phone and 复制地址, as home-feed and the event page offer them.
    @State private var mapChoice = false
    @State private var mapApps: [CheinMapApp] = [.apple]

    private var actions: [L17ProjAction] {
        project.invite ? [] : L17ProjOps.actions(for: project, session: $session)
    }

    /// 在地图中打开 opens the map-app choice for the project's address (not the roam map, which cannot search it).
    private var liftActions: [L17ProjAction] {
        guard let address = project.address, CheinMapApp.usable(address.text(lang)) != nil else { return actions }
        return actions + [L17ProjAction(id: "map-\(project.id)", title: L17Copy("在地图中打开", "Open in Maps"), symbol: "map") {
            mapApps = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed()
            mapChoice = true
        }]
    }

    private var mapActions: [CheinPopupAction] {
        let place: String = project.address?.text(lang) ?? ""
        let name: String = project.title.text(lang)
        var rows: [CheinPopupAction] = mapApps.map { app in
            CheinPopupAction(app.title.text(lang)) {
                Task { @MainActor in
                    guard await !app.open(name: name, address: place) else { return }
                    session.report(app.failure)
                }
            }
        }
        if let address = CheinMapApp.usable(place) {
            rows.append(CheinPopupAction(L17Copy("复制地址", "Copy address").text(lang)) {
                CheinShareTargets.copy(address)
                session.report(L17Copy("地址已复制", "Address copied"))
            })
        }
        return rows
    }

    private var canSwipeDelete: Bool {
        onSwipeDelete != nil && actions.contains { $0.id.hasPrefix("delete-") }
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: open) { face }
                .buttonStyle(L17ProjRowPress())
            if !actions.isEmpty {
                L17ProjRowMenu(title: project.title, actions: actions)
                    .padding(.trailing, L17ProjRowMetric.rowPadding - 4)
            }
        }
        .background(CheinColor.surface)
        .overlay(alignment: .top) {
            if line { L17ProjRowLine() }
        }
        .contentShape(Rectangle())
        .modifier(L17ProjLift(actions: liftActions))
        .modifier(L17ProjSwipe(enabled: canSwipeDelete, title: L17Copy("删除", "Delete"), square: true, onDelete: { onSwipeDelete?() }))
        .cheinActions(project.title.text(lang), message: project.address?.text(lang), isPresented: $mapChoice, actions: mapActions)
    }

    private var face: some View {
        HStack(spacing: L17ProjRowMetric.gap) {
            L17ProjThumb(symbol: project.symbol, picture: project.cover)
            VStack(alignment: .leading, spacing: 3) {
                Text(project.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l17OneLine()
                HStack(spacing: 6) {
                    if project.invite {
                        L17Text(L17Copy("受邀", "Invited"), style: .subhead, color: CheinColor.textSecondary)
                        separator
                    }
                    L17ProjStatusDot(title: L17StatusCopy(project.status), tone: L17ProjStatusTone(project.status), live: pending)
                        .contentTransition(.opacity)
                        .animation(CheinMotion.push, value: project.status)
                    if !subline.isEmpty {
                        separator
                        Text(subline)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .l17OneLine()
                    }
                }
                .l17OneLine()
                if project.status == "未通过", let reason = project.reason {
                    L17Text(L17Copy("审核意见：\(reason.zh)", "Review comments: \(reason.en)"), style: .footnote, color: CheinColor.destructive)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if actions.isEmpty { L17ProjChevron() }
        }
        .padding(.vertical, 12)
        .padding(.leading, L17ProjRowMetric.rowPadding)
        .padding(.trailing, actions.isEmpty ? L17ProjRowMetric.rowPadding : L17Metric.tight)
        .frame(maxWidth: .infinity, minHeight: L17ProjRowMetric.rowHeight, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var separator: some View {
        Text(verbatim: "·")
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textTertiary)
            .accessibilityHidden(true)
    }

    /// proto `card`: `sub = addr || when || meta || bot`; an invite says it is waiting.
    private var subline: String {
        if project.invite { return L17Copy("待接受邀请", "Awaiting invite acceptance").text(lang) }
        if let address = project.address, !address.text(lang).isEmpty { return address.text(lang) }
        return project.when.text(lang)
    }

    /// proto `pend`: the statuses that still need the host carry the soft halo.
    private var pending: Bool {
        project.status == "未通过" || project.status == "草稿" || project.status == "审核中"
    }

    private func open() {
        if project.invite {
            session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: project.id))
        } else if project.kind == "activity" {
            // A live row carries its server id to the owning lane's page.
            let ref: (kind: String, id: Int)? = L17LiveCache.projectRefs[project.id]
            switch L17ProjOps.eventTap(status: project.status, live: ref != nil) {
            case .audit: L17ProjReview.open(project.id, session: $session)
            case .page(let page): session.go(page, params: ref.map { ["id": String($0.id)] } ?? [:])
            }
        } else {
            L17ProjHandoff.projectID = project.id
            L17ProjHandoff.status = project.status
            if L17LiveCache.projectRefs[project.id] != nil {
                session.go("project-detail", params: ["id": project.id])
            } else {
                session.go("project-detail")
            }
        }
    }
}

// MARK: - template card

/// zzz-r2-1219f-a.js my-projects `card` for a node game: the `.r2-row` (thumb, title, status dot · 广场 state) and
/// its `.r2a-ops` tinted buttons under the text column.
struct L17TemplateCard: View {
    let project: L17Project
    @Binding var session: L17Session
    var line: Bool = false
    var onSwipeDelete: (() -> Void)? = nil

    @Environment(\.cheinLang) private var lang

    private var market: String { session.market[project.id] ?? project.market }

    private var shortStatus: String { project.shortStatus.zh.isEmpty ? project.status : project.shortStatus.zh }

    /// A live template: no 编辑 (the editor opens without the template), and no write while the app has no writer
    /// (or the account is signed out).
    private var liveRow: Bool { L17LiveCache.projectRefs[project.id] != nil }
    private var writes: Bool { !liveRow || L17Live.projectWrites }

    /// 提交广场 of a live template: approved and not on the plaza (or sent back), and the app can send it.
    private var liveSubmit: Bool {
        guard let ref = L17LiveCache.projectRefs[project.id], ref.kind == "template" else { return false }
        return L17ProjReview.data?.l17MarketSubmitOffered(templateID: ref.id) == true
    }

    /// A live template the server keeps a review record for (turned down).
    private var liveReview: Bool { liveRow && L17ProjReview.target(project.id) != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: open) { header }
                .buttonStyle(L17ProjRowPress())
            ops
                .padding(.leading, L17ProjRowMetric.lineInset)
                .padding(.trailing, L17ProjRowMetric.rowPadding)
                .padding(.bottom, CheinRadius.xs)
        }
        .background(CheinColor.surface)
        .overlay(alignment: .top) {
            if line { L17ProjRowLine() }
        }
        .modifier(L17ProjLift(actions: liftActions))
        .modifier(L17ProjSwipe(enabled: onSwipeDelete != nil && writes, title: L17Copy("删除", "Delete"), square: true, onDelete: { onSwipeDelete?() }))
    }

    private var header: some View {
        HStack(spacing: L17ProjRowMetric.gap) {
            L17ProjThumb(symbol: project.symbol, picture: project.cover)
            VStack(alignment: .leading, spacing: 3) {
                Text(project.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l17OneLine()
                HStack(spacing: 6) {
                    L17ProjStatusDot(title: L17StatusCopy(shortStatus), tone: L17ProjStatusTone(shortStatus))
                    Text(verbatim: "·")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                    Text(L17MarketCopy(market).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l17OneLine()
                        .contentTransition(.opacity)
                        .animation(CheinMotion.push, value: market)
                }
                // `api/project/my` sends no uses or minutes: a live row leaves the line out (never 0).
                if !liveRow {
                    L17Text(L17Copy("\(project.uses) 次引用 · \(project.minutes) 分钟", "\(project.uses) uses · \(project.minutes) min"), style: .footnote, color: CheinColor.textTertiary)
                        .monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            L17ProjChevron()
        }
        .padding(.top, 12)
        .padding(.bottom, CheinRadius.xs)
        .padding(.horizontal, L17ProjRowMetric.rowPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var ops: some View {
        L17ProjFlow(spacing: L17Metric.tight) {
            // A live 提交广场 goes to the page's writer (`live-market-submit-`); 撤回审核 has no writer: sample only.
            if liveSubmit {
                op(L17Copy("提交广场", "Submit to Plaza"), label: L17Copy("把\(project.title.zh)提交广场审核", "Submit \(project.title.en) for Plaza review")) {
                    session.dialogPick = "live-market-submit-\(project.id)"
                    session.dialogTick += 1
                }
            }
            if writes {
            if market == "none" && !liveRow {
                busyOp(L17Copy("提交广场", "Submit to Plaza")) {
                    setMarket("review", L17Copy("已提交广场审核", "Submitted for Plaza review"))
                }
            }
            if market == "on" {
                op(L17Copy("从广场下架", "Remove from gallery")) { askOff() }
            }
            if market == "off" {
                busyOp(L17Copy("重新上架", "Relist")) {
                    setMarket("on", L17Copy("已上架广场", "Listed on Plaza"))
                }
            }
            if market == "review" && !liveRow {
                busyOp(L17Copy("撤回审核", "Withdraw from review")) {
                    setMarket("none", L17Copy("已撤回广场审核，可重新提交", "Plaza review withdrawn; you can resubmit"))
                }
            }
            }
            if market != "none" || liveReview {
                op(L17Copy("审核记录", "Review history"), label: L17Copy("查看\(project.title.zh)的审核记录", "View \(project.title.en)’s review history")) {
                    L17ProjReview.open(project.id, session: $session)
                }
            }
            if !liveRow {
                op(L17Copy("编辑", "Edit"), label: L17Copy("编辑\(project.title.zh)", "Edit \(project.title.en)")) {
                    session.go("template-editor")
                }
            }
            if writes {
                op(L17Copy("删除", "Delete"), destructive: true, label: L17Copy("删除\(project.title.zh)", "Delete \(project.title.en)")) {
                    askDelete()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var liftActions: [L17ProjAction] {
        var list: [L17ProjAction] = []
        if market == "on" && writes {
            list.append(L17ProjAction(id: "off", title: L17Copy("从广场下架", "Remove from gallery"), symbol: "arrow.down.circle") { askOff() })
        }
        if market != "none" || liveReview {
            list.append(L17ProjAction(id: "audit", title: L17Copy("审核记录", "Review history"), symbol: "clock") { L17ProjReview.open(project.id, session: $session) })
        }
        if !liveRow {
            list.append(L17ProjAction(id: "edit", title: L17Copy("编辑", "Edit"), symbol: "pencil") { session.go("template-editor") })
        }
        if writes {
            list.append(L17ProjAction(id: "delete", title: L17Copy("删除", "Delete"), symbol: "trash", destructive: true) { askDelete() })
        }
        return list
    }

    /// projects.js tplCard: push template-detail { id: 'g1', mine: p.id } (normal state, game g1).
    private func open() {
        // A live template opens its own detail (`live-template-<id>` → `api/template/info`).
        if let ref = L17LiveCache.projectRefs[project.id] {
            guard ref.kind == "template" else {
                L17TplHandoff.gameID = project.id
                session.go("template-detail", params: ["id": project.id], state: "mine")
                return
            }
            // My own template: the state its status belongs to (已下架 offers 重新上架).
            let laneID: String = L17Live.openOwnTemplate(id: ref.id, title: project.title)
            let state: String? = project.status == "已下架" ? "offline" : project.status == "未通过" ? "rejected" : nil
            L17TplHandoff.gameID = laneID
            session.go("template-detail", params: ["id": laneID], state: L17Live.ownTemplateState(state))
            return
        }
        L17TplHandoff.gameID = "g1"
        session.go("template-detail")
    }

    private func setMarket(_ next: String, _ outcome: CheinCopy) {
        if L17LiveCache.projectRefs[project.id] != nil {
            session.dialogPick = "live-market-\(next)-\(project.id)"
            session.dialogTick += 1
            return
        }
        withAnimation(CheinMotion.push) { session.market[project.id] = next }
        session.report(outcome)
    }

    private func askOff() {
        session.ask(L17Dialog(
            title: L17Copy("从广场下架", "Remove from gallery"),
            message: L17Copy("下架后，其他人不能再从广场选用「\(project.title.zh)」。", "Once unpublished, others can no longer pick “\(project.title.en)”."),
            confirmTitle: L17Copy("下架", "Unpublish"),
            cancelTitle: L17Copy("取消", "Cancel"),
            confirmID: "market-off-\(project.id)"
        ))
    }

    private func askDelete() {
        session.ask(L17Dialog(
            title: L17Copy("删除节点玩法「\(project.title.zh)」？", "Delete node game “\(project.title.en)”?"),
            message: L17Copy("只是不想让别人再用的话，从玩法库下架就够了。已经引用了这个玩法的节点不受影响，此操作不可撤销。", "If you just don't want others using it, unlisting from the game library is enough. Nodes already using this game aren't affected. This can't be undone."),
            confirmTitle: L17Copy("删除玩法", "Delete game"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "confirm-delete-template-\(project.id)"
        ))
    }

    private func op(_ title: CheinCopy, destructive: Bool = false, label: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L17ProjOpFace(title: title, destructive: destructive)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text((label ?? title).text(lang)))
    }

    private func busyOp(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        L17ProjBusyButton(action: action) { busy in
            L17ProjOpFace(title: title, busy: busy)
        }
        .accessibilityLabel(Text(title.text(lang)))
    }
}

// MARK: - project-detail

/// One step of the 进度 card. `phase`: 0 = not yet, 1 = now, 2 = done.
struct L17ProjStep {
    var title: CheinCopy
    var phase: Int
    var link: CheinCopy?
    var action: (() -> Void)?
    var subs: [L17ProjStepSub] = []
}

struct L17ProjStepSub {
    var text: CheinCopy
    var done: Bool
    var linkTitle: CheinCopy?
    var action: (() -> Void)?
}

struct L17ProjectDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinPushedPage) private var pushed
    @State private var rulesOpen = false
    @State private var titleInBar = false
    @State private var projectID: String
    @State private var baseStatus: String?
    /// A 下架 / 上架 is on its way: the menu takes no tap until the answer and the re-read are in.
    @State private var writing = false
    /// Live read for a `live-<kind>-<id>` row (`api/project/my`, the old list's reader): loading / normal / no-permission / error.
    @State private var livePhase = "loading"
    /// Counts the reads that landed, so a new title is drawn although the phase stays the same (QA-492).
    @State private var rowsRead = 0
    /// The page was shown before: coming back (from 编辑) reads the project again.
    @State private var shownBefore = false
    /// 审核记录 as the server keeps it (`L17ProjReviewSheet`), for a live row that has one.
    @State private var reviewTarget: L17ProjReviewTarget?

    init(session: Binding<L17Session>) {
        _session = session
        // proto `proj(params.id || 'pj1')`: the pushed id wins, then the my-projects card handoff.
        _projectID = State(initialValue: session.wrappedValue.params["id"] ?? L17ProjHandoff.projectID ?? "pj1")
        _baseStatus = State(initialValue: L17ProjHandoff.status)
    }

    private var project: L17Project {
        _ = rowsRead
        return L17Data.project(projectID)
    }

    /// Kind and server id of a live row (`live-topic-12`).
    private var liveRef: (kind: String, id: Int)? {
        if let ref = L17LiveCache.projectRefs[projectID] { return ref }
        let parts = projectID.split(separator: "-")
        guard parts.count == 3, parts[0] == "live", let id = Int(parts[2]) else { return nil }
        return (String(parts[1]), id)
    }

    /// True for a live row while a provider is registered: prototype-only sections (registrant names, review
    /// timeline, stop progress) are hidden and counts come from the row.
    private var liveMode: Bool { liveRef != nil && L17Live.isLive }

    private var phase: String {
        // Live with a prototype id (no server row): never draw the sample project as the player's own.
        if L17Live.isLive, !liveMode, ["normal", "review", "rejected", "draft"].contains(session.pageState) { return "no-permission" }
        guard liveMode, ["normal", "review", "rejected", "draft"].contains(session.pageState) else { return session.pageState }
        return livePhase == "normal" ? session.pageState : livePhase
    }

    private var soldCount: Int { liveMode ? project.signups : regs.count }

    /// Player view of this project: the live topic id, else the prototype topic.
    private var playerTopicID: String {
        if let ref = liveRef, ref.kind == "topic" { return String(ref.id) }
        return "t1"
    }

    private func load() async {
        guard liveMode, let ref = liveRef, let provider = L17Live.provider else { return }
        guard provider.l17SignedIn else { livePhase = "no-permission"; return }
        if L17LiveCache.projects[ref.kind] == nil {
            livePhase = "loading"
            switch await provider.l17MyProjects(kind: ref.kind) {
            case .loaded(let rows):
                L17LiveCache.projects[ref.kind] = rows.map { L17Live.project($0) }
                for row in rows { L17LiveCache.projectRefs["live-\(row.kind)-\(row.id)"] = (row.kind, row.id) }
            case .empty:
                L17LiveCache.projects[ref.kind] = []
            case .failed:
                livePhase = "error"
                return
            case .loading:
                return
            }
        }
        let found = (L17LiveCache.projects[ref.kind] ?? []).first(where: { $0.id == projectID })
        guard let found else { livePhase = "no-permission"; return }
        // Also back to normal: a draft that was just published no longer reads 草稿.
        let state: String = L17ProjOps.detailState(for: found.status) ?? "normal"
        if ["normal", "review", "rejected", "draft"].contains(session.pageState), session.pageState != state {
            session.pageState = state
        }
        baseStatus = found.status
        livePhase = "normal"
        rowsRead += 1
    }

    /// Pull to refresh: the project's tab is read again while the page stays; a failed read keeps what is shown.
    private func refresh() async {
        guard liveMode, let ref = liveRef, let provider = L17Live.provider else { return }
        guard provider.l17SignedIn else { livePhase = "no-permission"; return }
        let result: CheinLoad<[L17LiveProject]> = await provider.l17MyProjects(kind: ref.kind)
        switch result {
        case .loaded(let rows):
            L17LiveCache.projects[ref.kind] = rows.map { L17Live.project($0) }
            for row in rows { L17LiveCache.projectRefs["live-\(row.kind)-\(row.id)"] = (row.kind, row.id) }
        case .empty:
            L17LiveCache.projects[ref.kind] = []
        case .failed(let message):
            // A connection or server failure keeps the page; signed out changes it as the first read does.
            if L17Refresh.keeps(message) { session.report(L17Refresh.failed) } else { livePhase = "error" }
            return
        case .loading:
            return
        }
        await load()
    }

    private var status: String {
        switch session.pageState {
        case "review": return "审核中"
        case "rejected": return "未通过"
        case "draft": return "草稿"
        case "empty": return "进行中"
        default:
            return L17ProjOps.detailStatus(base: baseStatus ?? project.status, live: liveMode)
        }
    }

    private var live: Bool { status == "进行中" || status == "已下架" }
    private var regs: [(String, CheinCopy, CheinCopy, CheinCopy, String)] {
        (liveMode || session.pageState == "empty" || status != "进行中") ? [] : L17Data.regs
    }

    var body: some View {
        Group {
            if phase == "loading" {
                loadingView
            } else if phase == "error" {
                VStack(alignment: .leading, spacing: 0) {
                    L17ProjStateBox.failure(L17Copy("项目没能加载", "Couldn’t load this project")) {
                        if liveMode {
                            L17LiveCache.projects[liveRef?.kind ?? ""] = nil
                            Task { await load() }
                        } else {
                            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" }
                        }
                    }
                    Spacer(minLength: 0)
                }
            } else if phase == "no-permission" {
                // A shared link or a removed co-host opens a project that is not theirs to manage.
                VStack(alignment: .leading, spacing: 0) {
                    L17Cuv.noPermission(L17Copy("这个项目不属于你", "This project isn’t yours")) { session.go("me") }
                    Spacer(minLength: 0)
                }
            } else {
                detail
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // proto r2 detail shell states: no title in the bar, share and ··· stay (12-21 pairs).
        .navigationTitle(showsContent ? project.title.text(lang) : "")
        .l17InlineTitle()
        .toolbar { toolbarItems }
        .l17HidesTabBar()
        .onAppear(perform: adoptHandoff)
        .task {
            if shownBefore, livePhase == "normal" { await refresh() } else { shownBefore = true; await load() }
        }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
        .sheet(item: $reviewTarget) { (target: L17ProjReviewTarget) in L17ProjReviewSheet(target: target) }
    }

    /// System toolbar: the lane back (a pushed page has the system back), share and ···; the inline title arrives
    /// once the serif hero title has scrolled under the bar.
    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if !pushed {
            ToolbarItem(placement: .l17Lead) { L17BackButton() }
        }
        if showsContent {
            ToolbarItem(placement: .principal) {
                Text(project.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .opacity(titleInBar ? 1 : 0)
                    .animation(reduceMotion ? nil : CheinMotion.glass, value: titleInBar)
                    .accessibilityHidden(!titleInBar)
            }
        }
        if canShare {
            ToolbarItem(placement: .l17Trail) {
                L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享", "Share")) {
                    session.show(.share(shareText, friend: liveShare))
                }
            }
        }
        // Live: no menu over a project that is not shown (加载失败, 这个项目不属于你).
        if (showsContent || !L17Live.isLive) && !moreActions.isEmpty {
            ToolbarItem(placement: .l17Trail) {
                L17ProjMenu(actions: moreActions)
                    .disabled(writing)
            }
        }
    }

    private var showsContent: Bool { !["loading", "error", "no-permission"].contains(phase) }

    private func adoptHandoff() {
        guard let handed = L17ProjHandoff.status else { return }
        L17ProjHandoff.projectID = nil
        L17ProjHandoff.status = nil
        if session.pageState == "normal", let state = L17ProjOps.detailState(for: handed) {
            session.pageState = state
        }
    }

    /// `R.skeleton('detail')`: hero, title bar, line and a three-row card.
    private var loadingView: some View {
        VStack(spacing: 0) {
            L17R2Skeleton(kind: .detail)
            Spacer(minLength: 0)
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                    .padding(.top, L17Metric.tight)
                    .l17ProjRise(0)
                banner
                    .padding(.top, 20)
                    .l17ProjRise(1)
                // A row with only 更多 (a live route) repeats the bar's menu: no row and no gap then.
                if L17ProjTools.drawsRow(tools) {
                    quickActions
                        .padding(.top, 26)
                        .l17ProjRise(2)
                }
                metrics.l17ProjRise(3)
                if !liveMode {
                    signups.l17ProjRise(4)
                    progress.l17ProjRise(5)
                    auditPreview.l17ProjRise(6)
                }
                if !liveMode || livePlayerPage != nil {
                    playerRow
                        .padding(.top, 28)
                        .l17ProjRise(7)
                }
                if !(liveMode && status == "已结束") {
                    rules
                        .padding(.horizontal, L17Metric.inset)
                        .padding(.top, L17Metric.stack)
                }
                Color.clear.frame(height: L17Metric.block)
            }
            .animation(reduceMotion ? nil : CheinMotion.push, value: status)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(L17ProjScrollKey.space)).minY } action: { y in
                let next = -y > 380
                if next != titleInBar { titleInBar = next }
            }
        }
        .coordinateSpace(.named(L17ProjScrollKey.space))
        .refreshable { await refresh() }
        .l17BottomBar(overlapping: 10) {
            if hasPrimary {
                primary
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
            }
        }
    }

    /// proto zzz-r2-1219f-a.js `TOPIC_SEAL` rule: the seal stamps the first character of the title.
    private var seal: String { String(project.title.zh.prefix(1)) }

    /// `R.hero`: the perforated stamp cover (5:4) with the 54 pt seal over its lower-right corner, the kicker,
    /// the 32 pt serif title and the status line (dot opens the review history, then the opening hours).
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            CheinPaperStamp {
                Color.clear
                    .aspectRatio(5 / 4, contentMode: .fit)
                    .overlay {
                        if let picture = project.cover, picture.hasPrefix("https://"), let url = URL(string: picture) {
                            // A live row's server cover; the dark tile while it loads or when it fails.
                            CheinRemotePicture(url: url) { (_: CheinPictureState) in
                                coverTile
                            }
                        } else if let path = L17Pic.usable(project.cover) {
                            CheinPicture(path)
                        } else {
                            coverTile
                        }
                    }
            }
            .overlay(alignment: .bottomTrailing) {
                CheinPaperSeal(seal, size: 54, angle: -7)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                    .offset(x: 6, y: 18)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 22)
            L17Text(liveMode ? L17Copy("主办", "Organizer") : L17Copy("主办 · 城市定向", "Organizer · City Orienteering"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                .padding(.bottom, 6)
            Text(project.title.text(lang))
                .font(.cheinSerif(32, relativeTo: .largeTitle))
                .tracking(0.5)
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            statusLine
                .padding(.top, 4)
        }
        .padding(.horizontal, L17Metric.inset)
    }

    /// No cover: a quiet dark tile in the stamp, square like a picture, the symbol in a readable grey. (`L17Mark`'s
    /// translucent fill reads as a bright grey box over the stamp's light paper.)
    private var coverTile: some View {
        ZStack {
            CheinColor.raised
            L17Icon(name: project.symbol, style: .largeTitle, color: CheinColor.textSecondary)
        }
        .accessibilityHidden(true)
    }

    private var statusLine: some View {
        HStack(spacing: L17Metric.stack) {
            Button(action: { L17ProjReview.open(project.id, session: $session) }) {
                L17ProjStatusDot(title: statusText, tone: dot)
                    .contentTransition(.opacity)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("状态：\(statusText.zh)，查看审核记录", "Status: \(statusText.en), review history").text(lang)))
            L17Text(hours, style: .subhead, color: CheinColor.textSecondary)
                .l17OneLine()
            Spacer(minLength: 0)
        }
    }

    private var hours: CheinCopy {
        project.when.zh.isEmpty ? L17Copy("开放时间待定", "Opening hours TBD") : project.when
    }

    private var rejectReason: CheinCopy {
        if liveMode { return project.reason ?? L17ProjOps.liveRejectReason }
        return L17Data.project("pj4").reason ?? L17Copy("封面图包含第三方商标，请替换后重新提交", "The cover image contains a third-party trademark. Please replace it and resubmit")
    }

    private var statusText: CheinCopy {
        switch status {
        // QA-583: a live row says what the server says (进行中); a free route sells nothing.
        case "进行中" where !liveMode: return L17Copy("售票中", "On sale")
        case "审核中": return L17Copy("待审核", "Pending review")
        case "未通过": return L17Copy("审核未通过", "Not approved")
        case "草稿": return L17Copy("草稿", "Drafts")
        case "已下架": return L17Copy("已下架", "Unlisted")
        default: return L17StatusCopy(status)
        }
    }

    private var dot: Color {
        switch status {
        case "审核中": return CheinColor.warning
        case "未通过": return CheinColor.destructive
        case "进行中", "报名中", "已上架": return CheinColor.success
        default: return CheinColor.textTertiary
        }
    }

    /// The status banner as an `R.list` row: tinted tile, what is going on, one tinted action.
    @ViewBuilder
    private var banner: some View {
        if status == "审核中" {
            bannerRow("clock.fill", tone: CheinColor.warning, title: L17Copy("平台审核中 · 约 1 个工作日", "In review · about 1 working day"), detail: nil, action: L17Copy("查看", "View")) {
                L17ProjReview.open(project.id, session: $session)
            }
        } else if status == "未通过" {
            // A live row appeals from the server's record when the app has it; otherwise the action reads 查看.
            bannerRow("exclamationmark.triangle.fill", tone: CheinColor.destructive, title: L17Copy("审核未通过", "Not approved"), detail: rejectReason, action: liveMode && L17ProjReview.target(project.id) == nil ? L17Copy("查看", "View") : L17Copy("申诉", "Appeal")) {
                L17ProjReview.open(project.id, session: $session)
            }
        } else if status == "草稿" {
            bannerRow("pencil", tone: CheinColor.accent, title: L17Copy("草稿 · 玩家还看不到", "Draft · not visible to players"), detail: nil, action: L17Copy("继续编辑", "Continue editing")) {
                openEdit()
            }
        }
    }

    private func bannerRow(_ symbol: String, tone: Color, title: CheinCopy, detail: CheinCopy?, action: CheinCopy, run: @escaping () -> Void) -> some View {
        // At accessibility sizes the action goes under the text instead of squeezing it.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: L17ProjRowMetric.gap))
            : AnyLayout(HStackLayout(spacing: L17ProjRowMetric.gap))
        return L17ProjGroup {
            layout {
                L17ProjTile(symbol: symbol, tint: tone)
                VStack(alignment: .leading, spacing: 3) {
                    L17Text(title, style: .body, weight: .semibold)
                    if let detail {
                        L17Text(detail, style: .subhead, color: CheinColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: run) {
                    L17ProjOpFace(title: action)
                }
                .buttonStyle(L17PressStyle())
            }
            .padding(.vertical, 12)
            .padding(.horizontal, L17ProjRowMetric.rowPadding)
            .frame(minHeight: L17ProjRowMetric.rowHeight)
        }
        .transition(.opacity)
    }

    /// The round tools this project gets, in the approved order with 更多 last: a live row only those with a real
    /// target (`L17ProjTools.live`), the review host its sample sheets.
    private var tools: [L17ProjTool] {
        if liveMode, let ref = liveRef {
            return L17ProjTools.live(kind: ref.kind, serverID: ref.id, link: liveShare?.link, invite: project.invite, more: !editActions.isEmpty)
        }
        if liveMode { return [.more] }
        return L17ProjTools.sample(samplesAllowed: CheinData.samplesAllowed)
    }

    /// `.r2a-acts`: five 56 pt round actions over 13 pt labels, equal columns.
    private var quickActions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: L17Metric.stack))
            : AnyLayout(HStackLayout(alignment: .top, spacing: L17Metric.tight))
        let shown: [L17ProjTool] = tools
        return layout {
            ForEach(shown, id: \.self) { (tool: L17ProjTool) in
                if tool == .more {
                    L17ProjQuickMenu(title: L17Copy("更多", "More"), actions: editActions)
                        .frame(maxWidth: .infinity)
                } else {
                    qa(tool.symbol, tool.title) { run(tool) }
                }
            }
        }
        .padding(.horizontal, L17Metric.inset)
    }

    /// A live tool opens its real page or sheet; the review host opens the sample sheets.
    private func run(_ tool: L17ProjTool) {
        if liveMode {
            guard let ref = liveRef,
                  let target: L17ProjToolTarget = L17ProjTools.liveTarget(tool, kind: ref.kind, serverID: ref.id, link: liveShare?.link,
                                                                          invite: project.invite) else { return }
            switch target {
            case .sheet(let sheet): session.show(sheet)
            case .page(let page, let params): session.go(page, params: params)
            }
            return
        }
        switch tool {
        case .clubs: session.show(.clubs)
        case .merchants: session.show(.merchants)
        case .customers: session.show(.customers)
        case .qr: session.show(.qr)
        case .more: break
        }
    }

    private func qa(_ symbol: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L17ProjQuickFace(symbol: symbol, title: title)
        }
        .buttonStyle(L17ProjCirclePress())
        .frame(maxWidth: .infinity)
    }

    /// `R.sec` 概览 / 售卖 with the accent 结算 / 定价, then `.r2-stats`: big plain numbers over their labels.
    /// A live row shows only the counts it carries (no income or partner figures).
    private var metrics: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A section without any figure is left out.
            if project.signupsKnown || project.viewsKnown {
            L17ProjSection(title: L17Copy("概览", "Overview"), trailing: L17Copy("结算", "Payouts")) { session.go("earnings") }
            metricRow([
                // Live: the count only (the customer sheet is a sample).
                project.signupsKnown ? L17ProjStat(value: soldCount.description, label: L17Copy("报名", "Sign-ups"), run: liveMode ? nil : ({ session.show(.customers) } as () -> Void)) : nil,
                !project.viewsKnown ? nil : L17ProjStat(value: status == "草稿" ? "0" : "\(project.views)", label: L17Copy("浏览", "Views")) {
                    // The live count (`api/project/my`) names no period: no 近 30 天 for it.
                    session.report(liveMode
                        ? L17Copy("浏览 \(project.views) 次", "Viewed \(project.views) times")
                        : L17Copy("近 30 天浏览 \(project.views) 次", "Viewed \(project.views) times in the last 30 days"))
                },
                liveMode ? nil : L17ProjStat(value: "¥\(L17Data.money(Double(soldCount * project.price)))", label: L17Copy("收入", "Income")) { session.go("income-detail") }
            ])
            }
            if project.signupsKnown || !liveMode {
            // Live: no 定价 (no pricing read or write) and 已售份数 is a figure only (订单 lists the player's own orders).
            L17ProjSection(title: L17Copy("售卖", "Sales"), trailing: liveMode ? nil : L17Copy("定价", "Pricing"), top: 28) { session.go("topic-pricing", params: ["id": project.id]) }
            metricRow([
                project.signupsKnown ? L17ProjStat(value: "\(soldCount)", label: L17Copy("已售份数", "Sold"), run: liveMode ? nil : ({ session.go("order-list", params: ["topic": project.id]) } as () -> Void)) : nil,
                liveMode ? nil : L17ProjStat(value: "\(live ? 4 : 0)", label: L17Copy("已招节点", "Stops taken")) { session.show(.merchants) },
                liveMode ? nil : L17ProjStat(value: "\(live ? 1 : 0)", label: L17Copy("合作俱乐部", "Partner clubs")) { session.show(.clubs) }
            ])
            }
        }
    }

    private func metricRow(_ items: [L17ProjStat?]) -> some View {
        let shown = items.compactMap { $0 }
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: L17Metric.stack))
            : AnyLayout(HStackLayout(alignment: .top, spacing: L17Metric.stack))
        return layout {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                if let run = item.run {
                    Button(action: run) { statFace(item) }
                        .buttonStyle(L17PressStyle())
                } else {
                    statFace(item)
                        .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func statFace(_ item: L17ProjStat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.value)
                .font(.chein(.title1, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            L17Text(item.label, style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    /// `R.sec('报名', 全部)` and the sign-up rows (avatar, name, time · 份 · price, a status dot), or the empty note.
    private var signups: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17ProjSection(title: L17Copy("报名", "Sign-ups"), trailing: regs.isEmpty ? nil : L17Copy("全部", "All"), top: 28) { session.show(.customers) }
            if regs.isEmpty {
                L17ProjStateBox(
                    symbol: "person.2",
                    title: status == "进行中" ? L17Copy("还没有人报名", "No sign-ups yet") : L17Copy("开售后显示报名", "Sign-ups show after launch"),
                    actionTitle: session.pageState == "empty" ? L17Copy("分享主题", "Share") : nil,
                    primary: false,
                    action: session.pageState == "empty" ? { session.show(.share(shareText)) } : nil
                )
                .padding(.vertical, -L17Metric.block)
            } else {
                L17ProjGroup {
                    ForEach(Array(regs.enumerated()), id: \.element.0) { index, row in
                        L17ProjRow(title: row.1, line: index > 0, action: { session.go("order-detail", params: ["id": row.0]) }) {
                            Group {
                                // projects.js D.regs: only 阿柚 carries a photo (`img: avatar.jpg`); the rest show an initial.
                                if row.0 == "r1", let path = L17Pic.usable(L17Pic.avatar) {
                                    CheinPicture(path)
                                } else {
                                    L17Text(L17Copy(String(row.1.zh.prefix(1)), String(row.1.en.prefix(1))), style: .body, weight: .semibold, alignment: .center)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .background(CheinColor.secondaryFill)
                                }
                            }
                            .frame(width: L17ProjRowMetric.lead, height: L17ProjRowMetric.lead)
                            .clipShape(Circle())
                            .accessibilityHidden(true)
                        } sub: {
                            L17Text(L17Copy("\(row.2.zh) · 1 份 · ¥\(row.4)", "\(row.2.en) · 1 ticket · ¥\(row.4)"), style: .subhead, color: CheinColor.textSecondary)
                        } accessory: {
                            L17ProjStatusDot(title: row.3, tone: row.3.zh == "已核销" ? CheinColor.success : CheinColor.warning)
                        }
                    }
                }
            }
        }
    }

    /// The player-view row: cover thumb, title, 查看玩家视角, chevron. Live: the row's own player page, drawn only while
    /// players can open it (`livePlayerPage`).
    private var playerRow: some View {
        L17ProjGroup {
            L17ProjRow(title: project.title, subtitle: L17Copy("查看玩家视角", "See the player view"), action: {
                if liveMode {
                    guard let target = livePlayerPage else { return }
                    var params: [String: String] = target.params
                    if target.page == "topic-detail" { params["host"] = "1" }
                    session.go(target.page, params: params)
                } else {
                    session.go("topic-detail", params: ["id": playerTopicID, "host": "1"])
                }
            }) {
                L17ProjThumb(symbol: project.symbol, picture: project.cover)
            }
        }
    }

    private var auditPreview: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !auditRows.isEmpty {
                L17ProjSection(title: L17Copy("审核记录", "Review history"), trailing: L17Copy("详情", "Details"), top: 28) { session.show(.audit(project.id)) }
                L17ProjGroup {
                    L17ProjTimeline(items: auditRows)
                        .padding(L17Metric.inset)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var auditRows: [L17ProjTimelineItem] {
        var rows: [L17ProjTimelineItem]
        switch status {
        case "未通过":
            rows = [
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交审核", "Submit for review"), detail: L17Copy("12月5日 18:20", "Dec 5, 18:20")),
                L17ProjTimelineItem(tone: CheinColor.destructive, title: L17Copy("审核未通过", "Not approved"), detail: rejectReason)
            ]
        case "审核中":
            rows = [
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交审核", "Submit for review"), detail: L17Copy("12月10日 09:12", "Dec 10, 09:12")),
                L17ProjTimelineItem(tone: CheinColor.warning, title: L17Copy("等待平台审核", "Awaiting platform review"), detail: L17Copy("通常 1 个工作日内完成", "Usually done within 1 business day"))
            ]
        case "草稿":
            rows = []
        default:
            rows = [
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("提交审核", "Submit for review"), detail: L17Copy("12月1日 10:02", "Dec 1, 10:02")),
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("平台审核通过", "Platform review passed"), detail: L17Copy("12月1日 15:40", "Dec 1, 15:40")),
                L17ProjTimelineItem(tone: CheinColor.success, title: L17Copy("开始售票", "Start selling tickets"), detail: L17Copy("12月2日 00:00", "Dec 2, 00:00"))
            ]
        }
        if !rows.isEmpty, session.appealed.contains(project.id) {
            rows.append(L17ProjTimelineItem(tone: CheinColor.warning, title: L17Copy("申诉", "Appeal"), detail: L17Copy("已提交，等待平台复核", "Submitted, awaiting platform re-review")))
        }
        return rows
    }

    private var steps: [L17ProjStep] {
        let draft = status == "草稿"
        let review = status == "审核中"
        let rejected = status == "未通过"
        return [
            L17ProjStep(
                title: L17Copy("发布主题", "Publish theme"),
                phase: draft ? 1 : 2,
                link: draft ? L17Copy("继续编辑", "Continue editing") : nil,
                action: draft ? { openEdit() } : nil
            ),
            L17ProjStep(
                title: L17Copy("平台审核", "Platform review"),
                phase: review || rejected ? 1 : (draft ? 0 : 2),
                link: review ? L17Copy("审核中", "Under review") : (rejected ? L17Copy("去修改", "Edit") : nil),
                action: rejected ? { openEdit() } : nil
            ),
            L17ProjStep(
                title: L17Copy("招募节点", "Recruiting node"),
                phase: live ? 1 : 0,
                link: live ? L17Copy("4/6 站", "4/6 stops") : nil,
                subs: live ? [
                    L17ProjStepSub(text: L17Copy("已承接 4 站", "Taken: 4 stops"), done: true),
                    L17ProjStepSub(text: L17Copy("还差 2 站没人接", "2 stops still unclaimed"), done: false, linkTitle: L17Copy("去招商", "Recruit merchants")) { session.show(.merchants) }
                ] : []
            ),
            L17ProjStep(title: L17Copy("开售", "On sale"), phase: live ? 2 : 0),
            L17ProjStep(title: L17Copy("结算", "Checkout"), phase: 0, link: live ? L17Copy("活动结束后", "After the event ends") : nil)
        ]
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17ProjSection(title: L17Copy("进度", "Progress"), top: 28)
            L17ProjGroup {
                let all = steps
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(all.enumerated()), id: \.offset) { index, item in
                        stepRow(item, last: index == all.count - 1)
                    }
                }
                .padding(L17Metric.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func stepRow(_ item: L17ProjStep, last: Bool) -> some View {
        let ring = CheinRadius.m + CheinRadius.xs / 4
        return HStack(alignment: .top, spacing: L17Metric.stack) {
            ZStack {
                Circle()
                    .strokeBorder(item.phase > 0 ? CheinColor.textPrimary : CheinColor.textTertiary, lineWidth: CheinRadius.xs / 4)
                if item.phase == 2 {
                    Circle().fill(CheinPaper.seal)
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
            .frame(width: ring, height: ring)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(alignment: .center, spacing: L17Metric.tight) {
                    L17Text(item.title, style: .body, weight: .semibold)
                    Spacer(minLength: L17Metric.tight)
                    if let link = item.link {
                        if let action = item.action {
                            Button(action: action) {
                                L17ProjPill(title: link, kind: .secondary)
                            }
                            .buttonStyle(L17PressStyle())
                        } else {
                            L17Text(link, style: .footnote, color: CheinColor.textTertiary)
                        }
                    }
                }
                .frame(minHeight: ring)
                ForEach(Array(item.subs.enumerated()), id: \.offset) { _, sub in
                    HStack(spacing: L17Metric.tight) {
                        L17Icon(name: sub.done ? "checkmark" : "clock", style: .caption, color: sub.done ? CheinColor.success : CheinColor.textSecondary)
                        L17Text(sub.text, style: .footnote, color: CheinColor.textSecondary)
                        Spacer(minLength: L17Metric.tight)
                        if let linkTitle = sub.linkTitle, let action = sub.action {
                            Button(action: action) {
                                HStack(spacing: CheinRadius.xs / 4) {
                                    L17Text(linkTitle, style: .footnote, weight: .semibold)
                                    L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                                }
                                .frame(minHeight: CheinHit.minimum)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(L17PressStyle())
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, last ? 0 : L17Metric.inset)
        }
        .background(alignment: .topLeading) {
            if !last {
                Rectangle()
                    .fill(item.phase == 2 ? CheinColor.textPrimary : CheinColor.secondaryFill)
                    .frame(width: CheinRadius.xs / 4)
                    .padding(.top, ring)
                    .padding(.leading, (ring - CheinRadius.xs / 4) / 2)
            }
        }
    }

    private var rules: some View {
        Button(action: {
            withAnimation(reduceMotion ? nil : CheinMotion.push) { rulesOpen.toggle() }
        }) {
            HStack(alignment: .top, spacing: L17Metric.tight) {
                L17Icon(name: "info.circle", style: .footnote, color: CheinColor.textSecondary)
                L17Text(rulesOpen
                        ? L17Copy("开卖后日期、节点和票价不能再改，名称、描述和封面可以随时改。", "Once on sale, dates, nodes, and ticket prices can't be changed; the name, description, and cover can be edited anytime.")
                        : L17Copy("哪些内容还能改", "What can still be changed"),
                        style: .footnote, color: CheinColor.textSecondary)
                    .id(rulesOpen)
                    .transition(.opacity)
                L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                    .rotationEffect(.degrees(rulesOpen ? 90 : 0))
            }
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L17PressStyle())
        .accessibilityValue(Text(rulesOpen ? L17Copy("已展开", "Expanded").text(lang) : L17Copy("已收起", "Collapsed").text(lang)))
    }

    /// 取消发布 (withdraw a review) has no writer: a live row under review has no bottom button. Nor has an ended one: the
    /// server locks a theme that has started.
    private var hasPrimary: Bool { !(liveMode && ["审核中", "已结束"].contains(status)) }

    @ViewBuilder
    private var primary: some View {
        if status == "审核中" {
            CheinButton(L17Copy("取消发布", "Unpublish").text(lang), kind: .secondary) {
                session.ask(L17Dialog(
                    title: L17Copy("取消发布？", "Unpublish?"),
                    message: L17Copy("撤回审核后回到草稿，可以继续编辑再提交。", "After withdrawing from review, it returns to draft. Keep editing, then resubmit."),
                    confirmTitle: L17Copy("取消发布", "Unpublish"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    confirmID: "detail-to-draft"
                ))
            }
        } else if status == "未通过" {
            CheinButton(L17Copy("修改后重新提交", "Resubmit after editing").text(lang)) { openEdit() }
        } else if status == "草稿" {
            CheinButton(L17Copy("继续编辑", "Continue editing").text(lang)) { openEdit() }
        } else {
            CheinButton(L17Copy("编辑", "Edit").text(lang)) { openEdit() }
        }
    }

    /// A live row: 编辑 opens the route's own edit, no 定价 (no pricing read or write), 下架 only with a writer.
    private var moreActions: [L17ProjAction] {
        guard liveMode else { return sampleMoreActions }
        return sampleMoreActions.compactMap { (action: L17ProjAction) -> L17ProjAction? in
            switch action.id {
            case "detail-edit": return liveEdit(action)
            case "detail-price": return nil
            case "detail-player": return livePlayer(action)
            case "detail-share": return canShare ? action : nil
            case "detail-off":
                guard L17Live.projectWrites, ["进行中", "报名中", "已上架", "已下架"].contains(status) else { return nil }
                guard status == "已下架" else { return action }
                // An unlisted route offers 上架 in the same place (no confirm, as on the card).
                return L17ProjAction(id: "detail-on", title: L17Copy("上架", "Publish"), symbol: "arrow.up.circle") { liveToggle(online: true) }
            default: return action
            }
        }
    }

    /// 下架 / 上架 of a live route: one request at a time, then the project is read again (never set locally); only
    /// the server's "done" reads as success.
    private func liveToggle(online: Bool) {
        guard !writing, let ref = liveRef, let provider = L17Live.provider else { return }
        writing = true
        Task {
            let result: L17LiveWriteResult = await provider.l17ProjectAction(.setOnline(kind: ref.kind, id: ref.id, online: online))
            let prefix: String = online ? "live-on-" : "confirm-off-"
            // The project is read again before anything is said; a failed re-read shows 加载失败 with 重试.
            let rows: [L17LiveProject]? = L17ProjWrite.reread(await provider.l17MyProjects(kind: ref.kind))
            if let rows {
                L17LiveCache.projects[ref.kind] = rows.map { L17Live.project($0) }
                await load()
            } else {
                L17LiveCache.projects[ref.kind] = nil
                livePhase = "error"
            }
            let check: L17ProjWrite.Reread = L17ProjWrite.check(rows, prefix: prefix, laneID: projectID)
            session.report(L17ProjWrite.verdict(result, reread: check, done: L17ProjWrite.doneCopy(prefix)))
            writing = false
        }
    }

    private var editActions: [L17ProjAction] {
        guard liveMode else { return sampleEditActions }
        guard let ref = liveRef else { return [] }
        let kept: [String] = L17ProjTools.liveMoreIDs(kind: ref.kind, serverID: ref.id, status: status)
        return sampleEditActions.compactMap { (action: L17ProjAction) -> L17ProjAction? in
            guard kept.contains(action.id) else { return nil }
            switch action.id {
            case "qa-edit": return liveEdit(action)
            case "qa-player": return livePlayer(action)
            default: return nil
            }
        }
    }

    /// The edit page: `project-edit` with the live route's `topicId` (#931 reads its edit detail), never the sample
    /// draft that `project-edit` without a route starts from.
    private func openEdit() {
        if liveMode, let ref = liveRef {
            session.go("project-edit", params: ["id": project.id, "topicId": String(ref.id)])
        } else {
            session.go("project-edit", params: ["id": project.id])
        }
    }

    /// 查看玩家视角 of a live row: its own player page (`L17ProjTools.playerPage`), never the sample theme.
    private func livePlayer(_ action: L17ProjAction) -> L17ProjAction? {
        guard let target = livePlayerPage else { return nil }
        var opened: L17ProjAction = action
        opened.run = { session.go(target.page, params: target.params) }
        return opened
    }

    private var livePlayerPage: (page: String, params: [String: String])? {
        guard let ref = liveRef else { return nil }
        return L17ProjTools.playerPage(kind: ref.kind, serverID: ref.id, status: status)
    }

    /// The route's own edit (`openEdit`); an event has no edit page (nil).
    private func liveEdit(_ action: L17ProjAction) -> L17ProjAction? {
        guard let ref = liveRef, ref.kind == "topic", status != "已结束" else { return nil }
        var opened: L17ProjAction = action
        opened.run = { openEdit() }
        return opened
    }

    private var sampleMoreActions: [L17ProjAction] {
        [
            L17ProjAction(id: "detail-edit", title: L17Copy("编辑", "Edit"), symbol: "pencil") { openEdit() },
            L17ProjAction(id: "detail-player", title: L17Copy("查看玩家视角", "View player view"), symbol: "eye") { session.go("topic-detail", params: ["id": playerTopicID]) },
            L17ProjAction(id: "detail-price", title: L17Copy("定价", "Pricing"), symbol: "yensign.circle") { session.go("topic-pricing", params: ["id": project.id]) },
            L17ProjAction(id: "detail-share", title: L17Copy("分享", "Share"), symbol: "square.and.arrow.up") { session.show(.share(shareText, friend: liveShare)) },
            L17ProjAction(id: "detail-audit", title: L17Copy("审核记录", "Review history"), symbol: "clock") { L17ProjReview.open(project.id, session: $session) },
            L17ProjAction(id: "detail-off", title: L17Copy("下架", "Unpublish"), symbol: "arrow.down.circle", destructive: true) {
                session.ask(L17Dialog(
                    title: L17Copy("下架这条主题？", "Unpublish this theme?"),
                    message: L17Copy("下架后玩家看不到它，已售出的票不受影响，随时可以重新上架。", "Once unpublished, players can't see it; tickets already sold are unaffected, and you can republish anytime."),
                    confirmTitle: L17Copy("下架", "Unpublish"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "detail-unlisted"
                ))
            }
        ]
    }

    private var sampleEditActions: [L17ProjAction] {
        [
            L17ProjAction(id: "qa-edit", title: L17Copy("编辑", "Edit"), symbol: "pencil") { openEdit() },
            L17ProjAction(id: "qa-price", title: L17Copy("定价", "Pricing"), symbol: "yensign.circle") { session.go("topic-pricing", params: ["id": project.id]) },
            L17ProjAction(id: "qa-tickets", title: L17Copy("票种", "Ticket type"), symbol: "ticket") { session.go("topic-tickets", params: ["id": project.id]) },
            L17ProjAction(id: "qa-player", title: L17Copy("查看玩家视角", "View player view"), symbol: "eye") { session.go("topic-detail", params: ["id": playerTopicID]) }
        ]
    }

    /// A live theme that players can open shares its own link and card, as `topic-detail` does, never the app's start
    /// page. A draft, a theme under review and an unlisted one have no 分享.
    private var liveShare: CheinSendToChatRequest? {
        guard liveMode, showsContent, ["进行中", "报名中", "已上架"].contains(status), let ref = liveRef, ref.kind == "topic" else { return nil }
        // The theme's own cover goes with the card, as topic-detail sends its cover (an https address live).
        return L17SendToChat.request(serverID: ref.id, title: project.title.text(lang), line: project.when.text(lang), picture: project.liveCover)
    }

    private var canShare: Bool { !L17Live.isLive || liveShare != nil }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(project.title.text(lang))"
    }

    private func handleDialog() {
        if let target = L17ProjReview.picked(session.dialogPick) {
            reviewTarget = target
            return
        }
        switch session.dialogPick {
        case "detail-to-draft" where liveMode:
            // Withdrawing a review has no my-project writer in Core.
            session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
        case "detail-unlisted" where liveMode:
            liveToggle(online: false)
        case "detail-to-draft":
            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "draft" }
            session.report(L17Copy("已撤回，回到草稿", "Withdrawn, back to drafts"))
        case "detail-unlisted":
            session.report(L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime"))
        default:
            break
        }
    }
}

/// project-detail's round tools (`.r2a-acts`), in the approved order.
enum L17ProjTool: String, CaseIterable, Hashable {
    case clubs, merchants, customers, qr, more

    var symbol: String {
        switch self {
        case .clubs: return "person.2.fill"
        case .merchants: return "storefront.fill"
        case .customers: return "person.fill"
        case .qr: return "qrcode"
        case .more: return "ellipsis"
        }
    }

    var title: CheinCopy {
        switch self {
        case .clubs: return CheinCopy(zh: "俱乐部", en: "Clubs")
        case .merchants: return CheinCopy(zh: "商家", en: "Merchants")
        case .customers: return CheinCopy(zh: "客户", en: "Customers")
        case .qr: return CheinCopy(zh: "二维码", en: "QR code")
        case .more: return CheinCopy(zh: "更多", en: "More")
        }
    }
}

/// Where a live tool goes.
enum L17ProjToolTarget: Equatable {
    case sheet(L17Presented)
    case page(String, [String: String])
}

enum L17ProjTools {
    /// A live row's real targets. 商家: `topic-merchant-info` with the route's `topicId`, only for an invite row (a
    /// chapter invite to this account): it is the invited merchant's page, and its own host sees 这条邀请只对受邀商家开放
    /// there. 二维码: the theme's own share link (the one 分享 sends) as a QR code. 俱乐部: the row carries no partner
    /// club and `topic-pricing-partner` has no live read, so none. 客户: there is no live read of a theme's customers.
    static func liveTarget(_ tool: L17ProjTool, kind: String, serverID: Int, link: String?, invite: Bool) -> L17ProjToolTarget? {
        switch tool {
        case .merchants:
            guard invite, kind == "topic", serverID > 0 else { return nil }
            return .page("topic-merchant-info", ["topicId": String(serverID)])
        case .qr:
            guard let link, !link.isEmpty else { return nil }
            return .sheet(.qrLink(link))
        case .clubs, .customers, .more:
            return nil
        }
    }

    /// The tools of a live row: those with a real target, then 更多 while its menu has an item.
    static func live(kind: String, serverID: Int, link: String?, invite: Bool, more: Bool = true) -> [L17ProjTool] {
        let real: [L17ProjTool] = L17ProjTool.allCases.filter { (tool: L17ProjTool) -> Bool in
            liveTarget(tool, kind: kind, serverID: serverID, link: link, invite: invite) != nil
        }
        return more ? real + [.more] : real
    }

    /// The row is drawn only with a tool besides 更多 (更多 alone repeats the bar's menu).
    static func drawsRow(_ tools: [L17ProjTool]) -> Bool {
        tools.contains { (tool: L17ProjTool) -> Bool in tool != .more }
    }

    /// The statuses in which players can open a live theme or event (as 分享).
    static let playerStatuses: Set<String> = ["进行中", "报名中", "已上架"]

    /// 查看玩家视角 of a live row: a theme opens `topic-detail`, an event `activity-detail`, each with its server id in
    /// `id` (the param both pages read). Nil while players can't open it (draft, in review, unlisted) or without an id.
    static func playerPage(kind: String, serverID: Int, status: String) -> (page: String, params: [String: String])? {
        guard serverID > 0, playerStatuses.contains(status) else { return nil }
        switch kind {
        case "topic": return ("topic-detail", ["id": String(serverID)])
        case "activity": return ("activity-detail", ["id": String(serverID)])
        default: return nil
        }
    }

    /// The items 更多 keeps for a live row: 编辑 for a theme (its own edit page), 查看玩家视角 where players can open
    /// it. 定价 has no live read or write; 票种 (`topic-tickets`) reads the public theme list, not this theme's
    /// ticket types, so neither is offered.
    static func liveMoreIDs(kind: String, serverID: Int, status: String) -> [String] {
        var ids: [String] = []
        if kind == "topic", status != "已结束" { ids.append("qa-edit") }
        if playerPage(kind: kind, serverID: serverID, status: status) != nil { ids.append("qa-player") }
        return ids
    }

    /// The review host: the sample sheets, the sample QR where samples are allowed, 更多.
    static func sample(samplesAllowed: Bool) -> [L17ProjTool] {
        samplesAllowed ? [.clubs, .merchants, .customers, .qr, .more] : [.clubs, .merchants, .customers, .more]
    }
}

/// Quick-action face: 52 pt round button over a caption.
struct L17ProjQuickFace: View {
    let symbol: String
    let title: CheinCopy

    var body: some View {
        VStack(spacing: L17Metric.tight) {
            L17Icon(name: symbol)
                .frame(width: 56, height: 56)
                .background(CheinColor.surface, in: Circle())
            L17Text(title, style: .footnote, weight: .medium, alignment: .center)
                .l17OneLine()
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }
}

/// The 更多 quick action opens its menu from the button.
struct L17ProjQuickMenu: View {
    let title: CheinCopy
    let actions: [L17ProjAction]

    var body: some View {
        Menu {
            L17ProjMenuItems(actions: actions)
        } label: {
            L17ProjQuickFace(symbol: "ellipsis", title: title)
        }
        .menuOrder(.fixed)
    }
}

/// One `.r2-stat`: a big plain number over its label; the whole stat is a button.
struct L17ProjStat {
    let value: String
    let label: CheinCopy
    /// Nil: a figure only, not a button.
    let run: (() -> Void)?
}

/// The project page's scroll offset, for the inline title that arrives once the hero title has scrolled away.
private enum L17ProjScrollKey {
    static let space = "l17-project-scroll"
}
