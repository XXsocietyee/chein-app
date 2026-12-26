import CheinAssets
import CheinRoute
import SwiftUI
import CheinDesign

// MARK: - my-templates (proto pages/topic-template/my-templates.js)

/// The three lists of 我的模板 (proto `TABS`: normal → mine, favorites → fav, imported → imported).
enum L17MyTplList: Int, CaseIterable, Hashable {
    case mine, fav, imported

    /// 收藏 and 导入的 have no live read (and game import has no endpoint): Release shows 我发布的 only.
    static var shown: [L17MyTplList] {
        CheinData.showsSample("my-templates-saved") ? allCases : [.mine]
    }

    var title: CheinCopy {
        switch self {
        case .mine: L17Copy("我发布的", "Mine")
        case .fav: L17Copy("收藏", "Saved")
        case .imported: L17Copy("导入的", "Imported")
        }
    }

    /// Prototype page state that selects this list.
    var state: String {
        switch self {
        case .mine: "normal"
        case .fav: "favorites"
        case .imported: "imported"
        }
    }

    init(state: String) {
        switch state {
        case "favorites": self = .fav
        case "imported": self = .imported
        default: self = .mine
        }
    }
}

/// Proto `CHIP`: 已上架 green · 审核中 orange · 草稿 grey · 未通过 red.
enum L17MyTplStatus: String, Equatable {
    case live, review, draft, rejected

    var label: CheinCopy {
        switch self {
        case .live: L17Copy("已上架", "Listed")
        case .review: L17Copy("审核中", "Under review")
        case .draft: L17Copy("草稿", "Draft")
        case .rejected: L17Copy("未通过", "Didn't pass")
        }
    }

    var tone: CheinStatusDot.Tone {
        switch self {
        case .live: .ok
        case .review: .warn
        case .draft: .off
        case .rejected: .red
        }
    }
}

struct L17MyTplRow: Identifiable, Equatable {
    let id: String
    /// template-detail id (mine / fav rows).
    var gameID: String?
    var title: CheinCopy
    var cover: String?
    var symbol: String
    var status: L17MyTplStatus?
    var note: CheinCopy
    /// A row read from the server (`l17MyProjects(kind: "template")`): management writes stay off.
    var live: Bool = false
    /// Live: the server state of my own template (`offline`, `rejected`, …), for the state its page opens in.
    var serverState: String? = nil
    /// Live: my own template's member-template id.
    var serverID: Int? = nil
}

/// Proto `S`: kept for the session so a pushed page and back shows the same lists (like the module-level `S`).
enum L17MyTplStore {
    static var mine: [L17MyTplRow] = L17MyTplFixtures.mine
    static var fav: [L17MyTplRow] = L17MyTplFixtures.fav
    static var imported: [L17MyTplRow] = L17MyTplFixtures.imported
}

enum L17MyTplFixtures {
    private static func game(_ id: String) -> L17Game {
        L17Data.games.first { $0.id == id } ?? L17Data.games[0]
    }

    private static func mineRow(_ id: String, _ status: L17MyTplStatus, _ note: CheinCopy) -> L17MyTplRow {
        let g = game(id)
        return L17MyTplRow(id: "mine-\(id)", gameID: id, title: g.title, cover: g.cover, symbol: g.symbol, status: status, note: note)
    }

    /// `_common.js` D.games[].cat for the favourites' meta line (`${cat} · ${sub}`).
    private static func category(_ id: String) -> CheinCopy {
        switch id {
        case "g1": L17Copy("城市探索", "City exploration")
        case "g3": L17Copy("互动", "Social")
        case "g7": L17Copy("团队", "Team")
        case "g2", "g4": L17Copy("解谜", "Puzzle")
        case "g5": L17Copy("拍照", "Photo")
        case "g6": L17Copy("美食", "Food")
        default: L17Copy("剧情", "Story")
        }
    }

