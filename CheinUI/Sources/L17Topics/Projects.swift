import CheinAssets
import SwiftUI
import CheinDesign

// MARK: - my-projects

struct L17MyProjects: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab = 0
    @State private var undo: L17ProjUndoItem?
    @State private var deleteTick = 0
    @State private var undoTick = 0
    /// Live read (`L17TopicsData.l17MyProjects`, `api/project/my` like the old list): phase per tab.
    @State private var livePhase: [Int: String] = [:]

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

    private func load(_ tab: Int) async {
        guard let provider, provider.l17SignedIn else { return }
        let kind = Self.kind(tab)
        if L17LiveCache.projects[kind] == nil { livePhase[tab] = "loading" }
        switch await provider.l17MyProjects(kind: kind) {
        case .loaded(let rows):
            L17LiveCache.projects[kind] = rows.map { L17Live.project($0) }
            for row in rows { L17LiveCache.projectRefs["live-\(row.kind)-\(row.id)"] = (row.kind, row.id) }
            livePhase[tab] = "normal"
        case .empty:
            L17LiveCache.projects[kind] = []
            livePhase[tab] = "normal"
        case .failed:
            livePhase[tab] = L17LiveCache.projects[kind] == nil ? "error" : "normal"
        case .loading:
            break
        }
    }

    init(session: Binding<L17Session>) {
        _session = session
        let state = session.wrappedValue.pageState
        let initial = (state == "templates" || state == "tpl-denied") ? 2 : state == "activities" ? 1 : 0
        _tab = State(initialValue: initial)
    }

    var body: some View {
        L17Screen(title: L17Copy("我的项目", "My projects"), trailing: {
            L17ProjMenu(title: L17Copy("新建", "New"), actions: newActions, symbol: "plus", label: L17Copy("新建", "New"))
        }) {
            if phase != "signed-out" && phase != "no-permission" {
                L17ProjTabStrip(titles: [L17Copy("主题", "Themes"), L17Copy("活动", "Events"), L17Copy("模板", "Templates")], selection: $tab)
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, L17Metric.tight)
            }
            bodyForState
                .padding(.bottom, L17Metric.section)
        }
        .refreshable { await refresh() }
        .task(id: tab) { await load(tab) }
        .overlay(alignment: .bottom) { undoLayer }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
        .cheinHaptic(.medium, trigger: deleteTick)
        .cheinHaptic(.light, trigger: undoTick)
    }

    private var newActions: [L17ProjAction] {
        [
            L17ProjAction(id: "go-publish-topic", title: L17Copy("发布主题", "Publish theme"), symbol: "flag") { session.go("publish-topic") },
            L17ProjAction(id: "go-publish-activity", title: L17Copy("发布单场活动", "Publish a single event"), symbol: "calendar") { session.go("publish-activity") },
            L17ProjAction(id: "go-publish-template", title: L17Copy("做一个玩法", "Make a game"), symbol: "sparkles") { session.go("publish-template") }
        ]
    }

    @ViewBuilder
    private var bodyForState: some View {
        switch phase {
        case "no-permission":
            L17ProjStateBox(
                symbol: "lock.fill",
                title: L17Copy("当前身份不能查看这些项目", "This account can't view these projects"),
                actionTitle: L17Copy("返回", "Back")
            ) { session.pageState = "normal" }
        case "signed-out":
            L17ProjStateBox(
                symbol: "person",
                title: L17Copy("登录后查看我的项目", "Log in to view my projects"),
                detail: L17Copy("登录城瘾，同步你的票夹、俱乐部和城市印记", "Log in to Chein to sync your Tickets wallet, clubs, and city stamps"),
                actionTitle: L17Copy("登录", "Log in")
            ) { session.go("login") }
        case "loading":
            VStack(spacing: L17Metric.stack) {
                ProgressView()
                    .controlSize(.regular)
                    .tint(CheinColor.textTertiary)
                L17Text(L17Copy("项目加载中", "Loading project"), style: .footnote, color: CheinColor.textTertiary)
                    .padding(.bottom, L17Metric.block)
                L17ProjListBones()
            }
            .frame(maxWidth: .infinity)
            .padding(.top, L17Metric.section * 2)
        case "error":
            L17ProjStateBox.failure(
                L17Copy("项目加载失败", "Couldn't load project"),
                detail: L17Copy("网络异常，请重试", "Network error. Please try again")
            ) {
                if provider != nil { Task { await load(tab) } } else { session.pageState = "normal" }
            }
        default:
            list(for: tab)
                .id(tab)
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private func list(for tab: Int) -> some View {
        let empty = session.pageState == "empty"
        switch tab {
        case 1:
            let items = empty ? [] : live("activity")
            if items.isEmpty { emptyBox(1) } else { cards(items) }
        case 2:
            if session.pageState == "tpl-denied" {
                L17ProjStateBox(
                    symbol: "lock.fill",
                    title: L17Copy("当前身份不能查看这些模板", "This account can't view these templates")
                )
            } else {
            let templates = empty ? [] : live("template")
            let shelf = empty ? [] : saved
            if templates.isEmpty && shelf.isEmpty {
                emptyBox(2)
            } else {
                VStack(spacing: L17Metric.stack) {
                    ForEach(Array(shelf.enumerated()), id: \.element.id) { index, item in
                        Button(action: {
                            // projects.js topicTplCard: push topic-template-detail { id: t.id }; an id the
                            // shelf does not know (tt1, tt-pj…) opens the default theme, like findTopicAny.
                            L17TplHandoff.themeID = item.id
                            session.go("topic-template-detail", params: ["id": item.id])
                        }) {
                            topicTemplateCard(item)
                        }
                        .buttonStyle(L17ProjCardPress())
                        .l17ProjRise(index)
                        .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97)), removal: .opacity))
                    }
                    ForEach(Array(templates.enumerated()), id: \.element.id) { index, project in
                        L17TemplateCard(project: project, session: $session, onSwipeDelete: { swipeDelete(project) })
                            .l17ProjRise(index + shelf.count)
                            .transition(removal)
                    }
                }
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, L17Metric.tight)
            }
            }
        default:
            let items = empty ? [] : live("topic")
            if items.isEmpty { emptyBox(0) } else { cards(items) }
        }
    }

    private var removal: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.97)),
            removal: .opacity.combined(with: .offset(x: -L17Metric.block))
        )
    }

    private func cards(_ items: [L17Project]) -> some View {
        VStack(spacing: L17Metric.stack) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, project in
                L17ProjectCard(project: project, session: $session, onSwipeDelete: { swipeDelete(project) })
                    .l17ProjRise(index)
                    .transition(removal)
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, L17Metric.tight)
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
            return L17ProjStateBox(symbol: "calendar", title: L17Copy("还没有活动", "No events yet"), actionTitle: L17Copy("发布单场活动", "Publish a single event")) { session.go("publish-activity") }
        case 2:
            return L17ProjStateBox(symbol: "sparkles", title: L17Copy("还没有模板", "No templates yet"), actionTitle: L17Copy("做一个玩法", "Make a game")) { session.go("publish-template") }
        default:
            return L17ProjStateBox(symbol: "flag", title: L17Copy("还没有主题", "No themes yet"), actionTitle: L17Copy("去发布", "Post")) { session.go("publish-topic") }
        }
    }

    private func live(_ kind: String) -> [L17Project] {
        L17Data.projects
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

    private func topicTemplateCard(_ item: L17Project) -> some View {
        HStack(alignment: .top, spacing: L17Metric.stack) {
            L17Mark(symbol: item.symbol, picture: item.cover).frame(width: L17Metric.cover, height: L17Metric.cover)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(item.title, style: .title3, weight: .bold)
                L17Text(L17Copy("主题模板", "Theme templates"), style: .caption, color: CheinColor.textSecondary)
                    .padding(.horizontal, L17Metric.tight)
                    .padding(.vertical, CheinRadius.xs / 4)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            }
            Spacer(minLength: 0)
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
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
        if provider != nil {
            await load(tab)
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
        guard let ref = L17LiveCache.projectRefs[projectID] else { return false }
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
            // 撤回审核 / 取消主题并退款 / 另存为模板 have no my-project writer in Core.
            session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
            return true
        }
        Task {
            let result = await provider.l17ProjectAction(action)
            switch result {
            case .done:
                session.report(L17Copy("操作成功", "Done"))
                await load(tab)
            case .failed(let message):
                session.report(L17Copy(message.isEmpty ? "操作失败，请重试" : message, message.isEmpty ? "Couldn't finish. Please try again" : message))
            case .unavailable:
                session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
            }
        }
        return true
    }

    // MARK: dialogs

    private func handleDialog() {
        guard let id = session.dialogPick else { return }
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

// MARK: - card actions (prototype `opsFor`)

enum L17ProjOps {
    static func actions(for project: L17Project, session: Binding<L17Session>) -> [L17ProjAction] {
        let id = project.id
        let activity = project.kind == "activity"
        let edit = L17ProjAction(id: "edit-\(id)", title: L17Copy("编辑", "Edit"), symbol: "pencil") {
            session.wrappedValue.go(activity ? "publish-activity" : "project-edit")
        }
        let audit = L17ProjAction(id: "audit-\(id)", title: L17Copy("审核记录", "Review history"), symbol: "clock") {
            session.wrappedValue.show(.audit(id))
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
        switch project.status {
        case "进行中": return project.acceptsApplications ? [applies, off, cancel, save] : [off, cancel, save]
        case "报名中": return [edit, off, cancel]
        case "审核中": return [withdraw, audit]
        case "草稿": return [edit, delete]
        case "未通过": return [edit, audit, delete]
        case "已下架": return project.kind == "topic" ? [edit, on, save, audit, delete] : [edit, on, audit, delete]
        case "已取消": return [delete]
        default: return []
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
        return L17Dialog(
            title: activity
                ? L17Copy("取消这场活动并退款？", "Cancel this event and refund?")
                : L17Copy("取消「\(project.title.zh)」并退款？", "Cancel “\(project.title.en)” and refund?"),
            message: activity
                ? L17Copy("将给 \(sold) 位已付款玩家全额退款，不可撤销。活动同时下架。", "\(sold) paid players will be fully refunded. This can't be undone. The event is also unpublished.")
                : L17Copy("将给 \(sold) 位已付款玩家全额退款，不可撤销。主题同时停售，名下场次一并取消。", "\(sold) paid players will be fully refunded. This can't be undone. The theme is also taken off sale and its sessions are canceled."),
            confirmTitle: L17Copy("取消并退款", "Cancel and refund"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "confirm-cancel-\(project.id)"
        )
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

struct L17ProjectCard: View {
    let project: L17Project
    @Binding var session: L17Session
    var onSwipeDelete: (() -> Void)? = nil

    @Environment(\.cheinLang) private var lang

    private var actions: [L17ProjAction] {
        project.invite ? [] : L17ProjOps.actions(for: project, session: $session)
    }

    private var canSwipeDelete: Bool {
        onSwipeDelete != nil && actions.contains { $0.id.hasPrefix("delete-") }
    }

    var body: some View {
        Button(action: open) {
            face
        }
        .buttonStyle(L17ProjCardPress())
        .modifier(L17ProjLift(actions: actions))
        .modifier(L17ProjSwipe(enabled: canSwipeDelete, title: L17Copy("删除", "Delete"), onDelete: { onSwipeDelete?() }))
    }

    private var face: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: L17Metric.stack) {
                L17Mark(symbol: project.symbol, picture: project.cover)
                    .frame(width: L17Metric.cover, height: L17Metric.cover)
                VStack(alignment: .leading, spacing: L17Metric.tight) {
                    head
                    L17Text(project.title, style: .title3, weight: .bold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let address = project.address {
                        Button(action: { session.go("roam-map") }) {
                            L17Text(address, style: .caption, color: CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(L17PressStyle())
                        .padding(.vertical, -L17Metric.tight)
                        .accessibilityLabel(Text(L17Copy("在地图中打开 \(address.zh)", "Open in Maps \(address.en)").text(lang)))
                    }
                    if project.status == "未通过", let reason = project.reason {
                        L17Text(L17Copy("审核意见：\(reason.zh)", "Review comments: \(reason.en)"), style: .caption, color: CheinColor.destructive)
                    }
                }
            }
            .padding(.bottom, L17Metric.stack)
            L17Text(footer, style: .footnote, color: CheinColor.textSecondary)
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .overlay(alignment: .top) { Divider() }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .contentShape(CheinRadius.continuous(CheinRadius.card))
    }

    private var head: some View {
        HStack(alignment: .center, spacing: L17Metric.tight) {
            if rankDot {
                Circle()
                    .fill(CheinColor.destructive)
                    .frame(width: L17Metric.tight, height: L17Metric.tight)
                    .accessibilityLabel(Text(L17Copy("待处理", "Pending").text(lang)))
            }
            if project.invite {
                L17Text(L17Copy("受邀", "Invited"), style: .caption, color: CheinColor.textSecondary)
                    .padding(.horizontal, L17Metric.tight)
                    .padding(.vertical, CheinRadius.xs / 4)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
            }
            L17Text(project.when, style: .caption, color: CheinColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
            L17Text(L17StatusCopy(project.status), style: .caption, weight: .semibold, color: statusColor)
                .contentTransition(.opacity)
                .animation(CheinMotion.push, value: project.status)
            if !actions.isEmpty {
                L17ProjMenu(title: project.title, actions: actions)
                    .padding(.vertical, -L17Metric.stack)
                    .padding(.trailing, -L17Metric.stack)
            }
        }
        .frame(minHeight: CheinSpace.titleToContent)
    }

    private var footer: CheinCopy {
        if project.invite { return L17Copy("待接受邀请", "Awaiting invite acceptance") }
        return L17Copy("\(project.signups) 报名 · \(project.views) 浏览", "\(project.signups) signed up · \(project.views) views")
    }

    private var rankDot: Bool {
        project.status == "未通过" || project.status == "草稿" || project.status == "审核中"
    }

    private var statusColor: Color {
        switch project.status {
        case "报名中", "已上架", "通过": return CheinColor.success
        case "审核中": return CheinColor.warning
        case "未通过": return CheinColor.destructive
        case "招募中": return CheinColor.accent
        default: return CheinColor.textSecondary
        }
    }

    private func open() {
        if project.invite {
            session.go("topic-merchant-info", params: L17LiveCache.merchantParams(topicLaneID: project.id))
        } else if project.kind == "activity" {
            // A live row carries its server id to the owning lane's page.
            let params: [String: String] = L17LiveCache.projectRefs[project.id].map { ["id": String($0.id)] } ?? [:]
            session.go(project.status == "审核中" || project.status == "未通过" ? "publish-activity" : "activity-detail", params: params)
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

struct L17TemplateCard: View {
    let project: L17Project
    @Binding var session: L17Session
    var onSwipeDelete: (() -> Void)? = nil

    @Environment(\.cheinLang) private var lang

    private var market: String { session.market[project.id] ?? project.market }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, L17Metric.stack)
                ops
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.inset)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L17ProjCardPress())
        .modifier(L17ProjLift(actions: liftActions))
        .modifier(L17ProjSwipe(enabled: onSwipeDelete != nil, title: L17Copy("删除", "Delete"), onDelete: { onSwipeDelete?() }))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: L17Metric.stack) {
            L17Mark(symbol: project.symbol, picture: project.cover).frame(width: L17Metric.cover, height: L17Metric.cover)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                HStack(alignment: .center, spacing: L17Metric.tight) {
                    L17Text(L17Copy("节点玩法", "Stop gameplay"), style: .caption, color: CheinColor.textSecondary)
                        .padding(.horizontal, L17Metric.tight)
                        .padding(.vertical, CheinRadius.xs / 4)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                    L17Text(L17MarketCopy(market), style: .caption, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentTransition(.opacity)
                        .animation(CheinMotion.push, value: market)
                    L17Text(
                        L17StatusCopy(project.shortStatus.zh.isEmpty ? project.status : project.shortStatus.zh),
                        style: .caption,
                        weight: .semibold,
                        color: project.shortStatus.zh == "通过" ? CheinColor.success : CheinColor.textSecondary
                    )
                }
                L17Text(project.title, style: .title3, weight: .bold)
                L17Text(L17Copy("\(project.uses) 次引用 · \(project.minutes) 分钟", "\(project.uses) citations · \(project.minutes) min"), style: .caption, color: CheinColor.textTertiary)
            }
        }
    }

    private var ops: some View {
        L17Ops(spacing: L17Metric.tight) {
            if market == "none" {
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
            if market == "review" {
                busyOp(L17Copy("撤回审核", "Withdraw from review")) {
                    setMarket("none", L17Copy("已撤回广场审核，可重新提交", "Plaza review withdrawn; you can resubmit"))
                }
            }
            if market != "none" {
                op(L17Copy("审核记录", "Review history"), label: L17Copy("查看\(project.title.zh)的审核记录", "View \(project.title.en)’s review history")) {
                    session.show(.audit(project.id))
                }
            }
            op(L17Copy("编辑", "Edit"), label: L17Copy("编辑\(project.title.zh)", "Edit \(project.title.en)")) {
                session.go("template-editor")
            }
            op(L17Copy("删除", "Delete"), destructive: true, label: L17Copy("删除\(project.title.zh)", "Delete \(project.title.en)")) {
                askDelete()
            }
        }
        .padding(.vertical, CheinRadius.xs / 2)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .overlay(alignment: .top) { Divider() }
    }

    private var liftActions: [L17ProjAction] {
        var list: [L17ProjAction] = []
        if market == "on" {
            list.append(L17ProjAction(id: "off", title: L17Copy("从广场下架", "Remove from gallery"), symbol: "arrow.down.circle") { askOff() })
        }
        if market != "none" {
            list.append(L17ProjAction(id: "audit", title: L17Copy("审核记录", "Review history"), symbol: "clock") { session.show(.audit(project.id)) })
        }
        list.append(L17ProjAction(id: "edit", title: L17Copy("编辑", "Edit"), symbol: "pencil") { session.go("template-editor") })
        list.append(L17ProjAction(id: "delete", title: L17Copy("删除", "Delete"), symbol: "trash", destructive: true) { askDelete() })
        return list
    }

    /// projects.js tplCard: push template-detail { id: 'g1', mine: p.id } (normal state, game g1).
    private func open() {
        // A live template opens its own detail (`live-template-<id>` → `api/template/info`).
        if L17LiveCache.projectRefs[project.id] != nil {
            L17TplHandoff.gameID = project.id
            session.go("template-detail", params: ["id": project.id], state: "mine")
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
            L17ProjPill(title: title, kind: destructive ? .danger : .outline)
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text((label ?? title).text(lang)))
    }

    private func busyOp(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        L17ProjBusyButton(action: action) { busy in
            L17ProjPill(title: title, kind: .outline, busy: busy)
        }
        .accessibilityLabel(Text(title.text(lang)))
    }
}

/// Template actions sit on the right and wrap, matching the prototype's ops row.
struct L17Ops: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? L17Metric.poster
        let rows = pack(width: width, subviews: subviews)
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = pack(width: bounds.width, subviews: subviews)
        var y = bounds.minY
        var cursor = 0
        for row in rows {
            var x = bounds.maxX - row.width
            for _ in 0..<row.count {
                let subview = subviews[cursor]
                let size = subview.sizeThatFits(.unspecified)
                subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
                cursor += 1
            }
            y += row.height + spacing
        }
    }

    private func pack(width: CGFloat, subviews: Subviews) -> [(count: Int, width: CGFloat, height: CGFloat)] {
        var rows: [(count: Int, width: CGFloat, height: CGFloat)] = []
        var count = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let next = rowWidth == 0 ? size.width : rowWidth + spacing + size.width
            if count > 0, next > width {
                rows.append((count, rowWidth, rowHeight))
                count = 1
                rowWidth = size.width
                rowHeight = size.height
            } else {
                count += 1
                rowWidth = next
                rowHeight = max(rowHeight, size.height)
            }
        }
        if count > 0 { rows.append((count, rowWidth, rowHeight)) }
        return rows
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
    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
    @State private var rulesOpen = false
    @State private var projectID: String
    @State private var baseStatus: String?
    /// Live read for a `live-<kind>-<id>` row (`api/project/my`, the old list's reader): loading / normal / no-permission / error.
    @State private var livePhase = "loading"

    init(session: Binding<L17Session>) {
        _session = session
        // proto `proj(params.id || 'pj1')`: the pushed id wins, then the my-projects card handoff.
        _projectID = State(initialValue: session.wrappedValue.params["id"] ?? L17ProjHandoff.projectID ?? "pj1")
        _baseStatus = State(initialValue: L17ProjHandoff.status)
    }

    private var project: L17Project { L17Data.project(projectID) }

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
        if session.pageState == "normal", let state = L17ProjOps.detailState(for: found.status) {
            session.pageState = state
        }
        baseStatus = found.status
        livePhase = "normal"
    }

    private var status: String {
        switch session.pageState {
        case "review": return "审核中"
        case "rejected": return "未通过"
        case "draft": return "草稿"
        case "empty": return "进行中"
        default:
            let base = baseStatus ?? project.status
            return ["进行中", "报名中", "已上架", "已下架"].contains(base) ? base : "进行中"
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
                    navBar
                    L17ProjStateBox.failure(L17Copy("项目加载失败", "Couldn't load project")) {
                        if liveMode {
                            L17LiveCache.projects[liveRef?.kind ?? ""] = nil
                            Task { await load() }
                        } else {
                            withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "normal" }
                        }
                    }
                    .padding(.top, L17Metric.inset)
                    Spacer(minLength: 0)
                }
            } else if phase == "no-permission" {
                // State gap (create area): a shared link or a removed co-host opens a project that is not theirs to manage.
                VStack(alignment: .leading, spacing: 0) {
                    navBar
                    L17ProjStateBox(
                        symbol: "lock",
                        title: L17Copy("无法管理这个项目", "You can't manage this project"),
                        detail: L17Copy("这个项目不属于你，或者你已不再是协作者", "This project isn't yours, or you're no longer a co-host"),
                        actionTitle: L17Copy("回到我的项目", "Back to My projects"),
                        action: { session.back() }
                    )
                    .padding(.top, L17Metric.inset)
                    Spacer(minLength: 0)
                }
            } else {
                GeometryReader { geo in
                    detail(inset: geo.safeAreaInsets.top)
                        .ignoresSafeArea(.container, edges: .top)
                }
            }
        }
        .onAppear(perform: adoptHandoff)
        .task { await load() }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
    }

    private func adoptHandoff() {
        guard let handed = L17ProjHandoff.status else { return }
        L17ProjHandoff.projectID = nil
        L17ProjHandoff.status = nil
        if session.pageState == "normal", let state = L17ProjOps.detailState(for: handed) {
            session.pageState = state
        }
    }

    private var loadingView: some View {
        VStack(spacing: 0) {
            navBar
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17ProjBone(height: 260, radius: 0)
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    L17ProjBone(height: L17Metric.block + L17Metric.tight / 2, fraction: 0.7)
                    L17ProjBone(height: CheinRadius.m, fraction: 0.5)
                    L17ProjBone(height: 120)
                    L17ProjBone(height: 120)
                }
                .padding(.horizontal, L17Metric.inset)
                .padding(.top, 4)
                Spacer(minLength: 0)
            }
            .opacity(0.5)
        }
        .background(CheinColor.ground)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private func detail(inset: CGFloat) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero(inset: inset)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(project.title.text(lang))
                            .font(.system(size: titleSize, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        meta
                    }
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.top, L17Metric.inset)
                    .l17ProjRise(0)
                    banner
                        .padding(.top, L17Metric.stack)
                        .l17ProjRise(1)
                    quickActions
                        .padding(.top, ["审核中", "未通过", "草稿"].contains(status) ? L17Metric.section : L17Metric.inset)
                        .l17ProjRise(2)
                    metrics.l17ProjRise(3)
                    if !liveMode {
                        signups.l17ProjRise(4)
                    }
                    themeCard.l17ProjRise(5)
                    if !liveMode {
                        auditPreview.l17ProjRise(6)
                        progress
                            .padding(.bottom, L17Metric.section)
                            .l17ProjRise(7)
                    } else {
                        Color.clear.frame(height: L17Metric.section)
                    }
                }
                .animation(reduceMotion ? nil : CheinMotion.push, value: status)
            }
            bottomBar
        }
        .background(CheinColor.ground)
    }

    private var bottomBar: some View {
        VStack(alignment: .leading, spacing: 0) {
            rules
            primary
        }
        .padding(.horizontal, L17Metric.inset)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) { Divider() }
    }

    private func hero(inset: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            // The prototype offsets its 250 pt cover by 106 pt beneath the 100 pt navigation area.
            Group {
                if let path = L17Pic.usable(project.cover) {
                    CheinPicture(path)
                } else {
                    L17Mark(symbol: project.symbol)
                }
            }
                .frame(height: 250)
                .frame(height: 244, alignment: .bottom)
                .frame(maxWidth: .infinity)
                .clipShape(Rectangle())
                .overlay {
                    LinearGradient(
                        stops: [
                            Gradient.Stop(color: CheinColor.ground.opacity(0.35), location: 0),
                            Gradient.Stop(color: Color.clear, location: 0.4),
                            Gradient.Stop(color: CheinColor.ground.opacity(0.7), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            Button(action: { session.show(.audit(project.id)) }) {
                HStack(spacing: L17Metric.tight) {
                    Circle().fill(dot).frame(width: L17Metric.tight, height: L17Metric.tight)
                    L17Text(statusText, style: .footnote, weight: .semibold)
                        .contentTransition(.opacity)
                }
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: 28)
                .background(CheinColor.ground.opacity(0.84), in: CheinRadius.continuous(CheinRadius.s))
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("状态：\(statusText.zh)，查看审核记录", "Status: \(statusText.en), review history").text(lang)))
            .padding(.leading, L17Metric.inset)
            .padding(.bottom, 6)
        }
        .overlay(alignment: .top) { navBar.padding(.top, inset) }
    }

    private var navBar: some View {
        HStack(spacing: L17Metric.tight) {
            CheinBackButton { dismiss() }
                .background(.ultraThinMaterial, in: Circle())
            Spacer()
            L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享", "Share")) {
                session.show(.share(shareText))
            }
            .background(.ultraThinMaterial, in: Circle())
            L17ProjMenu(actions: moreActions, glass: true)
        }
        .padding(.horizontal, L17Metric.inset)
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
        case "进行中": return L17Copy("售票中", "On sale")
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
        case "草稿", "已下架": return CheinColor.textTertiary
        default: return CheinColor.success
        }
    }

    private var meta: some View {
        L17ProjFlow(spacing: L17Metric.tight) {
            Button(action: { session.go("project-edit", params: ["id": project.id, "focus": "schedule"]) }) {
                chip(hours, symbol: "calendar")
            }
            .buttonStyle(L17PressStyle())
            Button(action: { session.report(L17Copy("你是这条主题的主办方", "You're the host of this theme")) }) {
                chip(L17Copy("主办", "Host"), symbol: nil)
            }
            .buttonStyle(L17PressStyle())
            if !regs.isEmpty {
                Button(action: { session.go("order-list", params: ["topic": project.id]) }) {
                    chip(L17Copy("已售 \(soldCount) 份", "Sold \(soldCount)"), symbol: nil)
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chip(_ title: CheinCopy, symbol: String?) -> some View {
        HStack(spacing: CheinRadius.xs / 2) {
            if let symbol { L17Icon(name: symbol, style: .caption, color: CheinColor.textSecondary) }
            L17Text(title, style: .caption, weight: .medium, color: CheinColor.textSecondary)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 28)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var banner: some View {
        if status == "审核中" {
            L17ProjBanner(symbol: "clock", text: L17Copy("平台审核中，通常 1 个工作日内完成", "Platform review in progress, usually done within 1 business day"), tone: CheinColor.warning, actionTitle: L17Copy("查看", "View")) {
                session.show(.audit(project.id))
            }
            .padding(.horizontal, L17Metric.inset)
            .transition(.opacity)
        } else if status == "未通过" {
            L17ProjBanner(symbol: "exclamationmark.triangle", text: L17Copy("审核未通过：\(rejectReason.zh)", "Not approved: \(rejectReason.en)"), tone: CheinColor.destructive, actionTitle: L17Copy("申诉", "Appeal")) {
                session.show(.audit(project.id))
            }
            .padding(.horizontal, L17Metric.inset)
            .transition(.opacity)
        } else if status == "草稿" {
            L17ProjBanner(symbol: "pencil", text: L17Copy("草稿还没有提交审核，玩家看不到", "The draft hasn’t been submitted for review; players can’t see it"), tone: CheinColor.accent, actionTitle: L17Copy("继续编辑", "Continue editing")) {
                session.go("project-edit", params: ["id": project.id])
            }
            .padding(.horizontal, L17Metric.inset)
            .transition(.opacity)
        }
    }

    private var quickActions: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: L17Metric.stack))
            : AnyLayout(HStackLayout(alignment: .top, spacing: L17Metric.tight))
        return layout {
            qa("person.2.fill", L17Copy("俱乐部", "Club")) { session.show(.clubs) }
            qa("storefront.fill", L17Copy("商家", "Merchant")) { session.show(.merchants) }
            qa("person.fill", L17Copy("客户", "Customers")) { session.show(.customers) }
            qa("qrcode", L17Copy("二维码", "QR code")) { session.show(.qr) }
            L17ProjQuickMenu(title: L17Copy("更多", "More"), actions: editActions)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func qa(_ symbol: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L17ProjQuickFace(symbol: symbol, title: title)
        }
        .buttonStyle(L17ProjCirclePress())
        .frame(maxWidth: .infinity)
    }

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 0) {
            L17SectionTitle(title: L17Copy("概览", "Overview"), trailing: L17Copy("结算", "Checkout")) { session.go("earnings") }
            metricRow([
                (soldCount.description, L17Copy("报名", "Sign up"), { session.show(.customers) }),
                (status == "草稿" ? "0" : "\(project.views)", L17Copy("浏览", "Browse"), { session.report(L17Copy("近 30 天浏览 \(project.views) 次", "Viewed in last 30 days \(project.views) times")) }),
                (liveMode ? "—" : "¥\(L17Data.money(Double(soldCount * project.price)))", L17Copy("收入", "Income"), { session.go("income-detail") })
            ])
            L17SectionTitle(title: L17Copy("售卖", "On sale"), trailing: L17Copy("定价", "Pricing")) { session.go("topic-pricing", params: ["id": project.id]) }
            metricRow([
                ("\(soldCount)", L17Copy("已售份数", "Copies sold"), { session.go("order-list", params: ["topic": project.id]) }),
                (liveMode ? "—" : "\(live ? 4 : 0)", L17Copy("已招节点", "Nodes recruited"), { session.show(.merchants) }),
                (liveMode ? "—" : "\(live ? 1 : 0)", L17Copy("合作俱乐部", "Partner clubs"), { session.show(.clubs) })
            ])
            if !regs.isEmpty {
                L17SectionTitle(title: L17Copy("核销", "Redeem"), trailing: L17Copy("台账", "Ledger")) { session.go("order-list", params: ["topic": project.id, "view": "ledger"]) }
                metricRow([
                    ("2", L17Copy("待核销", "Awaiting redemption"), { session.show(.customers) }),
                    ("1", L17Copy("已核销", "Redeemed"), { session.show(.customers) })
                ])
            }
        }
        .padding(.top, L17Metric.tight)
        .padding(.horizontal, L17Metric.inset)
    }

    private func metricRow(_ items: [(String, CheinCopy, () -> Void)]) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 0))
            : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Divider().frame(maxHeight: 50) }
                Button(action: item.2) {
                    VStack(spacing: CheinRadius.xs / 4) {
                        L17Text(L17Copy(item.0, item.0), style: .title3, weight: .bold, alignment: .center)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        L17Text(item.1, style: .caption, color: CheinColor.textSecondary, alignment: .center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 82)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private var signups: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(alignment: .firstTextBaseline, spacing: L17Metric.tight) {
                L17Text(L17Copy("报名", "Sign up"), style: .title3, weight: .bold)
                L17Text(L17Copy("\(soldCount) 人", "\(soldCount) people"), style: .footnote, color: CheinColor.textTertiary)
                Spacer(minLength: L17Metric.tight)
                if !regs.isEmpty {
                    L17TextLink(title: L17Copy("全部", "All")) { session.show(.customers) }
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.section)
            if regs.isEmpty {
                L17ProjStateBox(
                    symbol: "person.2",
                    title: status == "进行中" ? L17Copy("还没有人报名", "Nobody has signed up yet") : L17Copy("开售后这里会显示报名", "Sign-ups appear here once on sale"),
                    detail: status == "进行中" ? L17Copy("分享给朋友，或者邀请俱乐部一起带团", "Share with friends, or invite clubs to co-host") : L17Copy("审核通过并开售后，玩家的报名会出现在这里", "Once approved and on sale, player sign-ups will appear here"),
                    actionTitle: status == "进行中" ? L17Copy("分享主题", "Share theme") : nil,
                    action: status == "进行中" ? { session.show(.share(shareText)) } : nil
                )
                .padding(.vertical, -L17Metric.stack)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(regs.enumerated()), id: \.element.0) { index, row in
                        if index > 0 { Divider().padding(.leading, CheinSpace.rowHeight + L17Metric.tight) }
                        Button(action: { session.go("order-detail", params: ["id": row.0]) }) {
                            HStack(spacing: L17Metric.stack) {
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
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .clipShape(Circle())
                                .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                                    L17Text(row.1, style: .body, weight: .medium)
                                    L17Text(L17Copy("\(row.2.zh) · 1 份 · ¥\(row.4)", "\(row.2.en) · 1 portion · ¥\(row.4)"), style: .caption, color: CheinColor.textTertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                L17Text(row.3, style: .caption, color: row.3.zh == "已核销" ? CheinColor.success : CheinColor.textSecondary)
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, L17Metric.inset)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L17PressStyle())
                        .l17ProjRise(index)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, L17Metric.inset)
            }
        }
    }

    private var themeCard: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SectionTitle(title: L17Copy("主题", "Themes")).padding(.horizontal, L17Metric.inset)
            Button(action: { session.go("topic-detail", params: ["id": playerTopicID, "host": "1"]) }) {
                HStack(spacing: L17Metric.stack) {
                    L17Mark(symbol: project.symbol, picture: project.cover).frame(width: CheinSpace.rowHeight + L17Metric.tight, height: CheinSpace.rowHeight + L17Metric.tight)
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                        L17Text(project.title, style: .body, weight: .semibold)
                        if !liveMode {
                            L17Text(L17Copy("城市定向 · 6 站", "City Orienteering · 6 stops"), style: .caption, color: CheinColor.textTertiary)
                        }
                        HStack(spacing: CheinRadius.xs / 4) {
                            L17Text(L17Copy("查看玩家视角", "View player view"), style: .footnote, weight: .semibold)
                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                        }
                        .padding(.top, L17Metric.tight)
                    }
                    Spacer(minLength: 0)
                }
                .padding(L17Metric.stack)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L17ProjCardPress())
            .padding(.horizontal, L17Metric.inset)
        }
    }

    private var auditPreview: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SectionTitle(title: L17Copy("审核记录", "Review history"), trailing: L17Copy("详情", "Details")) { session.show(.audit(project.id)) }
                .padding(.horizontal, L17Metric.inset)
            L17Card {
                if auditRows.isEmpty {
                    L17Text(L17Copy("还没有提交审核", "Nothing submitted for review yet"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                        .frame(maxWidth: .infinity)
                } else {
                    L17ProjTimeline(items: auditRows)
                }
            }
            .padding(.horizontal, L17Metric.inset)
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
                action: draft ? { session.go("project-edit", params: ["id": project.id]) } : nil
            ),
            L17ProjStep(
                title: L17Copy("平台审核", "Platform review"),
                phase: review || rejected ? 1 : (draft ? 0 : 2),
                link: review ? L17Copy("审核中", "Under review") : (rejected ? L17Copy("去修改", "Edit") : nil),
                action: rejected ? { session.go("project-edit", params: ["id": project.id]) } : nil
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
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(alignment: .firstTextBaseline, spacing: L17Metric.tight) {
                L17Text(L17Copy("进度", "Progress"), style: .title3, weight: .bold)
                L17Text(L17Copy("城市定向 · 主办", "City Orienteering · Hosted"), style: .footnote, color: CheinColor.textTertiary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.section)
            L17Card {
                let all = steps
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(all.enumerated()), id: \.offset) { index, item in
                        stepRow(item, last: index == all.count - 1)
                    }
                }
            }
            .padding(.horizontal, L17Metric.inset)
        }
    }

    private func stepRow(_ item: L17ProjStep, last: Bool) -> some View {
        let ring = CheinRadius.m + CheinRadius.xs / 4
        return HStack(alignment: .top, spacing: L17Metric.stack) {
            ZStack {
                Circle()
                    .strokeBorder(item.phase > 0 ? CheinColor.sealInk : CheinColor.textTertiary, lineWidth: CheinRadius.xs / 4)
                if item.phase == 2 {
                    Circle().fill(CheinColor.sealInk)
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
                    .fill(item.phase == 2 ? CheinColor.sealInk : CheinColor.secondaryFill)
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
            CheinButton(L17Copy("修改后重新提交", "Resubmit after editing").text(lang)) { session.go("project-edit", params: ["id": project.id]) }
        } else if status == "草稿" {
            CheinButton(L17Copy("继续编辑", "Continue editing").text(lang)) { session.go("project-edit", params: ["id": project.id]) }
        } else {
            CheinButton(L17Copy("编辑", "Edit").text(lang)) { session.go("project-edit", params: ["id": project.id]) }
        }
    }

    private var moreActions: [L17ProjAction] {
        [
            L17ProjAction(id: "detail-edit", title: L17Copy("编辑", "Edit"), symbol: "pencil") { session.go("project-edit", params: ["id": project.id]) },
            L17ProjAction(id: "detail-player", title: L17Copy("查看玩家视角", "View player view"), symbol: "eye") { session.go("topic-detail", params: ["id": playerTopicID]) },
            L17ProjAction(id: "detail-price", title: L17Copy("定价", "Pricing"), symbol: "yensign.circle") { session.go("topic-pricing", params: ["id": project.id]) },
            L17ProjAction(id: "detail-share", title: L17Copy("分享", "Share"), symbol: "square.and.arrow.up") { session.show(.share(shareText)) },
            L17ProjAction(id: "detail-audit", title: L17Copy("审核记录", "Review history"), symbol: "clock") { session.show(.audit(project.id)) },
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

    private var editActions: [L17ProjAction] {
        [
            L17ProjAction(id: "qa-edit", title: L17Copy("编辑", "Edit"), symbol: "pencil") { session.go("project-edit", params: ["id": project.id]) },
            L17ProjAction(id: "qa-price", title: L17Copy("定价", "Pricing"), symbol: "yensign.circle") { session.go("topic-pricing", params: ["id": project.id]) },
            L17ProjAction(id: "qa-tickets", title: L17Copy("票种", "Ticket type"), symbol: "ticket") { session.go("topic-tickets", params: ["id": project.id]) },
            L17ProjAction(id: "qa-player", title: L17Copy("查看玩家视角", "View player view"), symbol: "eye") { session.go("topic-detail", params: ["id": playerTopicID]) }
        ]
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(project.title.text(lang))"
    }

    private func handleDialog() {
        switch session.dialogPick {
        case "detail-to-draft" where liveMode:
            // Withdrawing a review has no my-project writer in Core.
            session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
        case "detail-unlisted" where liveMode:
            guard let ref = liveRef, let provider = L17Live.provider else { return }
            Task {
                switch await provider.l17ProjectAction(.setOnline(kind: ref.kind, id: ref.id, online: false)) {
                case .done:
                    baseStatus = "已下架"
                    L17LiveCache.projects[ref.kind] = nil
                    session.report(L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime"))
                case .failed(let message):
                    session.report(L17Copy(message.isEmpty ? "操作失败，请重试" : message, message.isEmpty ? "Couldn't finish. Please try again" : message))
                case .unavailable:
                    session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
                }
            }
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

/// Quick-action face: 52 pt round button over a caption.
struct L17ProjQuickFace: View {
    let symbol: String
    let title: CheinCopy

    var body: some View {
        VStack(spacing: L17Metric.tight) {
            L17Icon(name: symbol)
                .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                .background(CheinColor.surface, in: Circle())
            L17Text(title, style: .caption, weight: .medium, alignment: .center)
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
            L17ProjQuickFace(symbol: "pencil", title: title)
        }
        .menuOrder(.fixed)
    }
}
