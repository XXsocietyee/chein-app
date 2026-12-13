import SwiftUI
import CheinDesign

struct L17MyProjects: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @State private var tab = 0

    init(session: Binding<L17Session>) {
        _session = session
        let state = session.wrappedValue.pageState
        let initial = state == "templates" ? 2 : state == "activities" ? 1 : 0
        _tab = State(initialValue: initial)
    }

    var body: some View {
        L17Screen(title: L17Copy("我的项目", "My projects"), trailing: {
            L17IconButton(name: "plus", label: L17Copy("新建", "New")) {
                session.show(.menu(L17Menu(
                    id: "new",
                    title: L17Copy("新建", "New"),
                    items: [
                        L17MenuItem(id: "go-publish-topic", title: L17Copy("发布主题", "Publish theme")),
                        L17MenuItem(id: "go-publish-activity", title: L17Copy("发布单场活动", "Publish a single event")),
                        L17MenuItem(id: "go-publish-template", title: L17Copy("做一个玩法", "Make a game"))
                    ]
                )))
            }
        }) {
            L17Tabs(titles: [L17Copy("主题", "Themes"), L17Copy("活动", "Events"), L17Copy("模板", "Templates")], selection: $tab)
                .padding(.horizontal, L17Metric.inset)
            bodyForState
                .padding(.bottom, L17Metric.section)
        }
        .onChange(of: session.menuTick) { _, _ in handleMenu() }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
    }

    @ViewBuilder
    private var bodyForState: some View {
        switch session.pageState {
        case "signed-out":
            L17SignedOut(title: L17Copy("登录后查看我的项目", "Log in to view my projects")) {
                session.go("login")
            }
        case "loading":
            VStack(spacing: L17Metric.stack) {
                ProgressView()
                    .controlSize(.regular)
                    .tint(CheinColor.textSecondary)
                L17Text(L17Copy("项目加载中", "Loading project"), style: .footnote, color: CheinColor.textSecondary)
                L17Skeleton()
            }
            .frame(maxWidth: .infinity)
            .padding(.top, L17Metric.section)
        case "error":
            L17ErrorState(
                title: L17Copy("项目加载失败", "Couldn't load project"),
                detail: L17Copy("网络异常，请重试", "Network error. Please try again")
            ) { session.pageState = "normal" }
        case "empty":
            empty(for: tab)
        case "normal", "templates", "activities":
            list(for: tab)
        default:
            list(for: tab)
        }
    }

    @ViewBuilder
    private func list(for tab: Int) -> some View {
        let topics = live("topic")
        let activities = live("activity")
        let templates = live("template")
        switch tab {
        case 1:
            if activities.isEmpty { empty(for: 1) }
            else { VStack(spacing: L17Metric.stack) { ForEach(activities) { L17ProjectCard(project: $0, session: $session) } }.padding(L17Metric.inset) }
        case 2:
            if templates.isEmpty && saved.isEmpty { empty(for: 2) }
            else {
                VStack(spacing: L17Metric.stack) {
                    ForEach(saved) { item in
                        Button(action: { session.go("topic-template-detail") }) {
                            templateHeader(title: item.title, symbol: item.symbol, meta: L17Copy("主题模板", "Theme templates"))
                        }
                        .buttonStyle(L17PressStyle())
                    }
                    ForEach(templates) { L17TemplateCard(project: $0, session: $session) }
                }
                .padding(L17Metric.inset)
            }
        default:
            if topics.isEmpty { empty(for: 0) }
            else { VStack(spacing: L17Metric.stack) { ForEach(topics) { L17ProjectCard(project: $0, session: $session) } }.padding(L17Metric.inset) }
        }
    }

    private var saved: [L17Project] {
        var items = L17Data.topicTemplates.filter { !session.removed.contains($0.id) }
        for id in session.savedTemplateIDs {
            let project = L17Data.project(id)
            items.append(L17Project(id: "tt-\(id)", kind: "topic-template", title: project.title, status: "已上架", when: L17Copy("", ""), address: nil, signups: 0, views: 0, symbol: project.symbol))
        }
        return items
    }

    private func empty(for tab: Int) -> some View {
        switch tab {
        case 1:
            L17EmptyState(symbol: "calendar", title: L17Copy("还没有活动", "No events yet"), actionTitle: L17Copy("发布单场活动", "Publish a single event")) { session.go("publish-activity") }
        case 2:
            L17EmptyState(symbol: "sparkles", title: L17Copy("还没有模板", "No templates yet"), actionTitle: L17Copy("做一个玩法", "Make a game")) { session.go("publish-template") }
        default:
            L17EmptyState(symbol: "flag", title: L17Copy("还没有主题", "No themes yet"), actionTitle: L17Copy("去发布", "Post")) { session.go("publish-topic") }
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

    private func templateHeader(title: CheinCopy, symbol: String, meta: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: L17Metric.stack) {
            L17Mark(symbol: symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .title3, weight: .bold)
                L17Text(meta, style: .caption, color: CheinColor.textSecondary)
                    .padding(.horizontal, L17Metric.tight)
                    .padding(.vertical, L17Metric.tight)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            Spacer(minLength: 0)
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func handleMenu() {
        guard let id = session.menuPick else { return }
        if id == "go-publish-topic" { session.go("publish-topic") }
        else if id == "go-publish-activity" { session.go("publish-activity") }
        else if id == "go-publish-template" { session.go("publish-template") }
        else if id.hasPrefix("edit-") { session.go(id.contains("activity") ? "publish-activity" : "project-edit") }
        else if id.hasPrefix("audit-") { session.show(.audit(String(id.dropFirst(6)))) }
        else if id.hasPrefix("off-") { askUnlist(String(id.dropFirst(4))) }
        else if id.hasPrefix("on-") {
            let projectID = String(id.dropFirst(3))
            let project = L17Data.project(projectID)
            session.statusOverride[projectID] = project.kind == "activity" ? "报名中" : "进行中"
            session.report(L17Copy("操作成功", "Done"))
            } else if id.hasPrefix("save-") {
            let projectID = String(id.dropFirst(5))
            let project = L17Data.project(projectID)
            session.ask(L17Dialog(
                title: L17Copy("另存为模板", "Save as template"),
                message: L17Copy("「\(project.title.zh)」会出现在主题模板货架上，其他人可以复制它作为草稿起点。", "“\(project.title.en)” will appear on the theme template shelf, where others can copy it as a starting draft."),
                confirmTitle: L17Copy("另存为模板", "Save as template"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "confirm-save-\(projectID)"
            ))
        } else if id.hasPrefix("cancel-") {
            askCancel(String(id.dropFirst(7)))
        } else if id.hasPrefix("withdraw-") {
            let projectID = String(id.dropFirst(9))
            let project = L17Data.project(projectID)
            session.ask(L17Dialog(
                title: L17Copy("取消发布「\(project.title.zh)」？", "Unpublish “\(project.title.en)”?"),
                message: L17Copy("撤回审核后回到草稿，可以继续编辑再提交。", "After withdrawing from review, it returns to draft. Keep editing, then resubmit."),
                confirmTitle: L17Copy("取消发布", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                confirmID: "confirm-withdraw-\(projectID)"
            ))
        } else if id.hasPrefix("delete-") {
            askDelete(String(id.dropFirst(7)))
        } else if id.hasPrefix("applies-") {
            session.go("topic-merchant-info")
        }
    }

    private func handleDialog() {
        guard let id = session.dialogPick else { return }
        if id.hasPrefix("confirm-save-") {
            let projectID = String(id.dropFirst("confirm-save-".count))
            if !session.savedTemplateIDs.contains(projectID) { session.savedTemplateIDs.append(projectID) }
            session.report(L17Copy("已另存为主题模板", "Saved as a theme template"))
        } else if id.hasPrefix("confirm-withdraw-") {
            session.statusOverride[String(id.dropFirst("confirm-withdraw-".count))] = "草稿"
            session.report(L17Copy("已撤回，回到草稿", "Withdrawn, back to drafts"))
        } else if id.hasPrefix("confirm-off-") {
            session.statusOverride[String(id.dropFirst("confirm-off-".count))] = "已下架"
            session.report(L17Copy("操作成功", "Done"))
        } else if id.hasPrefix("confirm-cancel-") {
            let projectID = String(id.dropFirst("confirm-cancel-".count))
            session.statusOverride[projectID] = "已取消"
            let project = L17Data.project(projectID)
            session.report(project.kind == "activity" ? L17Copy("活动已取消", "Event canceled") : L17Copy("主题已取消", "Theme canceled"))
        } else if id.hasPrefix("confirm-delete-") {
            let projectID = String(id.dropFirst("confirm-delete-".count))
            withAnimation(CheinMotion.push) {
                session.removed.insert(projectID)
            }
            let project = L17Data.project(projectID)
            session.report(project.kind == "activity" ? L17Copy("场次已删除", "Session deleted") : L17Copy("路线已删除", "Route deleted"))
        } else if id.hasPrefix("confirm-delete-template-") {
            withAnimation(CheinMotion.push) {
                session.removed.insert(String(id.dropFirst("confirm-delete-template-".count)))
            }
            session.report(L17Copy("节点玩法已删除", "Stop gameplay deleted"))
        }
    }

    private func askUnlist(_ id: String) {
        let project = L17Data.project(id)
        session.ask(L17Dialog(
            title: L17Copy("下架「\(project.title.zh)」？", "Unpublish “\(project.title.en)”?"),
            message: L17Copy("下架后玩家看不到它，已售出的票不受影响，随时可以重新上架。", "Once unpublished, players can't see it; tickets already sold are unaffected, and you can republish anytime."),
            confirmTitle: L17Copy("下架", "Unpublish"),
            cancelTitle: L17Copy("取消", "Cancel"),
            confirmID: "confirm-off-\(id)"
        ))
    }

    private func askCancel(_ id: String) {
        let project = liveProject(id)
        let sold = project.sold > 0 ? project.sold : project.signups
        session.ask(L17Dialog(
            title: project.kind == "activity"
                ? L17Copy("取消这场活动并退款？", "Cancel this event and refund?")
                : L17Copy("取消「\(project.title.zh)」并退款？", "Cancel “\(project.title.en)” and refund?"),
            message: project.kind == "activity"
                ? L17Copy("将给 \(sold) 位已付款玩家全额退款，不可撤销。活动同时下架。", "\(sold) paid players will be fully refunded. This can't be undone. The event is also unpublished.")
                : L17Copy("将给 \(sold) 位已付款玩家全额退款，不可撤销。主题同时停售，名下场次一并取消。", "\(sold) paid players will be fully refunded. This can't be undone. The theme is also taken off sale and its sessions are canceled."),
            confirmTitle: L17Copy("取消并退款", "Cancel and refund"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "confirm-cancel-\(id)"
        ))
    }

    private func askDelete(_ id: String) {
        let project = liveProject(id)
        let activity = project.kind == "activity"
        session.ask(L17Dialog(
            title: activity
                ? L17Copy("删除场次「\(project.title.zh)」？", "Delete session “\(project.title.en)”?")
                : L17Copy("删除路线「\(project.title.zh)」？", "Delete route “\(project.title.en)”?"),
            message: activity
                ? L17Copy("只是想停止售卖的话，下架就够了。这一场的时间、名额和报名记录会一起删掉，此操作不可撤销。", "If you only want to stop selling, unlisting is enough. This session's time, spots, and sign-up records will be deleted together. This can't be undone.")
                : L17Copy("只是想让它不再出现在列表里的话，下架就够了。路线下的节点、玩法配置和已排的场次会一起删掉，此操作不可撤销。", "If you just want it out of the list, unlisting is enough. Nodes, game settings, and scheduled sessions under the route will be deleted together. This can't be undone."),
            confirmTitle: activity ? L17Copy("删除场次", "Delete session") : L17Copy("删除路线", "Delete route"),
            cancelTitle: L17Copy("取消", "Cancel"),
            destructive: true,
            confirmID: "confirm-delete-\(id)"
        ))
    }

    private func liveProject(_ id: String) -> L17Project {
        var project = L17Data.project(id)
        if let status = session.statusOverride[id] { project.status = status }
        return project
    }
}

struct L17ProjectCard: View {
    let project: L17Project
    @Binding var session: L17Session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: L17Metric.stack) {
                Button(action: open) {
                    L17Mark(symbol: project.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                }
                .buttonStyle(L17PressStyle())
                VStack(alignment: .leading, spacing: L17Metric.tight) {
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
                                .padding(.vertical, L17Metric.tight)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                        }
                        L17Text(project.when, style: .caption, color: CheinColor.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        L17Text(L17StatusCopy(project.status), style: .caption, weight: .semibold, color: statusColor)
                        if !project.invite, !menuItems.isEmpty {
                            L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) {
                                session.show(.menu(L17Menu(id: "pj-\(project.id)", title: project.title, items: menuItems)))
                            }
                        }
                    }
                    Button(action: open) {
                        L17Text(project.title, style: .title3, weight: .bold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(L17PressStyle())
                    if let address = project.address {
                        Button(action: { session.go("roam-map") }) {
                            L17Text(address, style: .caption, color: CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(L17PressStyle())
                        .accessibilityLabel(Text(L17Copy("在地图中打开 \(address.zh)", "Open in Maps \(address.en)").text(lang)))
                    }
                    if project.status == "未通过", let reason = project.reason {
                        L17Text(L17Copy("审核意见：\(reason.zh)", "Review comments: \(reason.en)"), style: .caption, color: CheinColor.destructive)
                    }
                }
            }
            .padding(.bottom, L17Metric.stack)
            Button(action: open) {
                L17Text(footer, style: .footnote, color: CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(L17PressStyle())
            .overlay(alignment: .top) { Divider() }
        }
        .padding(.horizontal, L17Metric.inset)
        .padding(.top, L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    @Environment(\.cheinLang) private var lang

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

    private var menuItems: [L17MenuItem] {
        let id = project.id
        let edit = L17MenuItem(id: "edit-\(project.kind)-\(id)", title: L17Copy("编辑", "Edit"))
        let audit = L17MenuItem(id: "audit-\(id)", title: L17Copy("审核记录", "Review history"))
        let delete = L17MenuItem(id: "delete-\(id)", title: L17Copy("删除", "Delete"), destructive: true)
        let off = L17MenuItem(id: "off-\(id)", title: L17Copy("下架", "Unpublish"))
        let on = L17MenuItem(id: "on-\(id)", title: L17Copy("上架", "Publish"))
        let save = L17MenuItem(id: "save-\(id)", title: L17Copy("另存为模板", "Save as template"))
        let cancel = L17MenuItem(id: "cancel-\(id)", title: project.kind == "activity" ? L17Copy("取消活动", "Cancel event") : L17Copy("取消主题并退款", "Cancel theme and refund"), destructive: true)
        let applies = L17MenuItem(id: "applies-\(id)", title: L17Copy("收到的申请", "Received requests"))
        let withdraw = L17MenuItem(id: "withdraw-\(id)", title: L17Copy("取消发布", "Unpublish"))
        switch project.status {
        case "进行中": return project.acceptsApplications ? [applies, off, cancel, save] : [off, cancel, save]
        case "报名中": return [edit, off, cancel]
        case "审核中": return [withdraw, audit]
        case "草稿": return [edit, delete]
        case "未通过": return [edit, audit, delete]
        case "已下架": return [edit, on, project.kind == "topic" ? save : nil, audit, delete].compactMap { $0 }
        case "已取消": return [delete]
        default: return []
        }
    }

    private func open() {
        if project.invite { session.go("topic-merchant-info") }
        else if project.kind == "activity" {
            session.go(project.status == "审核中" || project.status == "未通过" ? "publish-activity" : "activity-detail")
        } else {
            session.go("project-detail")
        }
    }
}

struct L17TemplateCard: View {
    let project: L17Project
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var market: String { session.market[project.id] ?? project.market }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            Button(action: { session.go("template-detail") }) {
                HStack(alignment: .top, spacing: L17Metric.stack) {
                    L17Mark(symbol: project.symbol).frame(width: L17Metric.cover, height: L17Metric.cover)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        HStack(alignment: .center, spacing: L17Metric.tight) {
                            L17Text(L17Copy("节点玩法", "Stop gameplay"), style: .caption, color: CheinColor.textSecondary)
                                .padding(.horizontal, L17Metric.tight)
                                .padding(.vertical, L17Metric.tight)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
                            L17Text(L17MarketCopy(market), style: .caption, color: CheinColor.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            L17Text(L17StatusCopy(project.shortStatus.zh.isEmpty ? project.status : project.shortStatus.zh), style: .caption, weight: .semibold, color: project.shortStatus.zh == "通过" ? CheinColor.success : CheinColor.textSecondary)
                        }
                        L17Text(project.title, style: .title3, weight: .bold)
                        L17Text(L17Copy("\(project.uses) 次引用 · \(project.minutes) 分钟", "\(project.uses) citations · \(project.minutes) min"), style: .caption, color: CheinColor.textTertiary)
                    }
                }
            }
            .buttonStyle(L17PressStyle())
            ops
        }
        .padding(L17Metric.inset)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var ops: some View {
        VStack(alignment: .trailing, spacing: L17Metric.tight) {
            Divider()
            L17Ops(spacing: L17Metric.tight) {
            if market == "none" {
                op(L17Copy("提交广场", "Submit to Plaza")) {
                    session.market[project.id] = "review"
                    session.report(L17Copy("已提交广场审核", "Submitted for Plaza review"))
                }
            }
            if market == "on" {
                op(L17Copy("从广场下架", "Remove from gallery")) {
                    session.ask(L17Dialog(
                        title: L17Copy("从广场下架", "Remove from gallery"),
                        message: L17Copy("下架后，其他人不能再从广场选用「\(project.title.zh)」。", "Once unpublished, others can no longer pick “\(project.title.en)”."),
                        confirmTitle: L17Copy("下架", "Unpublish"),
                        cancelTitle: L17Copy("取消", "Cancel"),
                        confirmID: "market-off-\(project.id)"
                    ))
                }
            }
            if market == "off" {
                op(L17Copy("重新上架", "Relist")) {
                    session.market[project.id] = "on"
                    session.report(L17Copy("已上架广场", "Listed on Plaza"))
                }
            }
            if market == "review" {
                op(L17Copy("撤回审核", "Withdraw from review")) {
                    session.market[project.id] = "none"
                    session.report(L17Copy("已撤回广场审核，可重新提交", "Plaza review withdrawn; you can resubmit"))
                }
            }
            if market != "none" {
                op(
                    L17Copy("审核记录", "Review history"),
                    label: L17Copy("查看\(project.title.zh)的审核记录", "View \(project.title.en)’s review history")
                ) { session.show(.audit(project.id)) }
            }
            op(
                L17Copy("编辑", "Edit"),
                label: L17Copy("编辑\(project.title.zh)", "Edit \(project.title.en)")
            ) { session.go("template-editor") }
            op(
                L17Copy("删除", "Delete"),
                destructive: true,
                label: L17Copy("删除\(project.title.zh)", "Delete \(project.title.en)")
            ) {
                session.ask(L17Dialog(
                    title: L17Copy("删除节点玩法「\(project.title.zh)」？", "Delete node game “\(project.title.en)”?"),
                    message: L17Copy("只是不想让别人再用的话，从玩法库下架就够了。已经引用了这个玩法的节点不受影响，此操作不可撤销。", "If you just don't want others using it, unlisting from the game library is enough. Nodes already using this game aren't affected. This can't be undone."),
                    confirmTitle: L17Copy("删除玩法", "Delete game"),
                    cancelTitle: L17Copy("取消", "Cancel"),
                    destructive: true,
                    confirmID: "confirm-delete-template-\(project.id)"
                ))
            }
        }
        .onChange(of: session.dialogTick) { _, _ in
            if session.dialogPick == "market-off-\(project.id)" {
                session.market[project.id] = "off"
                session.report(L17Copy("已从广场下架，可随时重新上架", "Removed from Plaza; you can relist anytime"))
            }
        }
        }
    }

    private func op(_ title: CheinCopy, destructive: Bool = false, label: CheinCopy? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L17Text(title, style: .caption, weight: .semibold, color: destructive ? CheinColor.destructive : CheinColor.textSecondary)
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: CheinHit.minimum)
                .overlay(Capsule().stroke(destructive ? CheinColor.destructive : CheinColor.textTertiary))
        }
        .buttonStyle(L17PressStyle())
        .accessibilityLabel(Text((label ?? title).text(lang)))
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

struct L17ProjectDetail: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @State private var rulesOpen = false

    private var project: L17Project { L17Data.project("pj1") }

    private var status: String {
        switch session.pageState {
        case "review": return "审核中"
        case "rejected": return "未通过"
        case "draft": return "草稿"
        case "empty": return "进行中"
        default: return "进行中"
        }
    }

    private var live: Bool { status == "进行中" || status == "已下架" }
    private var regs: [(String, CheinCopy, CheinCopy, CheinCopy, String)] {
        (session.pageState == "empty" || status != "进行中") ? [] : L17Data.regs
    }

    var body: some View {
        Group {
            if session.pageState == "loading" {
                VStack(alignment: .leading, spacing: 0) {
                    navBar
                    L17Skeleton(rows: 4)
                }
            } else if session.pageState == "error" {
                VStack(alignment: .leading, spacing: 0) {
                    navBar
                    L17ErrorState(title: L17Copy("项目加载失败", "Couldn't load project")) { session.pageState = "normal" }
                }
            } else {
                detail
            }
        }
        .onChange(of: session.menuTick) { _, _ in handleMenu() }
        .onChange(of: session.dialogTick) { _, _ in handleDialog() }
    }

    private var detail: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    hero
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(project.title, style: .title2, weight: .bold)
                        meta
                    }
                    .padding(L17Metric.inset)
                    banner
                    quickActions.padding(.vertical, L17Metric.inset)
                    metrics
                    signups
                    themeCard
                    auditPreview
                    progress
                        .padding(.bottom, L17Metric.section)
                }
            }
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                rules
                primary
            }
            .padding(L17Metric.inset)
            .background(CheinColor.ground)
        }
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            L17Mark(symbol: project.symbol)
                .frame(height: L17Metric.hero)
                .frame(maxWidth: .infinity)
                .clipShape(Rectangle())
                .overlay {
                    LinearGradient(
                        colors: [Color.clear, CheinColor.ground],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            navBar
                .frame(maxHeight: .infinity, alignment: .top)
            Button(action: { session.show(.audit(project.id)) }) {
                HStack(spacing: L17Metric.tight) {
                    Circle().fill(dot).frame(width: L17Metric.tight, height: L17Metric.tight)
                    L17Text(statusText, style: .footnote, weight: .semibold)
                }
                .padding(.horizontal, L17Metric.stack)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("状态：\(statusText.zh)，查看审核记录", "Status: \(statusText.en), review history").text(lang)))
            .padding(L17Metric.inset)
        }
    }

    private var navBar: some View {
        HStack {
            CheinBackButton {}
            Spacer()
            L17IconButton(name: "square.and.arrow.up", label: L17Copy("分享", "Share")) {
                session.show(.share(shareText))
            }
            L17IconButton(name: "ellipsis", label: L17Copy("更多", "More")) { session.show(.menu(moreMenu)) }
        }
        .padding(L17Metric.tight)
    }

    private var hours: CheinCopy {
        project.when.zh.isEmpty ? L17Copy("开放时间待定", "Opening hours TBD") : project.when
    }

    private var rejectReason: CheinCopy {
        L17Data.project("pj4").reason ?? L17Copy("封面图包含第三方商标，请替换后重新提交", "The cover image contains a third-party trademark. Please replace it and resubmit")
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
        HStack(spacing: L17Metric.tight) {
            Button(action: { session.go("project-edit") }) {
                chip(hours, symbol: "calendar")
            }
            .buttonStyle(L17PressStyle())
            Button(action: { session.report(L17Copy("你是这条主题的主办方", "You're the host of this theme")) }) {
                chip(L17Copy("主办", "Host"), symbol: nil)
            }
            .buttonStyle(L17PressStyle())
            if !regs.isEmpty {
                Button(action: { session.go("order-list") }) {
                    chip(L17Copy("已售 \(regs.count) 份", "Sold \(regs.count)"), symbol: nil)
                }
                .buttonStyle(L17PressStyle())
            }
        }
    }

    private func chip(_ title: CheinCopy, symbol: String?) -> some View {
        HStack(spacing: L17Metric.tight) {
            if let symbol { L17Icon(name: symbol, style: .caption, color: CheinColor.textSecondary) }
            L17Text(title, style: .caption, color: CheinColor.textSecondary)
        }
        .padding(.horizontal, L17Metric.stack)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.secondaryFill, in: Capsule())
    }

    @ViewBuilder
    private var banner: some View {
        if status == "审核中" {
            L17Banner(symbol: "clock", text: L17Copy("平台审核中，通常 1 个工作日内完成", "Platform review in progress, usually done within 1 business day"), tone: CheinColor.warning, actionTitle: L17Copy("查看", "View")) { session.show(.audit(project.id)) }
                .padding(.horizontal, L17Metric.inset)
        } else if status == "未通过" {
            L17Banner(symbol: "exclamationmark.triangle", text: L17Copy("审核未通过：\(rejectReason.zh)", "Not approved: \(rejectReason.en)"), tone: CheinColor.destructive, actionTitle: L17Copy("申诉", "Appeal")) { session.show(.audit(project.id)) }
                .padding(.horizontal, L17Metric.inset)
        } else if status == "草稿" {
            L17Banner(symbol: "pencil", text: L17Copy("草稿还没有提交审核，玩家看不到", "The draft hasn’t been submitted for review; players can’t see it"), actionTitle: L17Copy("继续编辑", "Continue editing")) { session.go("project-edit") }
                .padding(.horizontal, L17Metric.inset)
        }
    }

    private var quickActions: some View {
        HStack {
            qa("person.2", L17Copy("俱乐部", "Club")) { session.show(.clubs) }
            qa("storefront", L17Copy("商家", "Merchant")) { session.show(.merchants) }
            qa("person", L17Copy("客户", "Customers")) { session.show(.customers) }
            qa("qrcode", L17Copy("二维码", "QR code")) { session.show(.qr) }
            qa("pencil", L17Copy("更多", "More")) { session.show(.menu(editMenu)) }
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func qa(_ symbol: String, _ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: L17Metric.tight) {
                L17Icon(name: symbol)
                    .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                    .background(CheinColor.surface, in: Circle())
                L17Text(title, style: .caption, alignment: .center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
    }

    private var metrics: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SectionTitle(title: L17Copy("概览", "Overview"), trailing: L17Copy("结算", "Checkout")) { session.go("earnings") }
            metricRow([
                (regs.count.description, L17Copy("报名", "Sign up"), { session.show(.customers) }),
                (status == "草稿" ? "0" : "\(project.views)", L17Copy("浏览", "Browse"), { session.report(L17Copy("近 30 天浏览 \(project.views) 次", "Viewed in last 30 days \(project.views) times")) }),
                ("¥\(L17Data.money(Double(regs.count * project.price)))", L17Copy("收入", "Income"), { session.go("income-detail") })
            ])
            L17SectionTitle(title: L17Copy("售卖", "On sale"), trailing: L17Copy("定价", "Pricing")) { session.go("topic-pricing") }
            metricRow([
                ("\(regs.count)", L17Copy("已售份数", "Copies sold"), { session.go("order-list") }),
                ("\(live ? 4 : 0)", L17Copy("已招节点", "Nodes recruited"), { session.show(.merchants) }),
                ("\(live ? 1 : 0)", L17Copy("合作俱乐部", "Partner clubs"), { session.show(.clubs) })
            ])
            if !regs.isEmpty {
                L17SectionTitle(title: L17Copy("核销", "Redeem"), trailing: L17Copy("台账", "Ledger")) { session.go("order-list") }
                metricRow([
                    ("2", L17Copy("待核销", "Awaiting redemption"), { session.show(.customers) }),
                    ("1", L17Copy("已核销", "Redeemed"), { session.show(.customers) })
                ])
            }
        }
        .padding(.horizontal, L17Metric.inset)
    }

    private func metricRow(_ items: [(String, CheinCopy, () -> Void)]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                if index > 0 { Divider() }
                Button(action: item.2) {
                    VStack(spacing: L17Metric.tight) {
                        L17Text(L17Copy(item.0, item.0), style: .title3, weight: .bold, alignment: .center)
                        L17Text(item.1, style: .caption, color: CheinColor.textTertiary, alignment: .center)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L17PressStyle())
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private var signups: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(alignment: .firstTextBaseline) {
                L17Text(L17Copy("报名", "Sign up"), style: .title3, weight: .bold)
                L17Text(L17Copy("\(regs.count) 人", "\(regs.count) people"), style: .footnote, color: CheinColor.textTertiary)
                Spacer(minLength: L17Metric.tight)
                if !regs.isEmpty {
                    L17TextLink(title: L17Copy("全部", "All")) { session.show(.customers) }
                }
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.section)
            if regs.isEmpty {
                L17EmptyState(
                    symbol: "person.2",
                    title: status == "进行中" ? L17Copy("还没有人报名", "Nobody has signed up yet") : L17Copy("开售后这里会显示报名", "Sign-ups appear here once on sale"),
                    detail: status == "进行中" ? L17Copy("分享给朋友，或者邀请俱乐部一起带团", "Share with friends, or invite clubs to co-host") : L17Copy("审核通过并开售后，玩家的报名会出现在这里", "Once approved and on sale, player sign-ups will appear here"),
                    actionTitle: status == "进行中" ? L17Copy("分享主题", "Share theme") : nil,
                    action: status == "进行中" ? { session.show(.share(shareText)) } : nil
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(regs, id: \.0) { row in
                        Button(action: { session.go("order-detail") }) {
                            HStack(spacing: L17Metric.stack) {
                                L17Text(L17Copy(String(row.1.zh.prefix(1)), String(row.1.en.prefix(1))), style: .body, weight: .semibold, alignment: .center)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: Circle())
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Text(row.1, style: .body, weight: .semibold)
                                    L17Text(L17Copy("\(row.2.zh) · 1 份 · ¥\(row.4)", "\(row.2.en) · 1 portions · ¥\(row.4)"), style: .caption, color: CheinColor.textTertiary)
                                }
                                Spacer()
                                L17Text(row.3, style: .caption, color: row.3.zh == "已核销" ? CheinColor.success : CheinColor.textSecondary)
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, L17Metric.inset)
                        }
                        .buttonStyle(L17PressStyle())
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
            Button(action: { session.go("topic-detail") }) {
                HStack(spacing: L17Metric.stack) {
                    L17Mark(symbol: project.symbol).frame(width: L17Metric.row, height: L17Metric.row)
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(project.title, style: .body, weight: .semibold)
                        L17Text(L17Copy("城市定向 · 6 站", "City Orienteering · 6 stops"), style: .caption, color: CheinColor.textTertiary)
                        HStack(spacing: L17Metric.tight) {
                            L17Text(L17Copy("查看玩家视角", "View player view"), style: .subhead, weight: .semibold)
                            L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                        }
                    }
                    Spacer()
                }
                .padding(L17Metric.inset)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L17PressStyle())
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
                    VStack(alignment: .leading, spacing: L17Metric.stack) {
                        ForEach(auditRows, id: \.1.zh) { row in
                            HStack(alignment: .top, spacing: L17Metric.stack) {
                                Circle().fill(row.0).frame(width: L17Metric.stack, height: L17Metric.stack).padding(.top, L17Metric.tight)
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Text(row.1, style: .body)
                                    L17Text(row.2, style: .caption, color: CheinColor.textTertiary)
                                }
                            }
                        }
                        if session.appealed.contains(project.id) {
                            HStack(alignment: .top, spacing: L17Metric.stack) {
                                Circle().fill(CheinColor.warning).frame(width: L17Metric.stack, height: L17Metric.stack).padding(.top, L17Metric.tight)
                                VStack(alignment: .leading, spacing: L17Metric.tight) {
                                    L17Text(L17Copy("申诉", "Appeal"), style: .body)
                                    L17Text(L17Copy("已提交，等待平台复核", "Submitted, awaiting platform re-review"), style: .caption, color: CheinColor.textTertiary)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, L17Metric.inset)
        }
    }

    private var auditRows: [(Color, CheinCopy, CheinCopy)] {
        switch status {
        case "未通过":
            return [
                (CheinColor.success, L17Copy("提交审核", "Submit for review"), L17Copy("12月5日 18:20", "Dec 5, 18:20")),
                (CheinColor.destructive, L17Copy("审核未通过", "Not approved"), rejectReason)
            ]
        case "审核中":
            return [
                (CheinColor.success, L17Copy("提交审核", "Submit for review"), L17Copy("12月10日 09:12", "Dec 10, 09:12")),
                (CheinColor.warning, L17Copy("等待平台审核", "Awaiting platform review"), L17Copy("通常 1 个工作日内完成", "Usually done within 1 business day"))
            ]
        case "草稿":
            return []
        default:
            return [
                (CheinColor.success, L17Copy("提交审核", "Submit for review"), L17Copy("12月1日 10:02", "Dec 1, 10:02")),
                (CheinColor.success, L17Copy("平台审核通过", "Platform review passed"), L17Copy("12月1日 15:40", "Dec 1, 15:40")),
                (CheinColor.success, L17Copy("开始售票", "Start selling tickets"), L17Copy("12月2日 00:00", "Dec 2, 00:00"))
            ]
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            HStack(alignment: .firstTextBaseline) {
                L17Text(L17Copy("进度", "Progress"), style: .title3, weight: .bold)
                Spacer(minLength: L17Metric.tight)
                L17Text(L17Copy("城市定向 · 主办", "City Orienteering · Hosted"), style: .footnote, color: CheinColor.textTertiary)
            }
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, L17Metric.section)
            L17Card {
                VStack(alignment: .leading, spacing: L17Metric.stack) {
                    step(L17Copy("发布主题", "Publish theme"), done: status != "草稿", now: status == "草稿", link: status == "草稿" ? L17Copy("继续编辑", "Continue editing") : nil, tappable: status == "草稿") { session.go("project-edit") }
                    step(L17Copy("平台审核", "Platform review"), done: status != "草稿" && status != "审核中" && status != "未通过", now: status == "审核中" || status == "未通过", link: status == "未通过" ? L17Copy("去修改", "Edit") : (status == "审核中" ? L17Copy("审核中", "Under review") : nil), tappable: status == "未通过") { session.go("project-edit") }
                    step(L17Copy("招募节点", "Recruiting node"), done: false, now: live, link: live ? L17Copy("4/6 站", "4/6 stops") : nil, tappable: false) {}
                    if live {
                        HStack(spacing: L17Metric.tight) {
                            L17Icon(name: "checkmark", style: .caption, color: CheinColor.success)
                            L17Text(L17Copy("已承接 4 站", "Taken: 4 stops"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        HStack(spacing: L17Metric.tight) {
                            L17Icon(name: "clock", style: .caption, color: CheinColor.textSecondary)
                            L17Text(L17Copy("还差 2 站没人接", "2 stops still unclaimed"), style: .footnote, color: CheinColor.textSecondary)
                            Spacer(minLength: L17Metric.tight)
                            Button(action: { session.show(.merchants) }) {
                                HStack(spacing: L17Metric.tight) {
                                    L17Text(L17Copy("去招商", "Recruit merchants"), style: .footnote, weight: .semibold)
                                    L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textSecondary)
                                }
                                .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L17PressStyle())
                        }
                    }
                    step(L17Copy("开售", "On sale"), done: live, now: false, link: nil, tappable: false) {}
                    step(L17Copy("结算", "Checkout"), done: false, now: false, link: live ? L17Copy("活动结束后", "After the event ends") : nil, tappable: false) {}
                }
            }
            .padding(.horizontal, L17Metric.inset)
        }
    }

    private func step(_ title: CheinCopy, done: Bool, now: Bool, link: CheinCopy?, tappable: Bool, action: @escaping () -> Void) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.chein(.body))
                .foregroundStyle(done || now ? CheinColor.sealInk : CheinColor.textTertiary)
            L17Text(title, style: .body, weight: .semibold)
            Spacer(minLength: L17Metric.tight)
            if let link {
                if tappable {
                    Button(action: action) {
                        L17Text(link, style: .footnote, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L17PressStyle())
                } else {
                    L17Text(link, style: .footnote, color: CheinColor.textTertiary)
                }
            }
        }
    }

    private var rules: some View {
        Button(action: { rulesOpen.toggle() }) {
            HStack(alignment: .top, spacing: L17Metric.tight) {
                L17Icon(name: "info.circle", style: .footnote, color: CheinColor.textSecondary)
                L17Text(rulesOpen
                        ? L17Copy("开卖后日期、节点和票价不能再改，名称、描述和封面可以随时改。", "Once on sale, dates, nodes, and ticket prices can't be changed; the name, description, and cover can be edited anytime.")
                        : L17Copy("哪些内容还能改", "What can still be changed"),
                        style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: L17Metric.tight)
                L17Icon(name: "chevron.right", style: .caption, color: CheinColor.textTertiary)
                    .rotationEffect(.degrees(rulesOpen ? 90 : 0))
                    .animation(CheinMotion.press, value: rulesOpen)
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L17PressStyle())
    }

    private var primary: some View {
        Group {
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
                CheinButton(L17Copy("修改后重新提交", "Resubmit after editing").text(lang)) { session.go("project-edit") }
            } else if status == "草稿" {
                CheinButton(L17Copy("继续编辑", "Continue editing").text(lang)) { session.go("project-edit") }
            } else {
                CheinButton(L17Copy("编辑", "Edit").text(lang)) { session.go("project-edit") }
            }
        }
    }

    private var moreMenu: L17Menu {
        L17Menu(id: "detail-more", title: nil, items: [
            L17MenuItem(id: "detail-edit", title: L17Copy("编辑", "Edit")),
            L17MenuItem(id: "detail-player", title: L17Copy("查看玩家视角", "View player view")),
            L17MenuItem(id: "detail-price", title: L17Copy("定价", "Pricing")),
            L17MenuItem(id: "detail-share", title: L17Copy("分享", "Share")),
            L17MenuItem(id: "detail-audit", title: L17Copy("审核记录", "Review history")),
            L17MenuItem(id: "detail-off", title: L17Copy("下架", "Unpublish"), destructive: true)
        ])
    }

    private var editMenu: L17Menu {
        L17Menu(id: "detail-edit-menu", title: nil, items: [
            L17MenuItem(id: "detail-edit", title: L17Copy("编辑", "Edit")),
            L17MenuItem(id: "detail-price", title: L17Copy("定价", "Pricing")),
            L17MenuItem(id: "detail-tickets", title: L17Copy("票种", "Ticket type")),
            L17MenuItem(id: "detail-player", title: L17Copy("查看玩家视角", "View player view"))
        ])
    }

    private var shareText: String {
        let brand = lang == .en ? "Chein" : "城瘾"
        return "\(brand) · \(project.title.text(lang))"
    }

    private func handleMenu() {
        switch session.menuPick {
        case "detail-edit": session.go("project-edit")
        case "detail-player": session.go("topic-detail")
        case "detail-price": session.go("topic-pricing")
        case "detail-tickets": session.go("topic-tickets")
        case "detail-share": session.show(.share(shareText))
        case "detail-audit": session.show(.audit(project.id))
        case "detail-off":
            session.ask(L17Dialog(
                title: L17Copy("下架这条主题？", "Unpublish this theme?"),
                message: L17Copy("下架后玩家看不到它，已售出的票不受影响，随时可以重新上架。", "Once unpublished, players can't see it; tickets already sold are unaffected, and you can republish anytime."),
                confirmTitle: L17Copy("下架", "Unpublish"),
                cancelTitle: L17Copy("取消", "Cancel"),
                destructive: true,
                confirmID: "detail-unlisted"
            ))
        default: break
        }
    }

    private func handleDialog() {
        switch session.dialogPick {
        case "detail-to-draft":
            session.pageState = "draft"
            session.report(L17Copy("已撤回，回到草稿", "Withdrawn, back to drafts"))
        case "detail-unlisted":
            session.report(L17Copy("已下架，可随时重新上架", "Unlisted; you can relist anytime"))
        default: break
        }
    }
}

struct L17OwnedSheets: View {
    let item: L17Presented
    @Binding var session: L17Session

    var body: some View {
        switch item {
        case .audit(let id):
            L17AuditBody(projectID: id, session: $session)
        case .appeal(let id):
            L17AppealBody(projectID: id, session: $session)
        case .clubs:
            L17ClubsBody(session: $session)
        case .merchants:
            L17MerchantsBody(session: $session)
        case .customers:
            L17CustomersBody(session: $session)
        case .broadcast:
            L17BroadcastBody(session: $session)
        case .qr:
            L17QRBody(session: $session)
        default:
            L17SheetRouter(item: item, session: $session)
        }
    }
}

struct L17AuditBody: View {
    let projectID: String
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    private var project: L17Project { L17Data.project(projectID) }

    private var status: String {
        switch session.pageState {
        case "rejected": return "未通过"
        case "review": return "审核中"
        case "draft": return "草稿"
        default: return project.status
        }
    }

    private var rows: [(CheinCopy, CheinCopy)] {
        if status == "未通过" {
            return [
                (L17Copy("提交审核", "Submit for review"), L17Copy("12月5日 18:20", "Dec 5, 18:20")),
                (L17Copy("审核未通过", "Not approved"), project.reason ?? L17Copy("封面图包含第三方商标，请替换后重新提交", "The cover image contains a third-party trademark. Please replace it and resubmit"))
            ]
        }
        if status == "审核中" {
            return [
                (L17Copy("提交审核", "Submit for review"), L17Copy("12月10日 09:12", "Dec 10, 09:12")),
                (L17Copy("等待平台审核", "Awaiting platform review"), L17Copy("通常 1 个工作日内完成", "Usually done within 1 business day"))
            ]
        }
        if status == "草稿" { return [] }
        if project.kind == "template" {
            return [
                (L17Copy("提交广场审核", "Submit to Plaza for review"), L17Copy("11月28日 11:30", "Nov 28, 11:30")),
                (L17Copy("广场审核通过", "Plaza review approved"), L17Copy("12月1日 10:05", "Dec 1, 10:05"))
            ]
        }
        return [
            (L17Copy("提交审核", "Submit for review"), L17Copy("12月1日 10:02", "Dec 1, 10:02")),
            (L17Copy("平台审核通过", "Platform review passed"), L17Copy("12月1日 15:40", "Dec 1, 15:40")),
            (L17Copy("开始售票", "Start selling tickets"), L17Copy("12月2日 00:00", "Dec 2, 00:00"))
        ]
    }

    var body: some View {
        let appealed = session.appealed.contains(projectID)
        let photos = session.appealPhotos[projectID] ?? 0
        return VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("审核记录", "Review history")) { session.presented = nil }
            if rows.isEmpty {
                L17Text(L17Copy("暂无记录", "No records"), style: .footnote, color: CheinColor.textTertiary, alignment: .center)
                    .frame(maxWidth: .infinity)
            } else {
                ForEach(rows, id: \.0.zh) { row in
                    VStack(alignment: .leading, spacing: L17Metric.tight) {
                        L17Text(row.0, style: .body, weight: .semibold)
                        L17Text(row.1, style: .footnote, color: CheinColor.textTertiary)
                    }
                }
            }
            if appealed {
                L17Text(
                    photos > 0
                        ? L17Copy("已提交，等待平台复核 · \(photos) 张图片", "Submitted, awaiting platform re-review · \(photos) images")
                        : L17Copy("已提交，等待平台复核", "Submitted, awaiting platform re-review"),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            if status == "未通过" && !appealed {
                CheinButton(L17Copy("申诉", "Appeal").text(lang)) { session.show(.appeal(projectID)) }
            }
            if appealed {
                CheinButton(L17Copy("读取原申诉结果", "Load original appeal result").text(lang), kind: .secondary) {
                    session.report(L17Copy("原申诉结果：平台复核中", "Original appeal result: Under platform review"))
                }
            }
            CheinButton(L17Copy("关闭", "Close").text(lang), kind: .secondary) { session.presented = nil }
        }
        .padding(L17Metric.inset)
    }
}

struct L17AppealBody: View {
    let projectID: String
    @Binding var session: L17Session
    @State private var reason = ""
    @State private var photos = 0
    @Environment(\.cheinLang) private var lang

    private var ready: Bool { !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { L17Copy("申诉理由", "Appeal reason") }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("申诉", "Appeal"), isComplete: ready, missing: missing, onConfirm: submit) { session.presented = nil }
            L17Text(L17Copy("写清你认为处理有误的理由（500 字内），每条内容只能申诉一次", "Explain why you think this was handled wrongly (within 500 characters). Each item can be appealed only once."), style: .footnote, color: CheinColor.textSecondary)
            CheinField(missing.text(lang), text: $reason)
                .accessibilityLabel(Text(missing.text(lang)))
                .onChange(of: reason) { _, new in
                    if new.count > 500 { reason = String(new.prefix(500)) }
                }
            HStack {
                L17Text(L17Copy("每条内容只能申诉一次", "Each item can be appealed only once"), style: .caption, color: CheinColor.textTertiary)
                Spacer()
                L17Text(L17Copy("\(min(reason.count, 500))/500", "\(min(reason.count, 500))/500"), style: .caption, color: CheinColor.textTertiary)
            }
            L17Text(L17Copy("申诉图片（选填，最多 6 张）", "Appeal images (optional, up to 6)"), style: .footnote, color: CheinColor.textSecondary)
            HStack(spacing: L17Metric.tight) {
                ForEach(0..<photos, id: \.self) { _ in
                    Button(action: { photos = max(0, photos - 1) }) {
                        L17Mark(symbol: "photo").frame(width: L17Metric.cover, height: L17Metric.cover)
                    }
                    .buttonStyle(L17PressStyle())
                    .accessibilityLabel(Text(L17Copy("移除附件", "Remove attachment").text(lang)))
                }
                Button(action: addPhoto) {
                    L17Icon(name: "plus").frame(width: L17Metric.cover, height: L17Metric.cover)
                }
                .buttonStyle(L17PressStyle())
                .accessibilityLabel(Text(L17Copy("添加申诉图片", "Add appeal images").text(lang)))
            }
            L17Commit(title: L17Copy("提交申诉", "Submit appeal"), isComplete: ready, missing: missing, action: submit)
            CheinButton(L17Copy("返回审核记录", "Back to review history").text(lang), kind: .secondary) { session.show(.audit(projectID)) }
        }
        .padding(L17Metric.inset)
    }

    private func addPhoto() {
        if photos >= 6 {
            session.report(L17Copy("最多 6 张", "Up to 6 photos"))
            return
        }
        photos += 1
    }

    private func submit() {
        guard ready else {
            session.report(missing)
            return
        }
        session.appealed.insert(projectID)
        session.appealPhotos[projectID] = photos
        session.presented = nil
        session.report(L17Copy("申诉已提交，正在核对结果", "Appeal submitted; verifying the result"))
    }
}