    private static func favRow(_ id: String) -> L17MyTplRow {
        let g = game(id)
        let cat = category(id)
        return L17MyTplRow(
            id: "fav-\(id)", gameID: id, title: g.title, cover: g.cover, symbol: g.symbol, status: nil,
            note: L17Copy("\(cat.zh) · \(g.short.zh)", "\(cat.en) · \(g.short.en)")
        )
    }

    #if DEBUG
    static let mine: [L17MyTplRow] = [
        mineRow("g2", .live, L17Copy("128 次采用", "Used 128 times")),
        mineRow("g4", .review, L17Copy("提交于今天 10:24", "Submitted today 10:24")),
        mineRow("g8", .draft, L17Copy("上次编辑 昨天", "Last edited yesterday")),
        mineRow("g5", .rejected, L17Copy("封面需更换", "Cover needs replacing"))
    ]

    static let fav: [L17MyTplRow] = [favRow("g1"), favRow("g3"), favRow("g7")]

    static let imported: [L17MyTplRow] = [
        L17MyTplRow(
            id: "imp-1", title: L17Copy("夜行外滩", "Bund by Night"), cover: "fe-night.jpg", symbol: "gamecontroller",
            status: .review, note: L17Copy("解谜 · 网页游戏 · 4.2 MB", "Puzzle · Web game · 4.2 MB")
        ),
        L17MyTplRow(
            id: "imp-2", title: L17Copy("弄堂寻钟", "Lane Bell Hunt"), cover: "shanghai-slice.jpg", symbol: "gamecontroller",
            status: .live, note: L17Copy("寻宝 · 已用在 1 个玩法模板", "Treasure hunt · Used in 1 game template")
        ),
        L17MyTplRow(
            id: "imp-3", title: L17Copy("霓虹答题夜", "Neon Quiz Night"), cover: "city-camera.jpg", symbol: "gamecontroller",
            status: .rejected, note: L17Copy("答题 · 含外部付费入口", "Quiz · Has an outside payment link")
        )
    ]
    #else
    // Release: no sample rows; the live provider supplies 我发布的, and 收藏 / 导入的 are hidden.
    static let mine: [L17MyTplRow] = []
    static let fav: [L17MyTplRow] = []
    static let imported: [L17MyTplRow] = []
    #endif
}

/// Prototype CSS: `.mt-row img` 56 / r14, `.mt-more` 36, `.mt-row` padding 12 · 14 · 12 · 16.
private enum L17MyTplMetric {
    static var cover: CGFloat { CheinRadius.l * 2 }
    static var coverRadius: CGFloat { CheinRadius.s + CheinRadius.xs / 4 }
    static var more: CGFloat { CheinRadius.l + CheinRadius.xs }
    static var rowGap: CGFloat { CheinRadius.s + CheinRadius.xs / 4 }
    static var divider: CGFloat { CheinRadius.xs / 16 }
    /// `.r2a-mtl` list corner (22 pt).
    static var listRadius: CGFloat { CheinPaperMetric.listRadius }
}

private struct L17MyTplTarget: Identifiable, Equatable {
    let list: L17MyTplList
    let row: L17MyTplRow
    var id: String { "\(list.rawValue)-\(row.id)" }
}

private struct L17MyTplUndo: Equatable {
    let row: L17MyTplRow
    let index: Int
    let token: Int
}

struct L17MyTemplates: View {
    @Binding var session: L17Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var list: L17MyTplList
    @State private var mine = L17MyTplStore.mine
    @State private var fav = L17MyTplStore.fav
    @State private var imported = L17MyTplStore.imported
    @State private var menu: L17MyTplTarget?
    @State private var confirm: L17MyTplTarget?
    @State private var undo: L17MyTplUndo?
    @State private var menuTick = 0
    @State private var destructiveTick = 0
    @State private var undoTick = 0
    /// Live read of the user's own templates (`L17TopicsData.l17MyProjects(kind: "template")`).
    @State private var liveMine: [L17MyTplRow]?
    @State private var livePhase = "loading"
    /// 删除 of one of my own live templates is on its way (lane id): no second write until its answer.
    @State private var liveDeleting: String?

