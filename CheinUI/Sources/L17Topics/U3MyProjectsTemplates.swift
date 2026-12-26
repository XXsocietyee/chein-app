import Combine
import CheinRoute
import PhotosUI
import SwiftUI
import CheinDesign

// MARK: - my-projects › 模板 (u3, 12-22)
//
// Owner 12-22: 我的模板 moves into the 模板 tab of 我的项目, as in the mini-program. This file is the tab's content
// (`U3MyProjectsTemplatesPane`), the swap that puts it in `L17MyProjects` (`.u3MyProjectsTemplates`, one Shared
// entry) and the redirect that keeps the old id my-templates working (`U3MyProjectsTemplatesRedirect`).
// The 主题 and 活动 tabs stay `L17MyProjects`' own.

extension View {
    /// In `L17MyProjects.body`, after `bodyForState`: shows the new 模板 tab when it is selected.
    func u3MyProjectsTemplates(tab: Int, phase: String, session: Binding<L17Session>) -> some View {
        modifier(U3MyProjectsTemplatesSwap(tab: tab, phase: phase, session: session))
    }
}

struct U3MyProjectsTemplatesSwap: ViewModifier {
    let tab: Int
    let phase: String
    @Binding var session: L17Session

    /// Signed out / no permission keep the page's own state; the sample page states loading and error are
    /// page-wide (no tab strip content), as in the prototype.
    private var active: Bool {
        U3MyProjectsTemplatesGate.enabled && tab == 2
            && !["signed-out", "no-permission"].contains(phase)
            && !["signed-out", "no-permission", "loading", "error"].contains(session.pageState)
    }

    func body(content: Content) -> some View {
        if active {
            U3MyProjectsTemplatesPane(session: $session)
                .transition(.opacity)
        } else {
            content
        }
    }
}

/// The old id `my-templates`: opens my-projects on the 模板 tab (old states map onto the tab's states).
struct U3MyProjectsTemplatesRedirect: View {
    @Binding var session: L17Session

    static func state(for old: String) -> String {
        switch old {
        case "loading": "tpl-loading"
        case "error": "tpl-error"
        case "signed-out": "signed-out"
        case "empty": "empty"
        default: "templates"
        }
    }

    var body: some View {
        L17MyProjects(session: Binding(
            get: {
                var copy = session
                copy.pageState = Self.state(for: session.pageState)
                return copy
            },
            set: { session = $0 }
        ))
    }
}

/// What the tab shows.
private enum U3MyProjectsTemplatesPhase: Equatable {
    case loading, list, failed, denied
}

/// The audit sheet's item.
private struct U3MyProjectsTemplatesAuditItem: Identifiable {
    let row: U3MyProjectsTemplatesRow
    var id: String { row.id }
}

struct U3MyProjectsTemplatesPane: View {
    @Binding var session: L17Session

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var phase: U3MyProjectsTemplatesPhase = .loading
    @State private var games: [U3MyProjectsTemplatesRow] = []
    @State private var imported: [U3MyProjectsTemplatesRow] = []
    @State private var syncing = false
    @State private var busy: [String: U3MyProjectsTemplatesOp] = [:]
    @State private var deleting: U3MyProjectsTemplatesRow?
    @State private var takingOff: U3MyProjectsTemplatesRow?
    @State private var gameMenu: U3MyProjectsTemplatesRow?
    @State private var deletingGame: U3MyProjectsTemplatesRow?
    @State private var deleteAsk = false
    @State private var gameMenuAsk = false
    @State private var deleteGameAsk = false
    @State private var audit: U3MyProjectsTemplatesAuditItem?
    @State private var successTick = 0
    @State private var warningTick = 0
    @State private var errorTick = 0

    /// Live provider for the list states only (other states stay previews), like `L17MyProjects`.
    private var provider: L17TopicsData? {
        ["normal", "templates"].contains(session.pageState) ? L17Live.provider : nil
    }

    private var samples: Bool { provider == nil && CheinData.showsSample("my-projects") }