struct L17ClubsBody: View {
    @Binding var session: L17Session
    @State private var invited: Set<String> = []
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("合作俱乐部", "Partner clubs")) { session.presented = nil }
                HStack {
                    stat("1", L17Copy("已合作", "Partnered"))
                    stat("1", L17Copy("等回复", "Awaiting reply"))
                    stat("2", L17Copy("可邀约", "Can be invited"))
                }
                L17Text(L17Copy("已邀约", "Invited"), style: .title3, weight: .semibold)
                club(L17Copy("外滩夜行俱乐部", "Bund Night Walk Club"), L17Copy("已接受 · 负责人 阿柚", "Accepted · Lead: A-You"))
                club(L17Copy("苏州河摄影社", "Suzhou Creek Photo Club"), L17Copy("已读 · 等回复", "Read · Awaiting reply"))
                L17Text(L17Copy("可以邀约的俱乐部", "Clubs you can invite"), style: .title3, weight: .semibold)
                invite("c3", L17Copy("寻味城市小队", "Taste the City squad"), L17Copy("上海 · 12 位成员", "Shanghai · 12 members"))
                invite("c4", L17Copy("静安城市漫步团", "Jing'an City Walk Club"), L17Copy("上海 · 31 位成员", "Shanghai · 31 members"))
            }
            .padding(L17Metric.inset)
        }
    }

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .title2, weight: .bold, alignment: .center)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
    }

    private func club(_ title: CheinCopy, _ sub: CheinCopy) -> some View {
        Button(action: { session.presented = nil; session.go("club-detail") }) {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .body, weight: .semibold)
                L17Text(sub, style: .caption, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        }
        .buttonStyle(L17PressStyle())
    }

    private func invite(_ id: String, _ title: CheinCopy, _ sub: CheinCopy) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: L17Metric.tight) {
                L17Text(title, style: .body, weight: .semibold)
                L17Text(sub, style: .caption, color: CheinColor.textSecondary)
            }
            Spacer()
            Button(action: {
                invited.insert(id)
                session.report(L17Copy("已发出邀约", "Invite sent"))
            }) {
                L17Text(invited.contains(id) ? L17Copy("已发出邀约", "Invite sent") : L17Copy("邀约", "Invite"), style: .footnote, weight: .semibold)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            Button(action: { session.presented = nil; session.go("club-detail") }) {
                L17Text(L17Copy("主页", "Profile"), style: .footnote, weight: .semibold)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
        }
    }
}