    init(session: Binding<L17Session>) {
        _session = session
        let initial = L17MyTplList(state: session.wrappedValue.pageState)
        _list = State(initialValue: L17MyTplList.shown.contains(initial) ? initial : .mine)
    }

    /// The live provider, only for the list prototype states (the other states stay previews).
    private var provider: L17TopicsData? {
        ["normal", "favorites", "imported"].contains(session.pageState) ? L17Live.provider : nil
    }

    /// The page state, or the live phase (signed out / my list loading or failed).
    private var phase: String {
        guard let provider else { return session.pageState }
        if !provider.l17SignedIn { return "signed-out" }
        if list == .mine, livePhase != "normal" { return livePhase }
        return "normal"
    }

    private var mineRows: [L17MyTplRow] { provider != nil ? (liveMine ?? []) : mine }

    private func rows(_ list: L17MyTplList) -> [L17MyTplRow] {
        if session.pageState == "empty" || !L17MyTplList.shown.contains(list) { return [] }
        switch list {
        case .mine: return mineRows
        case .fav: return fav
        case .imported: return imported
        }
    }

    var body: some View {
        L17Screen(title: L17Copy("我的模板", "My templates")) {
            content
                .padding(.horizontal, L17Metric.inset)
                .padding(.bottom, L17Metric.block)
        }
        // On the list only, so the dock and the undo bar do not inherit the pull.
        .refreshable {
            if provider?.l17SignedIn == true, !(await loadMine()), !Task.isCancelled { session.report(CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")) }
        }
        .l17BottomBar(overlapping: CheinRadius.xs + CheinRadius.xs / 4) { dock }
        .overlay(alignment: .bottom) { undoLayer }
        .task { await loadMine() }
        .overlay { popups }
        .cheinHaptic(.light, trigger: menuTick)
        .cheinHaptic(.warning, trigger: destructiveTick)
        .cheinHaptic(.light, trigger: undoTick)
    }

    /// The row menu and 删除这个模板？ in the kit hosts: 删除 is chosen while the menu is still closing, and the system
    /// drops an alert presented in that moment. The alert host waits until the menu has left the screen.
    @ViewBuilder
    private var popups: some View {
        if let target = menu {
            CheinActionsHost(
                target.row.title.text(lang),
                actions: menuActions(target).map { item in
                    CheinPopupAction(item.title, role: item.role) {
                        menu = nil
                        item.action()
                    }
                },
                onClose: { if menu == target { menu = nil } }
            )
            .id(target.id)
        }
        if let target = confirm {
            CheinAlertHost(
                L17Copy("删除「\(target.row.title.zh)」？", "Delete “\(target.row.title.en)”?").text(lang),
                message: deleteMessage(target.list).text(lang),
                actions: [CheinPopupAction(L17Copy("删除", "Delete").text(lang), role: .destructive) {
                    confirm = nil
                    delete(target)
                }],
                onClose: { if confirm == target { confirm = nil } }
            )
            .id(target.id)
        }
    }

    // MARK: states

    @ViewBuilder
    private var content: some View {
        switch phase {
        case "signed-out":
            L17SignedOut { session.go("login") }
        case "error":
            L17ErrorState(title: L17Copy("我的模板加载失败", "Couldn’t load your templates")) { retry() }
        case "loading":
            VStack(alignment: .leading, spacing: L17Metric.block) {
                if L17MyTplList.shown.count > 1 { segment }
                skeleton
            }
        default:
            VStack(alignment: .leading, spacing: L17Metric.block) {
                if L17MyTplList.shown.count > 1 { segment }
                listBody(list)
                    .id(list)
                    .transition(.opacity)
            }
        }
    }

    /// `ui.seg` 我发布的 4 · 收藏 3 · 导入的 3: the cream-thumb pill track of the approved page (`.selection` haptic).
    private var segment: some View {
        let shown = L17MyTplList.shown
        let selection = Binding<Int>(
            get: { session.pageState == "loading" ? 0 : (shown.firstIndex(of: list) ?? 0) },
            set: { index in
                guard shown.indices.contains(index) else { return }
                let next = shown[index]
                guard next != list else { return }
                withAnimation(reduceMotion ? nil : CheinMotion.push) { list = next }
            }
        )
        return L17Segment(
            titles: shown.map { item in L17Copy("\(item.title.zh) \(rows(item).count)", "\(item.title.en) \(rows(item).count)") },
            selection: selection
        )
        // As far under the large title as the tabs of 模板货架.
        .padding(.top, CheinRadius.xs)
        .accessibilityLabel(Text(L17Copy("我的模板", "My templates").text(lang)))
    }

    @ViewBuilder
    private func listBody(_ list: L17MyTplList) -> some View {
        let items = rows(list)
        if items.isEmpty {
            emptyBox(list)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Rectangle()
                            .fill(CheinColor.secondaryFill)
                            .frame(height: L17MyTplMetric.divider)
                            .padding(.leading, L17Metric.inset + L17MyTplMetric.cover + L17MyTplMetric.rowGap)
                    }
                    rowView(row, in: list)
                        .transition(.opacity)
                }
            }
            .padding(.vertical, CheinRadius.xs / 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(L17MyTplMetric.listRadius))
            inlineFooter(list)
        }
    }

    /// QA-175: game import shows in sample builds or when `CheinSessionPage.gameImportLive` is on.
    private static var gameImportShown: Bool {
        CheinSessionPage.gameImportShown
    }

    /// The list's add action, or nil (收藏 has none; an empty list carries the action in its empty state).
    private var dockAction: (title: CheinCopy, page: String)? {
        guard !["signed-out", "error", "loading", "empty"].contains(phase), !rows(list).isEmpty else { return nil }
        switch list {
        case .mine:
            return (L17Copy("发布玩法模板", "Publish a game template"), "publish-template")
        case .imported:
            // QA-175: 导入游戏 is reachable whenever the live game-import gate is on, not only in sample builds.
            if Self.gameImportShown { return (L17Copy("导入游戏", "Import a game"), "game-import") }
            if CheinData.showsSample("ar-import") { return (L17Copy("导入 AR 模型", "Import AR model"), "ar-import") }
            return nil
        case .fav:
            return nil
        }
    }

    /// `R.cta(R.btn(add, { icon: 'plus' }))`: the one primary action, docked at the bottom.
    @ViewBuilder
    private var dock: some View {
        if let action = dockAction {
            Button(action: { session.go(action.page) }) {
                HStack(spacing: CheinRadius.xs) {
                    Image(systemName: "plus")
                        .accessibilityHidden(true)
                    Text(action.title.text(lang))
                }
            }
            .buttonStyle(CheinDockButtonStyle(.primary))
            .padding(.horizontal, L17Metric.inset)
            .padding(.top, CheinRadius.xs + CheinRadius.xs / 4)
            .padding(.bottom, CheinRadius.xs)
        }
    }

    /// Owner 12-19 #16 / #51: AR model import sits beside game import (L18 ar-import), as a secondary pill under the
    /// imported list while 导入游戏 holds the dock.
    @ViewBuilder
    private func inlineFooter(_ list: L17MyTplList) -> some View {
        if list == .imported, Self.gameImportShown, CheinData.showsSample("ar-import") {
            footButton(L17Copy("导入 AR 模型", "Import AR model")) { session.go("ar-import") }
        }
    }

    private func footButton(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinRadius.xs / 2) {
                L17Icon(name: "plus", style: .subhead)
                L17Text(title, style: .body, weight: .semibold)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
            .background(CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L17PressStyle())
    }

    /// proto `mtp.render` empties: one symbol, one title, one tinted action (no explanatory line).
    private func emptyBox(_ list: L17MyTplList) -> some View {
        switch list {
        case .mine:
            return L17ProjStateBox(
                symbol: "sparkle",
                title: L17Copy("还没有发布过模板", "No templates yet"),
                actionTitle: L17Copy("发布玩法模板", "Publish a game template"),
                bordered: false
            ) { session.go("publish-template") }
        case .fav:
            return L17ProjStateBox(
                symbol: "heart",
                title: L17Copy("还没有收藏", "Nothing saved yet"),
                actionTitle: L17Copy("去模板货架", "Browse templates"),
                bordered: false
            ) { session.go("template-shelf") }
        case .imported:
            return L17ProjStateBox(
                symbol: "play",
                title: L17Copy("还没有导入的游戏", "No imported games"),
                actionTitle: Self.gameImportShown ? L17Copy("导入游戏", "Import a game") : nil,
                bordered: false,
                action: Self.gameImportShown ? { session.go("game-import") } : nil
            )
        }
    }

    /// `R.skeleton('list')` 18 pt under the strip (the page already insets 16 pt).
    private var skeleton: some View {
        L17R2Skeleton(kind: .list)
            .padding(.horizontal, -L17Metric.inset)
    }

    // MARK: row

    private var statusLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs / 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs * 0.75))
    }

    private func rowView(_ row: L17MyTplRow, in list: L17MyTplList) -> some View {
        HStack(spacing: L17MyTplMetric.rowGap) {
            Button { open(row, in: list) } label: {
                HStack(spacing: L17MyTplMetric.rowGap) {
                    L17Mark(symbol: row.symbol, picture: row.cover)
                        .frame(width: L17MyTplMetric.cover, height: L17MyTplMetric.cover)
                        .clipShape(CheinRadius.continuous(L17MyTplMetric.coverRadius))
                    VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                        Text(row.title.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l17OneLine()
                            .truncationMode(.tail)
                        // `.mt-st` dot + word, `·`, then the note on one line (kobra Item subtitle).
                        // Largest text: the note goes under the status.
                        statusLayout {
                            if let status = row.status {
                                dot(status)
                                if !typeSize.isAccessibilitySize {
                                    Text(verbatim: "·")
                                        .foregroundStyle(CheinColor.textTertiary)
                                        .accessibilityHidden(true)
                                }
                            }
                            Text(row.note.text(lang))
                                .foregroundStyle(CheinColor.textSecondary)
                                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                                .truncationMode(.tail)
                        }
                        .font(.chein(.footnote))
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityElement(children: .combine)
            .cheinMenuSource()

            Button { showMenu(row, in: list) } label: {
                Image(systemName: "ellipsis")
                    .font(.chein(.subhead, weight: .semibold))
                    // The circle keeps its size, so its dots stop growing before the edge.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: L17MyTplMetric.more, height: L17MyTplMetric.more)
                    .background(CheinPaper.fill, in: Circle())
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .contentShape(Circle())
            }
            .buttonStyle(L17PressStyle())
            .accessibilityLabel(Text(L17Copy("管理", "Manage").text(lang)))
            .cheinMenuSource()
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.leading, L17Metric.inset)
        .padding(.trailing, CheinRadius.xs)
        .frame(minHeight: CheinSpace.rowHeight)
    }

    /// The kit's dot: the states differ by shape as on orders and invoices, and none is red.
    private func dot(_ status: L17MyTplStatus) -> some View {
        CheinStatusDot(status.label.text(lang), tone: status.tone)
            .lineLimit(1)
            .fixedSize()
    }

    // MARK: actions

    /// Row tap: mine / fav → template-detail; imported → the action sheet (proto `data-mtopen`).
    private func open(_ row: L17MyTplRow, in list: L17MyTplList) {
        if list == .imported {
            showMenu(row, in: list)
        } else {
            openDetail(row)
        }
    }

    private func openDetail(_ row: L17MyTplRow) {
        guard let id = row.gameID else { return }
        if row.live, let serverID = row.serverID {
            let laneID: String = L17Live.openOwnTemplate(id: serverID, title: row.title)
            L17TplHandoff.gameID = laneID
            session.go("template-detail", params: ["id": laneID], state: L17Live.ownTemplateState(row.serverState))
            return
        }
        L17TplHandoff.gameID = id
        session.go("template-detail", params: ["id": id], state: row.live ? "mine" : "normal")
    }

    private func showMenu(_ row: L17MyTplRow, in list: L17MyTplList) {
        menuTick += 1
        menu = L17MyTplTarget(list: list, row: row)
    }

    /// Proto `menu(kind, i)`.
    private func menuActions(_ target: L17MyTplTarget) -> [CheinPopupAction] {
        let row = target.row
        var list: [CheinPopupAction] = []
        switch target.list {
        case .mine:
            list.append(CheinPopupAction(L17Copy("编辑", "Edit").text(lang)) {
                session.go("template-editor", params: row.live ? ["id": row.gameID ?? "", "scope": "my"] : ["from": row.gameID ?? ""])
            })
            list.append(CheinPopupAction(L17Copy("查看", "View").text(lang)) { openDetail(row) })
            if row.status == .live, !row.live {
                list.append(CheinPopupAction(L17Copy("下架", "Unpublish").text(lang)) { takeDown(row) })
            }
            // Live: 删除 sends `api/template/delete` through the app's project writer (mini-program myproject
            // onConfirmDeleteTemplate), only while that writer is on and no other delete is on its way.
            if !row.live || (row.serverID != nil && L17Live.projectWrites && liveDeleting == nil) {
                list.append(CheinPopupAction(L17Copy("删除", "Delete").text(lang), role: .destructive) { askDelete(target) })
            }
        case .fav:
            list.append(CheinPopupAction(L17Copy("查看", "View").text(lang)) { openDetail(row) })
            list.append(CheinPopupAction(L17Copy("用它发布主题", "Publish a theme with it").text(lang)) { session.go("publish-topic") })
            list.append(CheinPopupAction(L17Copy("取消收藏", "Remove from favorites").text(lang), role: .destructive) { unfavourite(row) })
        case .imported:
            if row.status == .live {
                list.append(CheinPopupAction(L17Copy("用它做玩法模板", "Make a game template with it").text(lang)) {
                    session.go("template-editor", params: ["game": "import"])
                })
            }
            list.append(CheinPopupAction(L17Copy("试玩", "Try it").text(lang)) { session.report(L17Copy("打开试玩", "Opening the trial")) })
            list.append(CheinPopupAction(L17Copy("编辑信息", "Edit details").text(lang)) { session.go("game-import", params: [:], state: "filled") })
            list.append(CheinPopupAction(L17Copy("删除", "Delete").text(lang), role: .destructive) { askDelete(target) })
        }
        return list
    }

    private func deleteMessage(_ list: L17MyTplList) -> CheinCopy {
        list == .imported
            ? L17Copy("已经用了它的玩法模板会停用这一关", "Game templates using it will turn this step off")
            : L17Copy("删除后不能恢复，已经用了它的主题不受影响", "This can't be undone. Themes already using it aren't affected")
    }

    private func askDelete(_ target: L17MyTplTarget) {
        destructiveTick += 1
        confirm = target
    }

    private func delete(_ target: L17MyTplTarget) {
        if target.row.live {
            deleteLive(target.row)
            return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            switch target.list {
            case .mine: mine.removeAll { $0.id == target.row.id }
            case .imported: imported.removeAll { $0.id == target.row.id }
            case .fav: fav.removeAll { $0.id == target.row.id }
            }
        }
        persist()
        session.report(L17Copy("已删除", "Deleted"))
    }

    private func takeDown(_ row: L17MyTplRow) {
        guard let index = mine.firstIndex(where: { $0.id == row.id }) else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            mine[index].status = .draft
            mine[index].note = L17Copy("已下架 · 可以重新发布", "Taken down · You can publish again")
        }
        persist()
        session.report(L17Copy("已下架", "Unlisted"))
    }

    private func unfavourite(_ row: L17MyTplRow) {
        guard let index = fav.firstIndex(where: { $0.id == row.id }) else { return }
        destructiveTick += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            fav.remove(at: index)
        }
        persist()
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            undo = L17MyTplUndo(row: row, index: index, token: (undo?.token ?? 0) + 1)
        }
    }

    private func restore(_ item: L17MyTplUndo) {
        undoTick += 1
        withAnimation(reduceMotion ? nil : CheinMotion.push) {
            fav.insert(item.row, at: min(item.index, fav.count))
            undo = nil
        }
        persist()
    }

    @ViewBuilder
    private var undoLayer: some View {
        if let undo {
            L17ProjUndoBar(label: L17Copy("已取消收藏", "Removed from saved")) { restore(undo) }
                .padding(.horizontal, L17Metric.inset)
                .padding(.bottom, L17Metric.section)
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                .task(id: undo.token) {
                    try? await Task.sleep(for: .seconds(CheinUndo.window))
                    guard self.undo?.token == undo.token else { return }
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { self.undo = nil }
                }
        }
    }

    private func persist() {
        L17MyTplStore.mine = mine
        L17MyTplStore.fav = fav
        L17MyTplStore.imported = imported
    }

    // MARK: live

    /// One delete per tap. A server "done" removes the row; any other answer is decided by reading my list again:
    /// the row gone is done, still there is refused (the server's own sentence on a Chinese page), no list is not
    /// confirmed. Signed out sends nothing and asks to sign in.
    private func deleteLive(_ row: L17MyTplRow) {
        guard liveDeleting == nil, let id = row.serverID, let provider else { return }
        guard provider.l17SignedIn else {
            session.go("login")
            return
        }
        liveDeleting = row.id
        let prefix: String = "confirm-delete-template-"
        Task { @MainActor in
            defer { liveDeleting = nil }
            let result: L17LiveWriteResult = await provider.l17ProjectAction(.deleteTemplate(id: id))
            var reread: L17ProjWrite.Reread = .arrived
            if case .done = result {
                withAnimation(reduceMotion ? nil : CheinMotion.push) { liveMine?.removeAll { $0.id == row.id } }
            } else {
                let rows: [L17LiveProject]? = L17ProjWrite.reread(await provider.l17MyProjects(kind: "template"))
                reread = L17ProjWrite.check(rows, prefix: prefix, laneID: row.id)
            }
            L17LiveCache.projects["template"] = nil
            if reread != .failed { await loadMine() }
            session.report(L17ProjWrite.verdict(result, reread: reread, done: L17ProjWrite.doneCopy(prefix)))
        }
    }

    private func retry() {
        if provider != nil {
            Task { await loadMine() }
        } else {
            session.pageState = "normal"
        }
    }

    /// The signed-in user's own templates; favourites and imported games have no live read yet (fixtures).
    /// True when the server answered; a failed read keeps the shown rows (pull to refresh says 刷新失败，请重试).
    @discardableResult
    private func loadMine() async -> Bool {
        guard let provider, provider.l17SignedIn else { return false }
        if liveMine == nil { livePhase = "loading" }
        switch await provider.l17MyProjects(kind: "template") {
        case .loaded(let rows):
            liveMine = rows.map { live in
                let laneID = "live-\(live.kind)-\(live.id)"
                L17LiveCache.projectRefs[laneID] = (live.kind, live.id)
                return L17MyTplRow(
                    id: laneID, gameID: laneID, title: L17Live.copy(live.title), cover: L17Pic.liveRowCover(live.title), symbol: "sparkles",
                    status: Self.status(live),
                    note: live.state == "offline" ? L17Copy("已下架 · 可以重新发布", "Taken down · You can publish again") : L17Live.copy(live.when),
                    live: true, serverState: live.state, serverID: live.kind == "template" ? live.id : nil
                )
            }
            livePhase = "normal"
            return true
        case .empty:
            liveMine = []
            livePhase = "normal"
            return true
        case .failed:
            livePhase = liveMine == nil ? "error" : "normal"
            return false
        case .loading:
            return false
        }
    }

    private static func status(_ live: L17LiveProject) -> L17MyTplStatus? {
        switch live.state {
        case "running", "notStarted": .live
        case "pending": .review
        case "draft", "offline": .draft
        case "rejected": .rejected
        default: nil
        }
    }
}