    /// 主题模板 first (mini-program `topicTemplates`), only from the sample shelf and 另存为模板 (live has none).
    private var topicTemplates: [U3MyProjectsTemplatesRow] {
        guard samples, session.pageState != "empty" else { return [] }
        var items = L17Data.topicTemplates.filter { !session.removed.contains($0.id) }
        for id in session.savedTemplateIDs {
            let project = L17Data.project(id)
            items.append(L17Project(id: "tt-\(id)", kind: "topic-template", title: project.title, status: "已上架", when: L17Copy("", ""), address: nil, signups: 0, views: 0, symbol: project.symbol))
        }
        return items.map(U3MyProjectsTemplatesRow.topicTemplate)
    }

    private var rows: [U3MyProjectsTemplatesRow] { topicTemplates + games + imported }

    var body: some View {
        content
            .padding(.top, 18)
            .task(id: session.pageState) { await load(first: true) }
            .onReceive(NotificationCenter.default.publisher(for: U3MyProjectsTemplatesRefresh.name)) { _ in
                Task { await load(first: false) }
            }
            .alert(
                L17Copy("从广场下架", "Take off the square").text(lang),
                isPresented: Binding(get: { takingOff != nil }, set: { if !$0 { takingOff = nil } }),
                presenting: takingOff
            ) { row in
                Button(L17Copy("下架", "Take off").text(lang)) { Task { await run(.takeOff, on: row) } }
                Button(L17Copy("取消", "Cancel").text(lang), role: .cancel) {}
            } message: { row in
                Text(L17Copy("下架后，其他人不能再从广场选用「\(row.title.zh)」。", "Others can no longer pick “\(row.title.en)” from the square.").text(lang))
            }
            // QA-564: the kit's lists, a full-width sheet at the accessibility text sizes. Each row is kept when its
            // list closes (only the flag goes back), so the title and the action still name the row tapped.
            .cheinActions(
                deleting.map { L17Copy("删除节点玩法「\($0.title.zh)」？", "Delete node game “\($0.title.en)”?").text(lang) } ?? "",
                message: L17Copy(
                    "只是不想让别人再用的话，从玩法库下架就够了。已经引用了这个玩法的节点不受影响，继续按原配置跑。此操作不可撤销，玩法配置无法找回。",
                    "If you only want others to stop using it, taking it off the library is enough. Stops that already use it keep running as set up. This can't be undone."
                ).text(lang),
                isPresented: $deleteAsk,
                actions: deleteActions,
                cancel: L17Copy("取消", "Cancel").text(lang)
            )
            .cheinActions(
                gameMenu?.title.text(lang) ?? "",
                isPresented: $gameMenuAsk,
                actions: gameMenuActions,
                cancel: L17Copy("取消", "Cancel").text(lang)
            )
            .cheinActions(
                deletingGame.map { L17Copy("删除「\($0.title.zh)」？", "Delete “\($0.title.en)”?").text(lang) } ?? "",
                message: L17Copy("已经用了它的玩法模板会停用这一关", "Game templates using it will turn this stop off").text(lang),
                isPresented: $deleteGameAsk,
                actions: deleteGameActions,
                cancel: L17Copy("取消", "Cancel").text(lang)
            )
            .sheet(item: $audit) { item in
                U3MyProjectsTemplatesAuditSheet(row: item.row) { appealed in
                    if appealed { markAppealed(item.row) }
                }
            }
            .cheinHaptic(.success, trigger: successTick)
            .cheinHaptic(.warning, trigger: warningTick)
            .cheinHaptic(.error, trigger: errorTick)
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            L17ProjListBones(rows: 3)
                .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
        case .denied:
            L17Cuv(symbol: "lock.fill", title: L17Copy("当前身份不能查看这些模板", "You can’t see these templates with this role"))
        case .failed:
            // cy-error: title only, 重试.
            L17Cuv(symbol: "wifi.slash", title: L17Copy("节点玩法加载失败", "Couldn’t load your games"), actionTitle: L17Copy("重试", "Try again"), busy: true) {
                Task { await retry() }
            }
        case .list:
            if rows.isEmpty {
                L17Cuv(symbol: "sparkle", title: L17Copy("还没有模板", "No templates yet"), actionTitle: L17Copy("做一个玩法", "Make a game")) {
                    session.go("publish-template")
                }
            } else {
                list
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            if syncing {
                HStack(spacing: CheinRadius.xs) {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CheinColor.textSecondary)
                    L17Text(L17Copy("正在同步最新节点玩法…", "Syncing your games…"), style: .footnote, color: CheinColor.textPrimary)
                }
                .padding(.horizontal, CheinRadius.s)
                .padding(.vertical, CheinRadius.xs - 2)
                .background(CheinColor.raised, in: Capsule())
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.updatesFrequently)
                .transition(.opacity)
            }
            ForEach(rows) { row in
                U3MyProjectsTemplatesCard(row: row, busy: busy[row.id], open: { open(row) }, act: { op in ask(op, on: row) })
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .opacity, removal: .opacity.combined(with: .scale(scale: 0.96))))
            }
        }
        .padding(.horizontal, L17Metric.inset)
        .animation(reduceMotion ? nil : CheinMotion.push, value: rows.map(\.id))
    }

    // MARK: loading

    private func load(first: Bool) async {
        switch session.pageState {
        case "tpl-loading": phase = .loading; return
        case "tpl-error": phase = .failed; return
        case "tpl-denied": phase = .denied; return
        default: break
        }
        if let provider {
            guard provider.l17SignedIn else { phase = .list; games = []; return }
            if first, games.isEmpty { phase = .loading } else { withAnimation { syncing = true } }
            let result = await provider.l17MyProjects(kind: "template")
            withAnimation { syncing = false }
            switch result {
            case .loaded(let items):
                withAnimation(reduceMotion ? nil : CheinMotion.push) {
                    games = items.map(U3MyProjectsTemplatesRow.live)
                    phase = .list
                }
            case .empty:
                games = []
                phase = .list
            case .failed:
                // Keep what is shown when a refresh fails; an empty first read shows the error with 重试.
                if games.isEmpty { phase = .failed } else { session.report(L17Copy("节点玩法加载失败", "Couldn’t load your games")) }
            case .loading:
                break
            }
            imported = []
            return
        }
        #if DEBUG
        if samples {
            games = session.pageState == "empty" ? [] : (U3MyProjectsTemplatesStore.games ?? U3MyProjectsTemplatesFixtures.games)
            imported = session.pageState == "empty" ? [] : (U3MyProjectsTemplatesStore.imported ?? U3MyProjectsTemplatesFixtures.imported)
            syncing = session.pageState == "refreshing"
            phase = .list
            return
        }
        #endif
        // Release without a live provider: nothing to show, and nothing faked.
        games = []
        imported = []
        phase = .list
    }

    /// 重试: loading, then the list again.
    private func retry() async {
        if provider != nil {
            phase = .loading
            await load(first: true)
            return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "tpl-loading" }
        try? await Task.sleep(for: .milliseconds(1100))
        withAnimation(reduceMotion ? nil : CheinMotion.push) { session.pageState = "templates" }
    }

    // MARK: actions

    private func open(_ row: U3MyProjectsTemplatesRow) {
        switch row.kind {
        case .topicTemplate:
            L17TplHandoff.themeID = row.id
            session.go("topic-template-detail", params: ["id": row.id])
        case .game:
            if let serverID = row.serverID {
                // The state its status belongs to: 已下架 offers 重新上架, 未通过 stays not approved.
                let laneID: String = L17Live.openOwnTemplate(id: serverID, title: row.title)
                let state: String? = row.personal == .offline ? "offline" : row.personal == .rejected ? "rejected" : nil
                L17TplHandoff.gameID = laneID
                session.go("template-detail", params: ["id": laneID], state: L17Live.ownTemplateState(state))
            } else {
                L17TplHandoff.gameID = "g1"
                session.go("template-detail", params: ["id": "g1", "mine": row.id])
            }
        case .imported:
            gameMenu = row
            gameMenuAsk = true
        }
    }

    /// Ops that ask first (下架, 删除, 审核记录) or run at once (提交广场, 撤回广场审核, 上架广场).
    private func ask(_ op: U3MyProjectsTemplatesOp, on row: U3MyProjectsTemplatesRow) {
        switch op {
        case .takeOff: takingOff = row
        case .delete:
            warningTick += 1
            deleting = row
            deleteAsk = true
        case .audit: audit = U3MyProjectsTemplatesAuditItem(row: row)
        case .edit: edit(row)
        case .submit, .withdraw, .putOn: Task { await run(op, on: row) }
        }
    }

    /// 编辑: the live template opens in the editor by its lane id with `scope: my` (old `L17MyTemplates` menu).
    private func edit(_ row: U3MyProjectsTemplatesRow) {
        if let serverID = row.serverID {
            let laneID = "live-template-\(serverID)"
            L17LiveCache.projectRefs[laneID] = ("template", serverID)
            session.go("template-editor", params: ["id": laneID, "scope": "my"])
        } else {
            session.go("template-editor", params: ["from": row.id])
        }
    }

    /// One write. Live rows go through Core's my-project writer; sample rows change locally after the same pause.
    private func run(_ op: U3MyProjectsTemplatesOp, on row: U3MyProjectsTemplatesRow) async {
        guard busy[row.id] == nil else { return }
        if let provider, let serverID = row.serverID {
            let action: L17LiveProjectAction?
            switch op {
            case .delete: action = L17LiveProjectAction.deleteTemplate(id: serverID)
            case .takeOff: action = L17LiveProjectAction.setTemplateLibrary(id: serverID, published: false)
            case .putOn: action = L17LiveProjectAction.setTemplateLibrary(id: serverID, published: true)
            default: action = nil // submit / withdraw: capability off until Core has the writers
            }
            guard let action else { return }
            busy[row.id] = op
            let result = await provider.l17ProjectAction(action)
            busy[row.id] = nil
            switch result {
            case .done:
                successTick += 1
                session.report(outcome(op))
                await load(first: false)
            case .failed(let message):
                errorTick += 1
                session.report(message.isEmpty ? L17Copy("操作失败", "Couldn’t finish that") : L17Live.copy(message))
            case .unavailable:
                errorTick += 1
                session.report(L17Copy("这个操作暂不支持，请稍后再试", "This action isn't available yet. Try again later"))
            }
            return
        }
        if op.busy {
            busy[row.id] = op
            try? await Task.sleep(for: .milliseconds(900))
            busy[row.id] = nil
        }
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            if op == .delete {
                games.removeAll { $0.id == row.id }
            } else if let index = games.firstIndex(where: { $0.id == row.id }) {
                let next: U3MyProjectsTemplatesMarket
                switch op {
                case .submit: next = .pending
                case .withdraw: next = .resubmit
                case .takeOff: next = .delisted
                default: next = .online
                }
                games[index].market = next
            }
        }
        U3MyProjectsTemplatesStore.games = games
        successTick += 1
        session.report(outcome(op))
    }

    /// The mini-program's toasts: what happened and how to undo it.
    private func outcome(_ op: U3MyProjectsTemplatesOp) -> CheinCopy {
        switch op {
        case .submit: L17Copy("已提交广场审核", "Sent to the square for review")
        case .withdraw: L17Copy("已撤回广场审核，可重新提交", "Review withdrawn; you can submit again")
        case .takeOff: L17Copy("已从广场下架，可随时重新上架", "Taken off the square; you can put it back any time")
        case .putOn: L17Copy("已上架广场", "On the square")
        case .delete: L17Copy("节点玩法已删除", "Node game deleted")
        case .audit, .edit: L17Copy("", "")
        }
    }

    private func markAppealed(_ row: U3MyProjectsTemplatesRow) {
        guard let index = games.firstIndex(where: { $0.id == row.id }) else { return }
        games[index].appealed = true
        U3MyProjectsTemplatesStore.games = games
    }

    // MARK: imported games (old 我的模板 › 导入的 menu)

    private var deleteActions: [CheinPopupAction] {
        guard let row = deleting else { return [] }
        var list: [CheinPopupAction] = [
            CheinPopupAction(L17Copy("删除玩法", "Delete game").text(lang), role: .destructive) { Task { await run(.delete, on: row) } }
        ]
        // `template.delete` alt: only while it is on the square.
        if row.market == .online {
            list.append(CheinPopupAction(L17Copy("改为从玩法库下架", "Take it off the library instead").text(lang)) { Task { await run(.takeOff, on: row) } })
        }
        return list
    }

    private var deleteGameActions: [CheinPopupAction] {
        guard let row = deletingGame else { return [] }
        return [CheinPopupAction(L17Copy("删除", "Delete").text(lang), role: .destructive) { deleteGame(row) }]
    }

    private var gameMenuActions: [CheinPopupAction] {
        guard let row = gameMenu else { return [] }
        var list: [CheinPopupAction] = []
        if row.personal == .approved {
            list.append(CheinPopupAction(L17Copy("用它做玩法模板", "Make a game template with it").text(lang)) {
                session.go("template-editor", params: ["game": "import"])
            })
        }
        // 试玩 opens nothing yet (only a toast): a live app does not offer it.
        if !L17Live.isLive {
            list.append(CheinPopupAction(L17Copy("试玩", "Try it").text(lang)) { session.report(L17Copy("打开试玩", "Opening the trial")) })
        }
        list.append(CheinPopupAction(L17Copy("编辑信息", "Edit details").text(lang)) { session.go("game-import", params: [:], state: "filled") })
        list.append(CheinPopupAction(L17Copy("删除", "Delete").text(lang), role: .destructive) {
            warningTick += 1
            deletingGame = row
            deleteGameAsk = true
        })
        return list
    }

    private func deleteGame(_ row: U3MyProjectsTemplatesRow) {
        withAnimation(reduceMotion ? nil : CheinMotion.push) { imported.removeAll { $0.id == row.id } }
        U3MyProjectsTemplatesStore.imported = imported
        successTick += 1
        session.report(L17Copy("已删除", "Deleted"))
    }
}