struct L17MerchantsBody: View {
    @Binding var session: L17Session

    private var nodes: [L17Node] { L17Data.chapters.flatMap(\.nodes) }
    private var taken: [CheinCopy] {
        [
            L17Copy("思南咖啡", "Sinan Cafe"),
            L17Copy("周公馆书店", "Zhou Residence Bookstore"),
            L17Copy("音乐厅小卖部", "Concert hall snack shop"),
            L17Copy("大世界面包房", "Great World bakery")
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: L17Metric.stack) {
                L17SheetHeader(title: L17Copy("招商", "Merchant recruitment")) { session.presented = nil }
                HStack {
                    stat("4/6", L17Copy("已招站点", "Stops recruited"))
                    stat("1", L17Copy("待处理申请", "Pending requests"))
                    stat("2", L17Copy("还没人接", "Nobody has taken it yet"))
                }
                ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                    Button(action: {
                        session.presented = nil
                        session.go(index < taken.count ? "topic-merchant-info" : "topic-merchant-apply")
                    }) {
                        HStack {
                            VStack(alignment: .leading, spacing: L17Metric.tight) {
                                L17Text(node.name, style: .body, weight: .semibold)
                                L17Text(index < taken.count ? L17Copy("已承接 · \(taken[index].zh)", "Taken · \(taken[index].en)") : L17Copy("还没人接 · 分润档", "Nobody has taken it yet · Revenue-share tier"), style: .caption, color: CheinColor.textSecondary)
                            }
                            Spacer()
                            L17Text(index < taken.count ? L17Copy("已承接", "Taken") : L17Copy("招商", "Merchant recruitment"), style: .caption, weight: .semibold)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L17PressStyle())
                }
                CheinButton(L17Copy("收到的申请（1）", "Received requests (1)").text(lang)) {
                    session.presented = nil
                    session.go("topic-merchant-info")
                }
            }
            .padding(L17Metric.inset)
        }
    }

    @Environment(\.cheinLang) private var lang

    private func stat(_ value: String, _ label: CheinCopy) -> some View {
        VStack(spacing: L17Metric.tight) {
            L17Text(L17Copy(value, value), style: .title3, weight: .bold, alignment: .center)
            L17Text(label, style: .caption, color: CheinColor.textTertiary, alignment: .center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
    }
}

struct L17CustomersBody: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("客户", "Customers")) { session.presented = nil }
            ForEach(L17Data.regs, id: \.0) { row in
                Button(action: { session.presented = nil; session.go("order-detail") }) {
                    HStack {
                        VStack(alignment: .leading, spacing: L17Metric.tight) {
                            L17Text(row.1, style: .body, weight: .semibold)
                            L17Text(L17Copy("\(row.2.zh) · 1 份", "\(row.2.en) · 1 portions"), style: .caption, color: CheinColor.textSecondary)
                        }
                        Spacer()
                        L17Text(row.3, style: .caption)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                }
                .buttonStyle(L17PressStyle())
            }
            CheinButton(L17Copy("定向广播", "Targeted broadcast").text(lang)) { session.show(.broadcast) }
        }
        .padding(L17Metric.inset)
    }
}