// MARK: - 审核记录 sheet

/// `auditSheet`: label + sub rows, 申诉 when the record can be appealed, 读取原申诉结果 after. Close leads the toolbar;
/// 申诉 opens its form inside the same sheet (one sheet at a time).
struct U3MyProjectsTemplatesAuditSheet: View {
    let row: U3MyProjectsTemplatesRow
    let done: (Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var appealed = false
    @State private var showsAppeal = false
    @State private var checked = false

    private var rows: [(CheinCopy, CheinCopy)] {
        if row.personal == .rejected {
            return [(L17Copy("提交审核", "Submitted"), L17Copy("12月5日 18:20", "Dec 5, 18:20")),
                    (L17Copy("审核未通过", "Not approved"), row.reason ?? L17Copy("", ""))]
        }
        if row.market == .resubmit {
            return [(L17Copy("提交广场审核", "Sent to the square"), L17Copy("12月8日 10:12", "Dec 8, 10:12")),
                    (L17Copy("广场审核未通过", "Square review not passed"), row.marketReason ?? L17Copy("", ""))]
        }
        if row.market == .delisted {
            return [(L17Copy("提交广场审核", "Sent to the square"), L17Copy("11月28日 11:30", "Nov 28, 11:30")),
                    (L17Copy("广场审核通过", "Square review passed"), L17Copy("12月1日 10:05", "Dec 1, 10:05")),
                    (L17Copy("从广场下架", "Taken off the square"), L17Copy("12月9日 21:40", "Dec 9, 21:40"))]
        }
        return []
    }

    private var isAppealed: Bool { appealed || row.appealed }

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if rows.isEmpty {
                        L17Text(L17Copy("暂无记录", "No records"), style: .subhead, color: CheinColor.textSecondary)
                            .padding(.vertical, CheinRadius.s)
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Divider().overlay(CheinColor.separator) }
                        recordRow(item.0, item.1)
                    }
                    if isAppealed {
                        Divider().overlay(CheinColor.separator)
                        recordRow(L17Copy("申诉", "Appeal"), L17Copy("已提交，等待平台复核", "Sent; waiting for the platform to check"))
                    }
                    if checked {
                        Divider().overlay(CheinColor.separator)
                        recordRow(L17Copy("原申诉结果", "Appeal result"), L17Copy("平台复核中", "The platform is still checking"))
                    }
                    actions
                        .padding(.top, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
            }
            .background { CheinColor.sheet.ignoresSafeArea() }
            .navigationTitle(L17Copy("审核记录", "Review history").text(lang))
            .cheinSheetClose(L17Copy("关闭", "Close").text(lang)) { dismiss() }
            .navigationDestination(isPresented: $showsAppeal) {
                U3MyProjectsTemplatesAppealForm(title: row.title) {
                    appealed = true
                    showsAppeal = false
                    done(true)
                }
            }
        }
        .environment(\.cheinStackHost, nil)
        .presentationDetents([.medium, .large])
    }

    private func recordRow(_ title: CheinCopy, _ detail: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            L17Text(title, style: .body)
            if !detail.zh.isEmpty {
                L17Text(detail, style: .footnote, color: CheinColor.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .padding(.vertical, CheinRadius.s)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var actions: some View {
        if row.canAppeal, !isAppealed {
            Button { showsAppeal = true } label: {
                Text(L17Copy("申诉", "Appeal").text(lang))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
        } else if isAppealed {
            Button {
                // Live: re-reads `GET /api/audit/timeline` (capability off until Core has it).
                withAnimation(CheinMotion.push) { checked = true }
            } label: {
                Text(L17Copy("读取原申诉结果", "Check the appeal result").text(lang))
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L17PressStyle())
            .foregroundStyle(CheinColor.textPrimary)
            .background(CheinColor.raised, in: Capsule())
        }
    }
}

/// 申诉: reason (500 characters, once per record) and up to 6 photos.
struct U3MyProjectsTemplatesAppealForm: View {
    let title: CheinCopy
    let sent: () -> Void

    @Environment(\.cheinLang) private var lang
    @State private var text = ""
    @State private var photos: [PhotosPickerItem] = []
    @State private var sending = false
    @State private var sentTick = 0

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                VStack(alignment: .trailing, spacing: CheinRadius.xs) {
                    TextField(
                        L17Copy("写清你认为处理有误的理由", "Say why you think the decision is wrong").text(lang),
                        text: $text,
                        axis: .vertical
                    )
                    .lineLimit(4...10)
                    .font(.chein(.body))
                    .padding(CheinRadius.s)
                    .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.s))
                    .onChange(of: text) { _, value in if value.count > 500 { text = String(value.prefix(500)) } }
                    .accessibilityLabel(Text(L17Copy("申诉理由", "Reason").text(lang)))
                    L17Text(L17Copy("\(text.count)/500", "\(text.count)/500"), style: .footnote, color: CheinColor.textSecondary)
                        .monospacedDigit()
                }
                PhotosPicker(selection: $photos, maxSelectionCount: 6, matching: .images) {
                    Label(
                        photos.isEmpty
                            ? L17Copy("添加申诉图片", "Add photos").text(lang)
                            : L17Copy("已选 \(photos.count) 张", "\(photos.count) selected").text(lang),
                        systemImage: "photo.on.rectangle"
                    )
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L17PressStyle())
                .foregroundStyle(CheinColor.textPrimary)
                .background(CheinColor.raised, in: Capsule())
                Button {
                    guard !sending else { return }
                    sending = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(900))
                        sending = false
                        sentTick += 1
                        sent()
                    }
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        if sending { ProgressView().controlSize(.small) }
                        Text(L17Copy("提交申诉", "Send appeal").text(lang))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(CheinDockButtonStyle(.primary))
                // Working: the spinner stays at full strength and takes no taps (the action returns early while sending).
                .disabled(trimmed.isEmpty)
                .allowsHitTesting(!sending)
            }
            .padding(CheinSpace.side)
        }
        .background { CheinColor.sheet.ignoresSafeArea() }
        .navigationTitle(L17Copy("申诉", "Appeal").text(lang))
        .cheinHaptic(.success, trigger: sentTick)
    }
}