struct L17BroadcastBody: View {
    @Binding var session: L17Session
    @State private var text = ""
    @Environment(\.cheinLang) private var lang

    private var ready: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var missing: CheinCopy { L17Copy("广播内容", "Broadcast content") }

    var body: some View {
        VStack(alignment: .leading, spacing: L17Metric.stack) {
            L17SheetHeader(title: L17Copy("定向广播", "Targeted broadcast"), isComplete: ready, missing: missing, onConfirm: send) { session.presented = nil }
            L17Text(L17Copy("写给已购票玩家的一段通知（例如集合地点变更）", "A notice for ticketed players (e.g., meeting point change)"), style: .footnote, color: CheinColor.textSecondary)
            CheinField(missing.text(lang), text: $text)
                .accessibilityLabel(Text(missing.text(lang)))
            L17Commit(title: L17Copy("发送", "Send"), isComplete: ready, missing: missing, action: send)
        }
        .padding(L17Metric.inset)
    }

    private func send() {
        guard ready else {
            session.report(missing)
            return
        }
        session.presented = nil
        session.report(L17Copy("已发送给 3 位玩家", "Sent to 3 players"))
    }
}

struct L17QRBody: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: L17Metric.inset) {
            L17SheetHeader(title: L17Copy("主题二维码", "Theme QR code")) { session.presented = nil }
            L17Mark(symbol: "qrcode").frame(width: L17Metric.hero, height: L17Metric.hero)
            L17Text(L17Copy("玩家扫码直接进入主题购票页", "Players scan the code to go straight to the theme ticket page"), style: .footnote, color: CheinColor.textSecondary, alignment: .center)
            CheinButton(L17Copy("保存图片", "Save image").text(lang)) {
                session.report(L17Copy("已保存到相册", "Saved to Photos"))
            }
        }
        .padding(L17Metric.inset)
    }
}
