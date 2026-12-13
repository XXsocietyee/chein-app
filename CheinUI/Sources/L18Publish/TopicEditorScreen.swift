import Foundation
import SwiftUI
import CheinDesign

enum TopicEditorMode { case publish, edit }

struct TopicEditorScreen: View {
    var mode: TopicEditorMode
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var form: Draft
    @State private var soldLocked: Bool
    @State private var seq = 40
    @State private var storyIndex = 0
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var sheetBehind: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var share: CheinCopy?
    @State private var holdID: String?
    @State private var holdDY: CGFloat = 0
    @State private var holdArmed = false
    @State private var holdAte = false
    @State private var trashShown = false
    @State private var trashHot = false
    @State private var holdTask: Task<Void, Never>?
    @State private var undo: CheinCopy?
    @State private var undoSnap: [Chapter] = []
    @State private var undoIdents: [Ident]?
    @State private var undoRoles: [Role]?
    @State private var undoToken = 0
    @State private var failWhy = false
    @State private var chapterEdit: Chapter?
    @State private var chapterEditIndex = -1
    @State private var nodeEdit: Stop?
    @State private var nodeChapter = 0
    @State private var nodeIndex = -1
    @State private var nodeDirect = false
    @State private var ticketEdit: Ticket?
    @State private var ticketIndex = -1
    @State private var roleEdit: Role?
    @State private var roleIndex = -1
    @State private var modePick = 1
    @State private var gameTab = 0
    @State private var gameQuery = ""
    @State private var locQuery = ""
    @State private var dateEdit = DateEdit()
    @State private var pickSrc = 0
    @State private var pickSel: Int?
    @State private var pickChapter = 0
    @State private var readIndex = 0

    init(mode: TopicEditorMode, state: String) {
        self.mode = mode
        self.state = state
        _live = State(initialValue: state)
        if mode == .edit {
            _form = State(initialValue: Draft.project())
        } else if state == "step2" {
            _form = State(initialValue: Draft.step2())
        } else {
            _form = State(initialValue: Draft())
        }
        _soldLocked = State(initialValue: mode == .edit && state == "published")
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                Group {
                    if live == "loading" {
                        ScrollView { L18Skeleton(rows: 6) }
                    } else if live == "signed-out" {
                        block(
                            pageTitle,
                            c("登录后创建主题", "Log in to create a theme"),
                            c("登录城瘾，创建你的城市路线主题", "Log in to Chein and create your city route"),
                            c("去登录", "Log in")
                        ) {
                            opened = CheinLink.to("login")
                            report(c("已打开登录", "Opened log in"))
                        }
                    } else if live == "no-permission" {
                        block(
                            pageTitle,
                            c("当前请求无法读取主题", "This request can't read the theme"),
                            c("这份主题不属于当前账号，或已被转交给其他主理人", "This theme doesn't belong to the current account, or was handed to another club manager"),
                            c("返回我的项目", "Back to My projects")
                        ) {
                            opened = CheinLink.to("my-projects")
                            report(c("已回到我的项目", "Back at My projects"))
                        }
                    } else if live == "error" {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L18Label(copy: c("这份主题加载失败", "This theme didn't load"), style: .title3, weight: .semibold)
                            L18Label(copy: c("网络开小差了，内容没有丢失", "The network hiccuped. Nothing was lost."), style: .body, color: CheinColor.textSecondary)
                        }
                        .padding(CheinSpace.side)
                        .frame(maxHeight: .infinity, alignment: .top)
                    } else if live == "step2" {
                        storyBody(inline: true)
                    } else if live == "step3" || live == "failed" {
                        ticketsPage
                    } else {
                        createPage
                    }
                }
                if let undo { undoBar }
                if showsBar { bottomBar }
            }
            if live == "submitting" { publishingMask }
            if trashShown { trashTray }
            if let ask { L18PopCard { dialog(ask) } }
            if share != nil || sheet != nil {
                L18MotionSheet(pop: frontIsMenu, showsBehind: coverBehind, onDismiss: dismissCover) {
                    if share != nil, let kind = sheet {
                        sheetBody(kind)
                    } else if let kind = sheetBehind {
                        sheetBody(kind)
                    }
                } front: {
                    if let message = share {
                        L18ShareSheet(message: message)
                    } else if let kind = sheet {
                        sheetBody(kind)
                    }
                }
            }
        }
        .animation(CheinMotion.push, value: opened)
        .modifier(L18SwipeBack { report(c("已返回", "Went back")) })
        .overlay(alignment: .bottom) {
            if let toast {
                L18Toast(copy: toast).padding(.bottom, showsBar ? CheinSpace.cta + CheinSpace.sectionTop : CheinSpace.sectionTop)
            }
        }
        .onChange(of: sheet) { old, new in
            guard let new, let old, new != old else {
                if new == nil { sheetBehind = nil }
                return
            }
            if sheetBehind == new || isMenu(old) {
                sheetBehind = nil
            } else {
                sheetBehind = old
            }
        }
        .task(id: undoToken) {
            guard undo != nil else { return }
            try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
            undo = nil
        }
        .task(id: live) {
            guard live == "submitting" else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard live == "submitting" else { return }
            form.saved = "saved"
            live = "review"
            report(mode == .edit ? c("修改已提交审核", "Changes submitted for review") : c("已提交审核", "Submitted for review"))
        }
        .onChange(of: state) { _, next in live = next }
        .onChange(of: live) { _, next in
            if next == "published" { soldLocked = true }
            if next == "off-shelf" || next == "draft" { soldLocked = false }
            if next == "step2", form.chapters.isEmpty {
                form.chapters = [Chapter.fresh(id: nid("ch"), title: "第一章")]
            }
        }
        .accessibilityIdentifier(opened ?? (mode == .edit ? "project-edit" : "publish-topic"))
    }

    private var pageTitle: CheinCopy {
        mode == .edit ? c("编辑主题", "Edit theme") : c("发布主题", "Publish a theme")
    }

    private var showsBar: Bool {
        !["signed-out", "no-permission", "loading", "step2"].contains(live)
    }

    private var isLocked: Bool {
        guard mode == .edit else { return false }
        if live == "off-shelf" || live == "draft" { return false }
        let held = live == "published" || soldLocked
        return held && ["published", "step3", "normal", "submitting", "review"].contains(live)
    }

    private var nav: some View {
        HStack {
            CheinBackButton { report(c("已返回", "Went back")) }
            Spacer(minLength: CheinSpace.side)
            if live == "step2" {
                L18Label(copy: c("故事流", "Story flow"), style: .body, weight: .semibold, align: .center)
            }
            Spacer(minLength: CheinSpace.side)
            if !["signed-out", "no-permission", "loading", "error", "step2"].contains(live) {
                L18IconButton(system: "eye", label: c("预览", "Preview")) { sheet = .preview }
                L18IconButton(system: "ellipsis", label: L18Copy.more) { sheet = .menu }
            } else {
                Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var createPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                statusBanner
                titleField
                detailEntry
                modeAndTickets
                if form.playMode == 1 { castEntry }
                chapterHeader
                if form.chapters.isEmpty {
                    emptyChapters
                } else {
                    ForEach(form.chapters) { chapter in
                        chapterCard(chapter)
                    }
                    .animation(CheinMotion.push, value: form.chapters.count)
                    addChapterPills
                }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
    }

    private var titleField: some View {
        HStack(alignment: .top, spacing: 4) {
            Text("*")
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.destructive)
                .padding(.top, 10)
                .accessibilityHidden(true)
            TextField(c("未命名主题", "Untitled theme").text(lang), text: nameBinding, axis: .vertical)
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1...4)
                .accessibilityLabel(c("主题名称", "Theme name").text(lang))
            if let badge = saveBadge {
                L18Label(copy: badge.0, style: .caption, weight: .semibold, color: badge.1)
                    .padding(.horizontal, 9)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var saveBadge: (CheinCopy, Color)? {
        if live == "draft" || form.saved == "saved" {
            let draft = live == "draft"
            return (draft ? c("草稿 · 已存云端", "Draft · Saved to the cloud") : c("已存云端", "Saved to the cloud"), draft ? CheinColor.accent : CheinColor.success)
        }
        if form.saved == "local" { return (c("已存本机", "Saved on this device"), CheinColor.textSecondary) }
        return nil
    }

    private var detailEntry: some View {
        Button { sheet = .detail } label: {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                VStack(alignment: .leading, spacing: 4) {
                    L18Label(copy: c("主题详情", "Theme details"), style: .body, weight: .semibold)
                    L18Label(
                        copy: detailGaps.isEmpty ? c("已填完", "All filled in") : missCount(detailGaps.count),
                        style: .footnote,
                        color: detailGaps.isEmpty ? CheinColor.textSecondary : CheinColor.destructive
                    )
                }
                Spacer(minLength: CheinSpace.side)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .padding(.horizontal, CheinSpace.side)
        .accessibilityLabel(c("打开主题详情", "Open theme details").text(lang))
    }

    private var modeAndTickets: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                modePick = form.playMode
                sheet = .mode
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: form.playMode == 2 ? "location.north" : "flag")
                        .frame(width: 37, height: 37)
                        .background(CheinColor.secondaryFill, in: Circle())
                    L18Label(copy: c("模式", "Mode"), style: .caption, color: CheinColor.textTertiary)
                    L18Label(copy: modeName(form.playMode), style: .body, weight: .semibold)
                    L18Label(copy: c("切换", "Switch"), style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 141, alignment: .topLeading)
                .padding(18)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("切换创作模式", "Switch how this theme plays").text(lang))
            Button { live = "step3" } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Image(systemName: "ticket")
                        .frame(width: 37, height: 37)
                        .background(CheinColor.secondaryFill, in: Circle())
                    L18Label(copy: c("票务", "Tickets"), style: .caption, color: CheinColor.textTertiary)
                    L18Label(copy: c("票务设置", "Ticketing"), style: .body, weight: .semibold)
                    if ticketGapTotal > 0 {
                        L18Label(copy: missCount(ticketGapTotal), style: .footnote, color: CheinColor.destructive)
                    } else {
                        L18Label(copy: c("编辑", "Edit"), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 141, alignment: .topLeading)
                .padding(18)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("编辑票务设置", "Edit ticketing").text(lang))
        }
        .padding(.horizontal, CheinSpace.side)
        .foregroundStyle(CheinColor.textPrimary)
    }

    private var castEntry: some View {
        HStack(alignment: .center, spacing: CheinSpace.cardGap) {
            Button { sheet = .cast } label: {
                VStack(alignment: .leading, spacing: 6) {
                    L18Label(copy: c("角色", "Characters"), style: .body, weight: .semibold)
                    if form.cast.isEmpty {
                        L18Label(copy: c("还没有角色", "No characters yet"), style: .footnote, color: CheinColor.textSecondary)
                    } else {
                        HStack(spacing: 4) {
                            ForEach(form.cast.prefix(4)) { role in
                                Text(String(show(role.name.isEmpty ? "?" : role.name).text(lang).prefix(1)))
                                    .font(.chein(.caption, weight: .bold))
                                    .frame(width: 28, height: 28)
                                    .background(Self.face[role.color % Self.face.count], in: Circle())
                            }
                            L18Label(
                                copy: c(
                                    "\(form.cast.count) 位\(form.castOn ? "" : " · 已隐藏")",
                                    form.castOn ? "\(form.cast.count) characters" : "\(form.cast.count) characters · hidden"
                                ),
                                style: .footnote,
                                color: CheinColor.textSecondary
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("打开角色", "Open characters").text(lang))
            Toggle("", isOn: castOnBinding).labelsHidden().tint(CheinColor.success)
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .accessibilityLabel(c("角色", "Characters").text(lang))
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .cheinHaptic(.selection, trigger: form.castOn)
    }

    private var chapterHeader: some View {
        HStack {
            L18Label(copy: c("章节", "Chapters"), style: .body, weight: .semibold)
            Spacer(minLength: CheinSpace.side)
            if !form.chapters.isEmpty {
                let nodes = form.chapters.reduce(0) { $0 + $1.nodes.count }
                L18Label(copy: c("\(form.chapters.count) 章 · \(nodes) 个节点", "\(form.chapters.count) chapters · \(nodes) stops"), style: .footnote, color: CheinColor.textTertiary)
            }
        }
        .padding(.top, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
    }

    private var emptyChapters: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Image(systemName: "mappin").font(.chein(.title3)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
            L18Label(copy: c("还没有章节", "No chapters yet"), style: .body, weight: .semibold)
            Button { beginChapter(opening: false) } label: {
                L18Label(copy: c("创建章节", "Create a chapter"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                    .padding(.horizontal, 20)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
            }
            .buttonStyle(L18TopicEditorPressStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(CheinSpace.side)
    }

    private func chapterCard(_ chapter: Chapter) -> some View {
        let index = form.chapters.firstIndex { $0.id == chapter.id } ?? 0
        let storyDone = !chapter.story.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let games = chapter.nodes.filter { !$0.game.isEmpty }.count
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            Button {
                guard !holdAte else { return }
                openStory(index)
            } label: {
                HStack {
                    L18Label(copy: chTitle(chapter, index), style: .body, weight: .semibold)
                    if chapter.ending {
                        L18Label(copy: c("结局", "Ending"), style: .caption, weight: .semibold, color: CheinColor.warning)
                    }
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("编辑\(chTitle(chapter, index).zh)故事流", "Edit the story for \(chTitle(chapter, index).en)").text(lang))
            if form.playMode == 2 {
                L18Label(
                    copy: form.merchantOpen
                        ? c("已开放承接 · 咖啡 · 4 家可承接", "Open for merchants · coffee · 4 can host")
                        : c("未开放商家承接", "Not open for merchants"),
                    style: .caption,
                    color: CheinColor.textTertiary
                )
            }
            HStack(spacing: 6) {
                tag(storyDone ? c("剧情已写", "Story written") : c("缺剧情", "Story missing"), ink: storyDone ? CheinColor.success : CheinColor.destructive)
                tag(c("\(chapter.nodes.count) 节点", "\(chapter.nodes.count) stops"), ink: CheinColor.textSecondary)
                if !chapter.nodes.isEmpty {
                    tag(c("玩法 \(games)/\(chapter.nodes.count)", "Games \(games)/\(chapter.nodes.count)"), ink: CheinColor.textSecondary)
                }
                if !chapter.reward.isEmpty { tag(show(chapter.reward), ink: CheinColor.textSecondary) }
            }
            ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { ni, node in
                nodeRow(chapterIndex: index, nodeIndex: ni, node: node)
            }
            VStack(spacing: CheinSpace.cardGap) {
                if form.playMode == 1 {
                    CheinButton(c("编辑故事流", "Edit story flow").text(lang)) { openStory(index) }
                }
                CheinButton(c("编辑章节", "Edit chapter").text(lang), kind: .secondary) { beginChapterEdit(index) }
                CheinButton(c("创建节点", "Create a stop").text(lang), kind: form.playMode == 1 ? .secondary : .primary) {
                    lockOr { beginNode(index) }
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .scaleEffect(holdID == chapter.id ? 1.03 : 1)
        .offset(y: holdID == chapter.id ? holdDY : 0)
        .animation(CheinMotion.pop, value: holdID == chapter.id)
        .simultaneousGesture(reorderGesture(id: chapter.id, onMove: { delta in moveChapter(index, delta) }, onDelete: {
            rememberUndo(c("已删除", "Deleted"))
            form.chapters.removeAll { $0.id == chapter.id }
            markDirty()
        }))
    }

    private func nodeRow(chapterIndex: Int, nodeIndex: Int, node: Stop) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            Button {
                guard !holdAte else { return }
                nodeDirect = false
                beginNodeEdit(chapterIndex, nodeIndex)
            } label: {
                Text("\(nodeIndex + 1)")
                    .font(.chein(.body, weight: .bold))
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("第 \(nodeIndex + 1) 个节点", "Stop \(nodeIndex + 1)").text(lang))
            Button {
                guard !holdAte else { return }
                nodeDirect = false
                beginNodeEdit(chapterIndex, nodeIndex)
            } label: {
                CheinColor.secondaryFill.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .clipShape(CheinRadius.continuous(CheinRadius.s))
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("更换节点照片", "Change the stop photo").text(lang))
            Button {
                guard !holdAte else { return }
                nodeDirect = true
                beginNodeEdit(chapterIndex, nodeIndex)
                sheet = .loc
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    L18Label(copy: show(node.name.isEmpty ? "添加地点" : node.name), style: .body, weight: .semibold)
                    L18Label(copy: c("\(node.addr.isEmpty ? "选择地点" : node.addr) · \(node.game.isEmpty ? "选择玩法模板" : node.game)", "\(Self.english[node.addr.isEmpty ? "选择地点" : node.addr] ?? (node.addr.isEmpty ? "Choose a place" : node.addr)) · \(Self.english[node.game] ?? (node.game.isEmpty ? "Choose a game" : node.game))"), style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("选择地点", "Choose a place").text(lang))
            Button {
                guard !holdAte else { return }
                nodeDirect = false
                beginNodeEdit(chapterIndex, nodeIndex)
            } label: {
                Image(systemName: "ellipsis").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("编辑节点 \(node.name)", "Edit stop \(Self.english[node.name] ?? node.name)").text(lang))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .scaleEffect(holdID == node.id ? 1.03 : 1)
        .offset(y: holdID == node.id ? holdDY : 0)
        .animation(CheinMotion.pop, value: holdID == node.id)
        .simultaneousGesture(reorderGesture(id: node.id, onMove: { delta in moveNode(chapterIndex, nodeIndex, delta) }, onDelete: {
            rememberUndo(c("已删除", "Deleted"))
            guard form.chapters.indices.contains(chapterIndex) else { return }
            form.chapters[chapterIndex].nodes.removeAll { $0.id == node.id }
            markDirty()
        }))
    }

    private var addChapterPills: some View {
        HStack(spacing: CheinSpace.cardGap) {
            pill(c("添加章节", "Add chapter")) { lockOr { beginChapter(opening: false) } }
            if form.playMode == 1 {
                let hasOpening = form.chapters.contains { $0.opening }
                pill(hasOpening ? c("编辑序章", "Edit prologue") : c("添加序章", "Add prologue")) {
                    lockOr {
                        if let index = form.chapters.firstIndex(where: { $0.opening }) {
                            beginChapterEdit(index)
                        } else {
                            beginChapter(opening: true)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var ticketsPage: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                statusBanner
                L18Label(copy: c("票务设置", "Ticketing"), style: .largeTitle, weight: .bold)
                    .padding(.horizontal, CheinSpace.side)
                sectionHead(c("档期", "Schedule"), missing: dateGaps, anchor: "dates") {
                    proxy.scrollTo("fabu-dates", anchor: .top)
                }
                L18Card {
                    dateRow("start", c("开始日期", "Start date"))
                    dateRow("end", c("结束日期", "End date"))
                    if form.merchantOpen { dateRow("recruit", c("招商截止日期", "Recruitment deadline")) }
                }
                .padding(.horizontal, CheinSpace.side)
                .id("fabu-dates")
                sectionHead(c("商家招商", "Merchant recruiting"), missing: 0, anchor: "")
                L18Card {
                    L18ToggleRow(title: c("开放给商家承接", "Open for merchants to host"), isOn: merchantBinding)
                    Button {
                        opened = CheinLink.to("topic-merchant-info")
                        report(c("已打开商家承接说明", "Opened merchant hosting"))
                    } label: {
                        L18Label(copy: c("开放招商需要俱乐部主理人身份，发布时会再核一次", "Opening this up needs a club host. Chein checks again when you publish."), style: .footnote, color: CheinColor.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    .buttonStyle(L18TopicEditorPressStyle())
                }
                .padding(.horizontal, CheinSpace.side)
                sectionHead(c("俱乐部承接", "Club hosting"), missing: 0, anchor: "")
                L18Card {
                    L18ToggleRow(title: c("邀请俱乐部带队", "Invite a club to lead"), isOn: clubInviteBinding)
                }
                .padding(.horizontal, CheinSpace.side)
                sectionHead(c("玩家组队", "Player teams"), missing: 0, anchor: "")
                L18Card {
                    L18ToggleRow(title: c("支持组队", "Players can team up"), isOn: teamBinding)
                    if form.teamOn {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L18Label(copy: c("入口时机", "When the team opens"), style: .body)
                                .padding(.horizontal, CheinSpace.side)
                            segment([c("报名时", "When signing up"), c("报名后", "After signing up")], selected: form.teamWhen) { form.teamWhen = $0 }
                                .padding(.horizontal, CheinSpace.side)
                            HStack {
                                L18Label(copy: c("队伍人数上限", "Team size limit"), style: .body)
                                Spacer(minLength: CheinSpace.side)
                                stepper(form.teamMax, text: c("\(form.teamMax) 人", "\(form.teamMax) people"), range: 2...12) { form.teamMax = $0 }
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                sectionHead(c("票务", "Tickets"), missing: form.tickets.isEmpty ? 4 : 0, anchor: "tickets") {
                    proxy.scrollTo("fabu-tickets", anchor: .top)
                }
                L18Card {
                    ForEach(Array(form.tickets.enumerated()), id: \.element.id) { index, ticket in
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    L18Label(copy: show(ticket.name.isEmpty ? "未命名票种" : ticket.name), style: .body, weight: .semibold)
                                    L18Label(copy: ticketLine(ticket), style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                Button { beginTicketEdit(index) } label: {
                                    L18Label(copy: c("编辑", "Edit"), style: .footnote, weight: .semibold)
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                }
                                .buttonStyle(L18TopicEditorPressStyle())
                            }
                            HStack {
                                L18Label(copy: c("票价", "Price"), style: .footnote, color: CheinColor.textSecondary)
                                Spacer(minLength: CheinSpace.side)
                                if isLocked {
                                    Button { askLock() } label: {
                                        L18Label(copy: money(ticket.price), style: .footnote, weight: .semibold)
                                            .padding(.horizontal, CheinSpace.side)
                                            .frame(minHeight: CheinHit.minimum)
                                            .background(CheinColor.secondaryFill, in: Capsule())
                                    }
                                    .buttonStyle(L18TopicEditorPressStyle())
                                } else {
                                    stepper(ticket.price, text: money(ticket.price), range: 0...9999) { next in
                                        form.tickets[index].price = next
                                        markDirty()
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    VStack(spacing: CheinSpace.cardGap) {
                        CheinButton(c(form.tickets.isEmpty ? "添加票种" : "添加新票种", form.tickets.isEmpty ? "Add a ticket" : "Add another ticket").text(lang)) {
                            lockOr { beginTicket(child: false) }
                        }
                        CheinButton(c("亲子票（1 大 1 小）", "Family ticket (1 adult, 1 child)").text(lang), kind: .secondary) {
                            lockOr { beginTicket(child: true) }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.horizontal, CheinSpace.side)
                .id("fabu-tickets")
                sectionHead(c("发布者实名", "Publisher identity"), missing: identityGaps, anchor: "identity") {
                    proxy.scrollTo("fabu-identity", anchor: .top)
                }
                VStack(alignment: .leading, spacing: 10) {
                    L18Label(copy: c("真实姓名", "Legal name"), style: .footnote, color: CheinColor.textSecondary)
                    CheinField(c("与身份证一致", "Must match your ID").text(lang), text: realNameBinding)
                    L18Label(copy: c("身份证号", "ID number"), style: .footnote, color: CheinColor.textSecondary)
                    CheinField(c("18 位", "18 digits").text(lang), text: idBinding)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .id("fabu-identity")
                Button { askRealName() } label: {
                    L18Label(copy: c("修改实名请联系客服", "Contact support to change your legal name"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .padding(.horizontal, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        }
    }

    @ViewBuilder
    private var statusBanner: some View {
        if live == "failed" {
            result(
                tone: .bad,
                title: c("这次还没有保存", "Not saved yet"),
                message: c("网络开小差了，发布没有完成。", "Network hiccup; publishing didn’t finish."),
                buttons: AnyView(CheinButton(L18Copy.retry.text(lang)) {
                    live = "submitting"
                    report(c("正在重新发布", "Publishing again"))
                })
            )
            Button { failWhy.toggle() } label: {
                L18Label(copy: c("为什么会这样", "Why this happened"), style: .footnote, weight: .semibold)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .padding(.horizontal, CheinSpace.side)
            if failWhy {
                L18Label(copy: c("草稿已存本机，可稍后重试", "The draft is on this device. Try again later."), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
        } else if live == "rejected" {
            result(
                tone: .bad,
                title: c("审核未通过", "Not approved"),
                message: c("内容仍保留，可以修改后重新提交。", "Your content is saved. Edit it and resubmit."),
                why: c("原因：封面图包含第三方商标，请替换后重新提交", "Reason: the cover uses a third-party trademark. Replace it and submit again."),
                buttons: AnyView(HStack(spacing: CheinSpace.cardGap) {
                    smallButton(c("去修改", "Edit it")) { goIssue("detail") }
                    smallButton(c("申诉", "Appeal")) {
                        opened = CheinLink.to("appeal")
                        report(c("已打开申诉", "Opened the appeal"))
                    }
                })
            )
        } else if live == "review" {
            result(
                tone: .wait,
                title: c("已提交审核", "Submitted for review"),
                message: c("主题与引用的玩法将一起审核。审核通过后会出现在你的项目里，可以去招商家承接节点、找俱乐部带团。", "The theme and its referenced games are reviewed together. Once approved, it appears in your projects, and you can recruit merchants to take on nodes or find clubs to lead groups."),
                buttons: AnyView(HStack(spacing: CheinSpace.cardGap) {
                    smallButton(L18Copy.projects) {
                        opened = CheinLink.to("my-projects")
                        report(c("已打开我的项目", "Opened My projects"))
                    }
                    smallButton(c("预览玩家视角", "Preview the player view")) { sheet = .preview }
                })
            )
        } else if live == "off-shelf" {
            result(
                tone: .bad,
                title: c("已下架", "Unlisted"),
                message: c("玩家已无法购买；已售出的票需要先处理退款。修改后可重新提交上架。", "Players can no longer buy; tickets already sold must be refunded first. After editing, you can resubmit to list it again."),
                buttons: AnyView(HStack(spacing: CheinSpace.cardGap) {
                    smallButton(c("重新上架", "List again"), primary: true) {
                        live = "review"
                        report(c("已重新提交上架", "Submitted to list again"))
                    }
                    smallButton(c("处理退款", "Refund tickets")) {
                        opened = CheinLink.to("refund")
                        report(c("已打开退款", "Opened refunds"))
                    }
                })
            )
        } else if live == "published" {
            result(
                tone: .ok,
                title: c("已上架 · 正在售票", "Listed · Tickets on sale"),
                message: c("主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。其余文案与图片的修改可以正常保存。", "This theme is approved and on sale. Start/end dates, chapter and node structure, ticket types and prices can no longer be changed. Other text and image edits can still be saved."),
                buttons: AnyView(HStack(spacing: CheinSpace.cardGap) {
                    smallButton(c("查看项目", "View project")) {
                        opened = CheinLink.to("project-detail")
                        report(c("已打开项目", "Opened the project"))
                    }
                    smallButton(L18Copy.share) { share = c(form.name.isEmpty ? "未命名主题" : form.name, Self.english[form.name] ?? (form.name.isEmpty ? "Untitled theme" : form.name)) }
                })
            )
        } else if live == "draft" {
            L18Banner(title: c("草稿已保存到云端，不发布、不送审", "Draft saved to the cloud. It isn't published or sent for review."), tone: .info)
            Button {
                opened = CheinLink.to("my-projects")
                report(c("已打开我的项目", "Opened My projects"))
            } label: {
                L18Label(copy: c("我的项目", "My projects"), style: .footnote, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .padding(.horizontal, CheinSpace.side)
        } else if isLocked && (live == "normal" || live == "step3") {
            L18Banner(title: c("已过审开卖：日期、章节节点结构、票种与价格已锁定", "Approved and on sale: dates, chapter structure, ticket types, and prices are locked"), tone: .wait)
            Button { askLock() } label: {
                L18Label(copy: c("为什么", "Why"), style: .footnote, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .padding(.horizontal, CheinSpace.side)
        } else if mode == .edit && (live == "normal" || live == "step3") {
            L18Banner(
                title: c("正在编辑已发布的「\(form.name)」· 保存修改后需重新审核", "Editing the published “\(Self.english[form.name] ?? form.name)”. Saving sends it for review again."),
                tone: .info
            )
        }
    }

    private var bottomBar: some View {
        Group {
            if live == "error" {
                CheinButton(c("重新加载", "Load again").text(lang)) {
                    live = "normal"
                    report(c("正在重新加载主题", "Loading the theme again"))
                }
            } else if live == "review" {
                HStack(spacing: CheinSpace.cardGap) {
                    L18Label(copy: c("审核中", "In review"), style: .caption, weight: .semibold, color: CheinColor.warning)
                    Spacer(minLength: CheinSpace.side)
                    CheinButton(c("撤回", "Withdraw").text(lang), kind: .secondary) {
                        if mode == .edit { sheet = .withdraw } else { askWithdraw(backTo: "draft") }
                    }
                    CheinButton(L18Copy.projects.text(lang)) {
                        opened = CheinLink.to("my-projects")
                        report(c("已打开我的项目", "Opened My projects"))
                    }
                }
            } else if live == "rejected" {
                HStack(spacing: CheinSpace.cardGap) {
                    CheinButton(c("票务设置", "Ticketing").text(lang), kind: .secondary) { live = "step3" }
                    CheinButton(c("修改后重新提交", "Edit and submit again").text(lang)) { attemptPublish() }
                }
            } else if live == "step3" || live == "failed" {
                HStack(spacing: CheinSpace.cardGap) {
                    L18IconButton(system: "chevron.left", label: c("回到创作", "Back to the draft")) { live = "normal" }
                    CheinButton(c("预览", "Preview").text(lang)) { sheet = .preview }
                }
            } else {
                HStack(spacing: CheinSpace.cardGap) {
                    L18IconButton(system: "list.bullet", label: c("内容", "Content")) {
                        report(c("已切到内容", "Showing the draft"))
                    }
                    L18IconButton(system: "map", label: c("地图模式（全屏）", "Map mode, full screen")) {
                        opened = CheinLink.to("publish-map")
                        report(c("已打开地图模式", "Opened map mode"))
                    }
                    if mode == .edit {
                        CheinButton(c("保存修改", "Save changes").text(lang), kind: .secondary) { askSave() }
                    } else {
                        CheinButton(c("保存草稿", "Save draft").text(lang), kind: .secondary) { saveDraft() }
                            .accessibilityLabel(c("保存草稿到云端，不发布", "Save a draft to the cloud, without publishing").text(lang))
                    }
                    CheinButton(c("下一步", "Next").text(lang)) { live = "step3" }
                        .accessibilityLabel(c("下一步：票务设置", "Next: ticketing").text(lang))
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.ground)
    }

    private var undoBar: some View {
        HStack {
            L18Label(copy: undo ?? c("已删除", "Deleted"), style: .footnote, weight: .semibold)
            Spacer(minLength: CheinSpace.side)
            Button {
                form.chapters = undoSnap
                if let undoIdents { form.idents = undoIdents }
                if let undoRoles { form.cast = undoRoles }
                undo = nil
                self.undoIdents = nil
                self.undoRoles = nil
                report(c("已撤销", "Undone"))
            } label: {
                L18Label(copy: c("撤销", "Undo"), style: .footnote, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Capsule())
            }
            .buttonStyle(L18TopicEditorPressStyle())
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.cardGap)
    }

    private var publishingMask: some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            VStack(spacing: CheinSpace.cardGap) {
                ProgressView().tint(CheinColor.textPrimary)
                L18Label(copy: mode == .edit ? c("保存中...", "Saving...") : c("发布中...", "Publishing..."), style: .body, weight: .semibold)
                L18Label(copy: c("正在做内容安全检查", "Running the content check"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .accessibilityElement(children: .combine)
    }

    private func storyBody(inline: Bool) -> some View {
        let index = min(storyIndex, max(0, form.chapters.count - 1))
        return VStack(spacing: 0) {
            HStack {
                CheinGlassClose {
                    if inline { live = "normal" } else { sheet = nil }
                }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: form.chapters.indices.contains(index) ? chTitle(form.chapters[index], index) : c("章节", "Chapter"), style: .body, weight: .semibold, align: .center)
                Spacer(minLength: CheinSpace.side)
                CheinFormConfirm(isComplete: true, missing: L18Copy.gotIt.text(lang)) {
                    if inline {
                        live = "normal"
                    } else {
                        sheet = nil
                        report(c("故事流已保存", "Story flow saved"))
                    }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                if form.chapters.indices.contains(index) {
                    storyFields(index)
                }
            }
        }
    }

    private func storyFields(_ index: Int) -> some View {
        let chapter = form.chapters[index]
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                L18Label(copy: c("草稿 · \(form.saved == "saved" ? "已存云端" : "已存本机")", form.saved == "saved" ? "Draft · Saved to the cloud" : "Draft · Saved on this device"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: CheinSpace.side)
                Button { sheet = .preview } label: {
                    L18Label(copy: c("预览", "Preview"), style: .footnote, weight: .semibold)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L18TopicEditorPressStyle())
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CheinSpace.cardGap) {
                    storyAdd(c("段落", "Paragraph"), "text") { addBlock(index, "text") }
                    storyAdd(c("图片", "Image"), "photo") { pickChapter = index; pickSel = nil; sheet = .image }
                    storyAdd(c("音频", "Audio"), "waveform") { addBlock(index, "audio") }
                    storyAdd(c("玩法", "Game"), "sparkle") { addBlock(index, "game") }
                    storyAdd(c("分支", "Branch"), "arrow.triangle.branch") { addBlock(index, "branch") }
                    storyAdd(c("分割线", "Divider"), "minus") { addBlock(index, "divider") }
                }
            }
            Button { cycleCover(index) } label: {
                ZStack {
                    CheinColor.secondaryFill
                    if chapter.cover == nil {
                        L18Label(copy: c("添加封面", "Add a cover"), style: .body, weight: .semibold)
                    }
                    VStack { Spacer(); L18Label(copy: c("章节开始", "Chapter starts"), style: .caption, color: CheinColor.textSecondary).padding(CheinSpace.side) }
                }
                .frame(maxWidth: .infinity, minHeight: 120)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c(chapter.cover == nil ? "添加封面" : "更换封面", chapter.cover == nil ? "Add a cover" : "Change the cover").text(lang))
            CheinField(c("章节名称", "Chapter name").text(lang), text: chapterTitleBinding(index))
            TextField(c("开场白：玩家进入本章先看到的话", "Opening line: what players read first").text(lang), text: chapterStoryBinding(index), axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(2...8)
                .frame(minHeight: CheinSpace.fieldHeight)
            ForEach(Array(chapter.blocks.enumerated()), id: \.element.id) { bi, block in
                blockView(index, bi, block)
            }
            Button { addBlock(index, "text") } label: {
                L18Label(copy: c("在文末继续写", "Keep writing at the end"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: c("章节结束", "Chapter ends"), style: .caption, color: CheinColor.textTertiary)
                TextField(c("结语：本章完成时弹窗里的话", "Closing line: the words when the chapter ends").text(lang), text: chapterOutroBinding(index), axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(2...6)
            }
            L18Label(copy: c("长按图片、音频、玩法、分支或分割线可拖动排序，拖到底部删除", "Long-press an image, audio, game, branch, or divider to reorder it. Drag it to the bottom to delete."), style: .footnote, color: CheinColor.textTertiary)
        }
        .padding(CheinSpace.side)
    }

    @ViewBuilder
    private func blockView(_ ci: Int, _ bi: Int, _ block: Block) -> some View {
        if block.type == "text" {
            TextField(bi == 0 ? c("开始撰写…", "Start writing…").text(lang) : c("继续写…", "Keep writing…").text(lang), text: blockTextBinding(ci, bi), axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1...8)
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: blockKind(block.type), style: .caption, color: CheinColor.textTertiary)
                blockBody(ci, bi, block)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .scaleEffect(holdID == block.id ? 1.03 : 1)
            .offset(y: holdID == block.id ? holdDY : 0)
            .animation(CheinMotion.pop, value: holdID == block.id)
            .simultaneousGesture(reorderGesture(id: block.id, onMove: { delta in moveBlock(ci, bi, delta) }, onDelete: {
                rememberUndo(c("已删除，可在 5 秒内撤销", "Deleted. Undo within 5 seconds"))
                form.chapters[ci].blocks.remove(at: bi)
                markDirty()
            }))
            .accessibilityLabel(c("\(blockKind(block.type).zh)，长按拖动排序，拖到底部删除", "\(blockKind(block.type).en). Long-press to reorder, drag to the bottom to delete").text(lang))
        }
    }

    @ViewBuilder
    private func blockBody(_ ci: Int, _ bi: Int, _ block: Block) -> some View {
        switch block.type {
        case "divider":
            Rectangle().fill(CheinColor.textTertiary).frame(height: 1).accessibilityLabel(c("分割线", "Divider").text(lang))
        case "image":
            CheinColor.secondaryFill.frame(height: 140).clipShape(CheinRadius.continuous(CheinRadius.m)).accessibilityLabel(c("图片", "Image").text(lang))
            TextField(c("图片说明（选填）", "Caption, optional").text(lang), text: blockTextBinding(ci, bi), axis: .vertical)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textPrimary)
        case "audio":
            HStack {
                Button {
                    form.chapters[ci].blocks[bi].playing.toggle()
                    report(form.chapters[ci].blocks[bi].playing ? c("正在预听", "Previewing") : c("已暂停", "Paused"))
                } label: {
                    Image(systemName: block.playing ? "pause.fill" : "play.fill")
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .accessibilityLabel(c(block.playing ? "暂停" : "预听音频", block.playing ? "Pause" : "Preview the audio").text(lang))
                L18Label(copy: show(block.text.isEmpty ? "音频片段" : block.text), style: .footnote)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: c("0:32", "0:32"), style: .caption, color: CheinColor.textSecondary)
            }
        case "branch":
            L18Label(copy: show(block.text.isEmpty ? "写一个问题" : block.text), style: .body, weight: .semibold)
            HStack {
                tag(c("往钟楼走", "Toward the bell tower"), ink: CheinColor.textSecondary)
                tag(c("先去音乐厅", "Concert hall first"), ink: CheinColor.textSecondary)
            }
        default:
            let node = form.chapters[ci].nodes.first { $0.name == block.node } ?? form.chapters[ci].nodes.first
            Button {
                if let node, let ni = form.chapters[ci].nodes.firstIndex(where: { $0.id == node.id }) {
                    beginNodeEdit(ci, ni)
                } else {
                    beginNode(ci)
                }
            } label: {
                HStack {
                    CheinColor.secondaryFill.frame(width: CheinHit.minimum, height: CheinHit.minimum).clipShape(CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading) {
                        L18Label(copy: show(node?.name ?? "未命名"), style: .body, weight: .semibold)
                        L18Label(copy: c("\(node?.game ?? "玩法") · 计入完成", "\(Self.english[node?.game ?? ""] ?? (node?.game ?? "Game")) · counts toward finishing"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(c("编辑节点", "Edit the stop").text(lang))
        }
    }

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        switch kind {
        case .detail: detailSheet
        case .covers: coversSheet
        case .mode: modeSheet
        case .cast: castSheet
        case .role: roleSheet
        case .look: lookSheet
        case .chapter: chapterSheet
        case .node: nodeSheet
        case .games: gamesSheet
        case .loc: locSheet
        case .ticket: ticketSheet
        case .date: dateSheet
        case .preview: previewSheet
        case .story: storyBody(inline: false)
        case .image: imageSheet
        case .read: readSheet
        case .menu: menuSheet
        case .withdraw: withdrawSheet
        case .hours: choiceSheet(c("可玩时段", "When it can be played"), [
            (c("全天", "All day"), c("可玩时段：全天", "Playable hours: all day")),
            (c("仅白天 08:00–18:00", "Daytime only, 08:00–18:00"), c("可玩时段：仅白天", "Playable hours: daytime only")),
            (c("仅夜间 18:00–24:00", "Night only, 18:00–24:00"), c("可玩时段：仅夜间", "Playable hours: night only"))
        ])
        case .clubs: clubSheet
        case .nextStop: choiceSheet(c("下一站", "Next stop"), [
            (c("按顺序", "In order"), c("下一站：按顺序", "Next stop: in order")),
            (c("玩家自选", "Players choose"), c("下一站：玩家自选", "Next stop: players choose"))
        ])
        }
    }

    private var detailSheet: some View {
        VStack(spacing: 0) {
            header(c("主题详情", "Theme details"), complete: detailGaps.isEmpty, missing: detailMissingText) { sheet = nil }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ZStack(alignment: .bottomLeading) {
                        CheinColor.secondaryFill
                        VStack(alignment: .leading, spacing: 4) {
                            L18Label(copy: c("实时预览", "Live preview"), style: .caption, color: CheinColor.textTertiary)
                            L18Label(copy: show(form.name.isEmpty ? "未命名主题" : form.name), style: .title3, weight: .bold)
                            L18Label(copy: show(form.desc.isEmpty ? "主题描述会显示在这里" : form.desc), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .padding(CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160, alignment: .bottomLeading)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    labeled(c("主题名称", "Theme name")) { CheinField(c("未命名主题", "Untitled theme").text(lang), text: nameBinding) }
                    labeled(c("主题描述", "Description"), trailing: c("\(form.desc.count)/200", "\(form.desc.count)/200")) {
                        TextField(c("填写主题描述", "Write what this theme is").text(lang), text: descBinding, axis: .vertical)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(3...8)
                            .frame(minHeight: CheinSpace.fieldHeight)
                    }
                    labeled(c("主题类别", "Categories"), trailing: form.cats.isEmpty ? c("选择类别", "Choose categories") : show(form.cats.map { Self.catName[$0] ?? $0 }.joined(separator: "、"))) {
                        chipWrap(Self.catOrder.map { key in
                            (c(Self.catName[key] ?? key, Self.catEn[key] ?? key), form.cats.contains(key))
                        }) { index in
                            toggleCat(Self.catOrder[index])
                        }
                    }
                    labeled(c("竖版封面", "Portrait cover"), trailing: form.coverV ? c("已上传", "Uploaded") : c("上传 3:4", "Upload 3:4")) {
                        HStack {
                            if form.coverV {
                                coverThumb(wide: false) { form.coverV = false }
                                    .accessibilityLabel(c("删除竖版封面", "Delete portrait cover").text(lang))
                            }
                            Button { sheet = .covers } label: {
                                Image(systemName: "plus").frame(width: 72, height: 96).background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(c(form.coverV ? "更换竖版封面" : "上传竖版封面", form.coverV ? "Replace the portrait cover" : "Upload a portrait cover").text(lang))
                        }
                    }
                    labeled(c("横版封面", "Landscape covers"), trailing: c("上传 16:9", "Upload 16:9")) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(0..<form.coversH, id: \.self) { index in
                                    coverThumb(wide: true) { form.coversH = max(0, form.coversH - 1) }
                                        .accessibilityLabel(c("删除横版封面 \(index + 1)", "Delete landscape cover \(index + 1)").text(lang))
                                }
                                Button {
                                    form.coversH += 1
                                    markDirty()
                                } label: {
                                    Image(systemName: "plus").frame(width: 120, height: 72).background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                                }
                                .buttonStyle(L18TopicEditorPressStyle())
                                .accessibilityLabel(c(form.coversH == 0 ? "上传横版封面" : "继续上传横版封面", form.coversH == 0 ? "Upload a landscape cover" : "Upload another landscape cover").text(lang))
                            }
                        }
                    }
                    L18Card {
                        valueRow(c("主题配乐", "Theme music"), show(form.audio.isEmpty ? "未上传" : form.audio)) { toggleAudio() }
                        valueRow(c("画面风格", "Look"), styleName(form.lookStyle)) { sheet = .look }
                        valueRow(c("伏笔", "Foreshadowing"), show(form.foreshadow.isEmpty ? "添加" : form.foreshadow)) { toggleForeshadow() }
                        valueRow(c("可玩时段", "When it can be played"), c("全天", "All day")) { sheet = .hours }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    labeled(c("剧情详情", "Story")) {
                        TextField(c("写下这个主题的故事…", "Write the story of this theme…").text(lang), text: plotBinding, axis: .vertical)
                            .font(.chein(.body))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(3...8)
                    }
                    labeled(c("通关条件", "How you clear it")) {
                        segment([c("完成全部节点", "Finish every stop"), c("完成大部分节点", "Finish most stops")], selected: form.passRule == "all" ? 0 : 1) {
                            form.passRule = $0 == 0 ? "all" : "most"
                            markDirty()
                        }
                    }
                    L18Card {
                        L18ToggleRow(title: c("发布到创意广场", "Publish to the idea square"), isOn: squareBinding)
                        valueRow(c("归属俱乐部", "Home club"), show(form.club.isEmpty ? "未选择" : form.club)) { sheet = .clubs }
                        VStack(alignment: .leading, spacing: 4) {
                            valueRow(c("线索与物品", "Clues and items"), nil) {
                                if form.saved.isEmpty { saveDraft() } else { report(c("线索与物品：已有 2 条线索", "Clues and items: 2 clues already")) }
                            }
                            if form.saved.isEmpty {
                                L18Label(copy: c("保存为主题后，才能在这里添加线索与物品。", "Save the theme before you add clues and items."), style: .footnote, color: CheinColor.textSecondary)
                                    .padding(.horizontal, CheinSpace.side)
                            }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    Button { askClear() } label: {
                        L18Label(copy: c("清空本地草稿", "Clear the local draft"), style: .body, color: CheinColor.destructive)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(L18TopicEditorPressStyle())
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var coversSheet: some View {
        VStack(spacing: 0) {
            backHeader(c("选择竖版封面", "Choose a portrait cover")) { sheet = .detail }
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: CheinSpace.cardGap) {
                    ForEach(0..<9, id: \.self) { index in
                        Button {
                            form.coverV = true
                            markDirty()
                            sheet = .detail
                            report(c("已上传竖版封面", "Portrait cover uploaded"))
                        } label: {
                            CheinColor.secondaryFill.frame(height: 150).clipShape(CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .accessibilityLabel(c("选用这张封面", "Use this cover").text(lang))
                        .accessibilityIdentifier("cover-\(index)")
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                CheinButton(c("从相册选择", "Choose from Photos").text(lang), kind: .secondary) {
                    form.coverV = true
                    markDirty()
                    sheet = .detail
                    report(c("已上传竖版封面", "Portrait cover uploaded"))
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private var modeSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            header(c("主题模式", "Theme mode"), complete: false, missing: c("", ""), confirm: false) { sheet = nil }
            L18Label(copy: c("这个主题怎么玩？", "How does this theme play?"), style: .title3, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
            modeOption(1, c("城市定向", "City orienteering"), c("按章节剧情一站站推进，适合重剧本路线", "Stop by stop, following the chapter. Better when the story leads."))
            modeOption(2, c("自由探索", "Free explore"), c("先摆点，玩家自由决定顺序，商家可承接", "Place the stops first. Players pick the order, and merchants can host."))
            if !form.chapters.isEmpty && modePick != form.playMode {
                L18Label(copy: c("切换模式会保留章节与节点，剧情与玩法设置按新模式重新检查。", "Switching keeps your chapters and stops. The story and games are checked again for the new mode."), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
            CheinButton(c("使用此模式", "Use this mode").text(lang)) {
                let changed = form.playMode != modePick
                form.playMode = modePick
                sheet = nil
                if changed {
                    report(modePick == 2 ? c("已切换为自由探索", "Switched to free explore") : c("已切换为城市定向", "Switched to city orienteering"))
                }
            }
            .accessibilityLabel(c("确认创作模式", "Confirm the creation mode").text(lang))
            .padding(CheinSpace.side)
        }
    }

    private var castSheet: some View {
        VStack(spacing: 0) {
            header(c("角色", "Characters"), complete: true, missing: L18Copy.gotIt) { sheet = nil }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L18Card {
                        L18ToggleRow(title: c("玩家起名", "Players name themselves"), subtitle: c("开局时玩家给自己起一个名字", "At the start, a player chooses their own name"), isOn: castNamedBinding)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    labeled(c("玩家身份", "Player roles")) {
                        ForEach(Array(form.idents.enumerated()), id: \.element.id) { index, ident in
                            HStack(alignment: .top) {
                                Image(systemName: "line.3.horizontal").frame(width: CheinHit.minimum, height: CheinHit.minimum).accessibilityHidden(true)
                                VStack {
                                    CheinField(c("身份，如：记者", "Identity, e.g. Reporter").text(lang), text: identNameBinding(index))
                                        .accessibilityLabel(c("第 \(index + 1) 个身份", "Identity \(index + 1)").text(lang))
                                    TextField(c("一句话：来做什么", "One line: what to come for").text(lang), text: identNoteBinding(index), axis: .vertical)
                                        .font(.chein(.body))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .lineLimit(1...4)
                                        .accessibilityLabel(c("第 \(index + 1) 个身份的说明", "Identity \(index + 1), identities explained").text(lang))
                                }
                            }
                            .accessibilityLabel(c("第 \(index + 1) 个身份，长按拖动，拖到底部删除", "Identity \(index + 1), identities · long-press to drag, drag to bottom to delete").text(lang))
                            .scaleEffect(holdID == ident.id ? 1.03 : 1)
                            .offset(y: holdID == ident.id ? holdDY : 0)
                            .animation(CheinMotion.pop, value: holdID == ident.id)
                            .simultaneousGesture(reorderGesture(id: ident.id, onMove: { delta in moveIdent(index, delta) }, onDelete: {
                                let snap = form.idents
                                form.idents.remove(at: index)
                                rememberUndo(c("已删除", "Deleted"), idents: snap)
                            }))
                        }
                        CheinButton(c("添加身份", "Add a role").text(lang), kind: .secondary) {
                            form.idents.append(Ident(id: nid("i"), name: "", note: ""))
                        }
                    }
                    labeled(c("角色", "Characters"), trailing: c("\(form.cast.count) 位 · 长按拖动排序", "\(form.cast.count) · long-press to reorder")) {
                        ForEach(Array(form.cast.enumerated()), id: \.element.id) { index, role in
                            Button {
                                guard !holdAte else { return }
                                beginRole(index)
                            } label: {
                                HStack {
                                    Text(String(show(role.name.isEmpty ? "?" : role.name).text(lang).prefix(1)))
                                        .font(.chein(.body, weight: .bold))
                                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                        .background(Self.face[role.color % Self.face.count], in: Circle())
                                    VStack(alignment: .leading) {
                                        L18Label(copy: show(role.name.isEmpty ? "未命名角色" : role.name), style: .body, weight: .semibold)
                                        L18Label(copy: show(role.identity.isEmpty ? "还没有身份" : role.identity), style: .footnote, color: CheinColor.textSecondary)
                                    }
                                    Spacer(minLength: CheinSpace.side)
                                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                                }
                                .frame(minHeight: CheinSpace.rowHeight)
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(c("编辑\(role.name)，长按拖动，拖到底部删除", "Edit \(Self.english[role.name] ?? role.name). Long-press to move, drag to the bottom to delete").text(lang))
                            .scaleEffect(holdID == role.id ? 1.03 : 1)
                            .offset(y: holdID == role.id ? holdDY : 0)
                            .animation(CheinMotion.pop, value: holdID == role.id)
                            .simultaneousGesture(reorderGesture(id: role.id, onMove: { delta in moveRole(index, delta) }, onDelete: {
                                let snap = form.cast
                                form.cast.remove(at: index)
                                rememberUndo(c("已删除", "Deleted"), roles: snap)
                            }))
                        }
                        CheinButton(c("添加角色", "Add a character").text(lang), kind: .secondary) { beginRole(-1) }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var roleSheet: some View {
        let role = roleEdit ?? Role(id: nid("r"), name: "", identity: "", color: 0, low: "", mid: "", high: "")
        return VStack(spacing: 0) {
            header(roleIndex < 0 ? c("添加角色", "Add a character") : c("编辑角色", "Edit character"), complete: !role.name.trimmingCharacters(in: .whitespaces).isEmpty, missing: c("请填写名字", "Enter a name"), close: { sheet = .cast }) {
                saveRole()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Button {
                        if var role = roleEdit {
                            role.color = (role.color + 1) % Self.face.count
                            roleEdit = role
                        }
                    } label: {
                        Text(String(show(role.name.isEmpty ? "?" : role.name).text(lang).prefix(1)))
                            .font(.chein(.title1, weight: .bold))
                            .frame(width: 72, height: 72)
                            .background(Self.face[role.color % Self.face.count], in: Circle())
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(L18TopicEditorPressStyle())
                    .accessibilityLabel(c("上传头像", "Upload a portrait").text(lang))
                    labeled(c("名字", "Name")) { CheinField(c("苏禾", "Suhe").text(lang), text: roleNameBinding) }
                    labeled(c("一句话身份", "Who they are, in one line")) {
                        TextField(c("主唱，三年前先走的人", "Lead singer, who left three years ago").text(lang), text: roleIdentityBinding, axis: .vertical)
                            .font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(1...4)
                    }
                    labeled(c("声音", "Voice")) {
                        HStack {
                            Button { report(c("正在试听：温柔女声", "Previewing: a soft voice")) } label: {
                                L18Label(copy: c("试听", "Preview"), style: .footnote, weight: .semibold).frame(minHeight: CheinHit.minimum).padding(.horizontal, CheinSpace.side).background(CheinColor.secondaryFill, in: Capsule())
                            }.buttonStyle(L18TopicEditorPressStyle())
                            Button { report(c("录音中，点一下停止", "Recording. Tap again to stop.")) } label: {
                                L18Label(copy: c("用自己的声音录", "Record your own voice"), style: .footnote, weight: .semibold).frame(minHeight: CheinHit.minimum).padding(.horizontal, CheinSpace.side).background(CheinColor.secondaryFill, in: Capsule())
                            }.buttonStyle(L18TopicEditorPressStyle())
                        }
                    }
                    labeled(c("颜色", "Color")) {
                        HStack {
                            ForEach(Self.face.indices, id: \.self) { index in
                                Button {
                                    roleEdit?.color = index
                                } label: {
                                    Circle().fill(Self.face[index]).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                        .overlay { if role.color == index { Image(systemName: "checkmark").foregroundStyle(CheinColor.primaryText) } }
                                }
                                .buttonStyle(L18TopicEditorPressStyle())
                                .accessibilityLabel(c("颜色 \(index + 1)", "Color \(index + 1)").text(lang))
                            }
                        }
                    }
                    labeled(c("结局台词", "Ending lines")) {
                        TextField(c("你走吧，别回头。", "Go. Don't look back.").text(lang), text: roleLine(\.low), axis: .vertical).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(1...3)
                            .accessibilityLabel(c("信任低时的结局台词", "Ending line when trust is low").text(lang))
                        TextField(c("下次再一起唱吧。", "Let's sing together again.").text(lang), text: roleLine(\.mid), axis: .vertical).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(1...3)
                            .accessibilityLabel(c("信任中等时的结局台词", "Ending line when trust is middling").text(lang))
                        TextField(c("谢谢你今晚来了。", "Thank you for coming tonight.").text(lang), text: roleLine(\.high), axis: .vertical).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(1...3)
                            .accessibilityLabel(c("信任高时的结局台词", "Ending line when trust is high").text(lang))
                        L18Label(copy: c("依次为 信任低 / 信任中 / 信任高", "Low trust, then mid, then high"), style: .caption, color: CheinColor.textTertiary)
                    }
                    if roleIndex >= 0 {
                        CheinButton(c("删除角色", "Delete role").text(lang), kind: .secondary) { askDeleteRole() }
                            .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var lookSheet: some View {
        VStack(spacing: 0) {
            header(c("画面风格", "Look"), complete: true, missing: L18Copy.gotIt) { sheet = nil }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ZStack(alignment: .bottomLeading) {
                        CheinColor.secondaryFill
                        HStack {
                            L18Label(copy: c("永嘉路改名之前叫什么？", "What was Yongjia Road called before?"), style: .body, weight: .bold)
                            Spacer(minLength: CheinSpace.side)
                            Circle().fill(Self.paletteColor[form.lookPalette % Self.paletteColor.count]).frame(width: CheinSpace.side, height: CheinSpace.side)
                        }
                        .padding(CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                    .padding(.horizontal, CheinSpace.side)
                    labeled(c("一键预设", "Presets")) {
                        chipWrap(Self.presets.map { (c($0.name, $0.en), form.lookPreset == $0.id) }, label: { c("套用预设\($0.zh)", "Apply preset \($0.en)") }) { index in
                            let preset = Self.presets[index]
                            form.lookPreset = preset.id
                            form.lookStyle = preset.style
                            form.lookPalette = preset.palette
                            report(c("已套用「\(preset.name)」", "Applied “\(preset.en)”"))
                        }
                    }
                    labeled(c("风格", "Style")) {
                        segment(Self.styleNames, selected: form.lookStyle, label: { c("选择\($0.zh)风格", "Choose the \($0.en) style") }) {
                            form.lookStyle = $0
                            form.lookPreset = ""
                        }
                    }
                    labeled(c("配色", "Palette")) {
                        chipWrap(Self.paletteNames.enumerated().map { (c($0.element.0, $0.element.1), form.lookPalette == $0.offset) }, label: { c("配色：\($0.zh)", "Colors: \($0.en)") }) {
                            form.lookPalette = $0
                            form.lookPreset = ""
                        }
                    }
                    L18Card {
                        valueRow(c("高级", "Advanced"), nil) { report(c("高级外观设置：跟随风格", "Advanced look: follows the style")) }
                        L18Label(copy: c("字体、文字动效、转场、天气与时段", "Type, text motion, transitions, weather, and time of day"), style: .footnote, color: CheinColor.textSecondary)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var chapterSheet: some View {
        let chapter = chapterEdit ?? Chapter.fresh(id: nid("ch"), title: "")
        return VStack(spacing: 0) {
            header(
                chapterEditIndex < 0 ? (chapter.opening ? c("添加序章", "Add a prologue") : c("添加章节", "Add a chapter")) : c("编辑章节", "Edit chapter"),
                complete: true,
                missing: L18Copy.gotIt
            ) { saveChapter() }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    labeled(c("章节名称", "Chapter name")) { CheinField(c("章节名称", "Chapter name").text(lang), text: editTitle) }
                    labeled(c("章节奖励", "Chapter reward"), trailing: c("选填", "Optional")) {
                        TextField(c("选填", "Optional").text(lang), text: editReward, axis: .vertical).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(1...3)
                    }
                    labeled(c("章节剧情", "Chapter story"), trailing: c("选填", "Optional")) {
                        TextField(c("这一章讲什么？（选填）", "What is this chapter about? Optional.").text(lang), text: editStory, axis: .vertical).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(3...8)
                    }
                    labeled(c("完成要求", "What counts as done")) {
                        segment([c("全部完成", "Finish all"), c("至少完成几站", "Finish at least a few")], selected: chapter.need == "all" ? 0 : 1) { pick in
                            chapterEdit?.need = pick == 0 ? "all" : "min"
                        }
                        if chapter.need == "min" {
                            HStack {
                                L18Label(copy: c("至少完成的站数", "Stops they must finish"), style: .footnote, color: CheinColor.textSecondary)
                                Spacer(minLength: CheinSpace.side)
                                stepper(chapter.minStops, text: c("\(chapter.minStops) 站", "\(chapter.minStops) stops"), range: 1...max(1, chapter.nodes.count)) { chapterEdit?.minStops = $0 }
                            }
                        }
                    }
                    L18Card {
                        Toggle(isOn: editFlag(\.hostUnlock)) {
                            VStack(alignment: .leading) {
                                L18Label(copy: c("由工作人员开幕", "A host opens it"), style: .body)
                                L18Label(copy: chapter.hostUnlock ? c("工作人员确认后，队伍才能开始本章", "The team starts this chapter after a host confirms") : c("本章开始即可进行", "This chapter can start right away"), style: .footnote, color: CheinColor.textSecondary)
                            }
                        }
                        .tint(CheinColor.success)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        L18ToggleRow(title: c("设为结局", "Mark as the ending"), isOn: editFlag(\.ending))
                        valueRow(c("章节音频", "Chapter audio"), chapter.audio ? c("章节音频 · 48″", "Chapter audio · 48″") : c("添加音频", "Add audio")) {
                            chapterEdit?.audio.toggle()
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if chapterEditIndex >= 0 {
                        CheinButton(c("删除章节", "Delete chapter").text(lang), kind: .secondary) { askDeleteChapter() }
                            .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var nodeSheet: some View {
        let node = nodeEdit ?? Stop(id: nid("n"), name: "", addr: "", game: "", desc: "", visit: 0, radius: 300, photos: 0)
        let named = !node.name.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(spacing: 0) {
            header(nodeIndex < 0 ? c("新建节点", "New stop") : c("编辑节点", "Edit stop"), complete: named, missing: c("请填写节点名称", "Enter a name for the stop")) { saveNode() }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    labeled(c("名称", "Name")) { CheinField(c("给这个节点起个名字", "Name this stop").text(lang), text: nodeNameBinding) }
                    L18Card {
                        valueRow(c("地点", "Place"), show(node.addr.isEmpty ? "选择地点" : node.addr)) { nodeDirect = false; sheet = .loc }
                        valueRow(c("玩法", "Game"), show(node.game.isEmpty ? "选择玩法模板" : node.game)) { sheet = .games }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if let game = Self.games.first(where: { $0.title == node.game }) {
                        Button { sheet = .games } label: {
                            VStack(alignment: .leading) {
                                L18Label(copy: show(game.title), style: .body, weight: .semibold)
                                L18Label(copy: show(game.sub), style: .footnote, color: CheinColor.textSecondary)
                                L18Label(copy: c("\(game.mins) 分钟 · \(game.people) · \(game.diff)", "\(game.mins) min · \(Self.english[game.people] ?? game.people) · \(Self.english[game.diff] ?? game.diff)"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .padding(.horizontal, CheinSpace.side)
                    }
                    labeled(c("照片", "Photos"), trailing: c("\(node.photos) / 9", "\(node.photos) / 9")) {
                        HStack {
                            ForEach(0..<node.photos, id: \.self) { index in
                                ZStack(alignment: .topTrailing) {
                                    CheinColor.secondaryFill.frame(width: 72, height: 72).clipShape(CheinRadius.continuous(CheinRadius.s))
                                    Button {
                                        nodeEdit?.photos = max(0, (nodeEdit?.photos ?? 1) - 1)
                                    } label: {
                                        Image(systemName: "xmark").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    }
                                    .buttonStyle(L18TopicEditorPressStyle())
                                    .accessibilityLabel(c("删除节点照片 \(index + 1)", "Delete node photo \(index + 1)").text(lang))
                                }
                            }
                            Button {
                                guard var edit = nodeEdit else { return }
                                if edit.photos >= 9 {
                                    report(c("每个节点最多9张", "9 photos per stop"))
                                    return
                                }
                                edit.photos += 1
                                nodeEdit = edit
                            } label: {
                                Image(systemName: "plus").frame(width: 72, height: 72).background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(c("添加节点照片", "Add a stop photo").text(lang))
                        }
                    }
                    labeled(c("文字说明", "Note")) {
                        TextField(c("玩家到这里要观察、寻找或完成什么？", "What should players look for or finish here?").text(lang), text: nodeDescBinding, axis: .vertical)
                            .font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(3...8)
                    }
                    if form.playMode == 2 {
                        labeled(c("到访方式", "How they arrive")) {
                            segment([c("GPS（默认）", "GPS (default)"), c("扫码", "Scan a code"), c("仅线上", "Online only")], selected: node.visit, label: { c("到访方式选\($0.zh)", "Arrival: \($0.en)") }) { nodeEdit?.visit = $0 }
                            if node.visit == 0 {
                                HStack {
                                    L18Label(copy: c("范围（米）", "Radius (meters)"), style: .footnote, color: CheinColor.textSecondary)
                                    Spacer(minLength: CheinSpace.side)
                                    stepper(node.radius, text: c("\(node.radius) 米", "\(node.radius) m"), range: 300...500, step: 50) { nodeEdit?.radius = $0 }
                                }
                            }
                        }
                    }
                    L18Card {
                        valueRow(c("到达与引导", "Arrival"), c("导航到地点", "Directions to the place")) { report(c("到达后自动打开玩法", "The game opens when they arrive")) }
                        valueRow(c("下一站", "Next stop"), c("按顺序", "In order")) { sheet = .nextStop }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if nodeIndex >= 0 {
                        CheinButton(c("删除节点", "Delete stop").text(lang), kind: .secondary) { askDeleteNode() }
                            .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var gamesSheet: some View {
        let query = gameQuery.trimmingCharacters(in: .whitespaces)
        let list = Self.games.filter { game in
            (gameTab == 0 || game.uses < 600) && (query.isEmpty || game.title.contains(query) || game.cat.contains(query))
        }
        return VStack(spacing: 0) {
            HStack {
                CheinBackButton { sheet = .node }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: c("玩法模板", "Game templates"), style: .body, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                Button {
                    opened = CheinLink.to("template-editor")
                    report(c("已打开玩法编辑", "Opened the game editor"))
                } label: {
                    L18Label(copy: c("自己建一个", "Make your own"), style: .footnote, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L18TopicEditorPressStyle())
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                segment([c("公共模板", "Public templates"), c("我的模板", "My templates")], selected: gameTab) { gameTab = $0 }
                    .padding(.horizontal, CheinSpace.side)
                CheinField(c("搜索公共模板", "Search public templates").text(lang), text: $gameQuery)
                    .padding(.horizontal, CheinSpace.side)
                if list.isEmpty {
                    L18Label(copy: c("暂无公共模板", "No public templates"), style: .body, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                    L18Label(copy: c("换个关键词试试", "Try another word"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                } else {
                    ForEach(list) { game in
                        Button {
                            nodeEdit?.game = game.title
                            sheet = .node
                            report(c("已选用「\(game.title)」", "Using “\(Self.english[game.title] ?? game.title)”"))
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    L18Label(copy: show(game.title), style: .body, weight: .semibold)
                                    L18Label(copy: show(game.sub), style: .footnote, color: CheinColor.textSecondary)
                                    L18Label(copy: c("\(game.cat) · \(game.mins) 分钟 · \(game.people)", "\(Self.english[game.cat] ?? game.cat) · \(game.mins) min · \(Self.english[game.people] ?? game.people)"), style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                L18Label(copy: gameTab == 0 ? c("公共", "Public") : c("我的", "Mine"), style: .caption, color: CheinColor.textTertiary)
                            }
                            .frame(minHeight: CheinSpace.rowHeight)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .accessibilityLabel(c("选用\(game.title)", "Use \(Self.english[game.title] ?? game.title)").text(lang))
                    }
                }
            }
        }
    }

    private var locSheet: some View {
        let query = locQuery.trimmingCharacters(in: .whitespaces)
        let list = Self.places.filter { query.isEmpty || $0.name.contains(query) || $0.addr.contains(query) }
        return VStack(spacing: 0) {
            backHeader(c("选择地点", "Choose a place")) { sheet = nodeDirect ? nil : .node }
            ScrollView {
                CheinField(c("搜索地点", "Search places").text(lang), text: $locQuery)
                    .padding(.horizontal, CheinSpace.side)
                if list.isEmpty {
                    L18Label(copy: c("没有找到这个地点", "No place with that name"), style: .body, weight: .semibold).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: c("换个关键词试试", "Try another word"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                } else {
                    ForEach(list, id: \.addr) { place in
                        Button { pickPlace(place) } label: {
                            HStack {
                                Image(systemName: "mappin").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                VStack(alignment: .leading) {
                                    L18Label(copy: show(place.name), style: .body, weight: .semibold)
                                    L18Label(copy: show(place.addr), style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                    }
                }
            }
        }
    }

    private var ticketSheet: some View {
        let ticket = ticketEdit ?? Ticket(id: nid("k"), name: "", price: 39, stock: 50, child: false, saleStart: "", saleEnd: "", note: "")
        return VStack(spacing: 0) {
            header(ticketIndex >= 0 ? c("编辑票种", "Edit ticket") : c("添加票种", "Add a ticket"), complete: false, missing: c("", ""), confirm: false) { sheet = nil }
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    labeled(c("票种名称", "Ticket name")) { CheinField(c("例如：早鸟票、团体票", "For example: early bird, group").text(lang), text: ticketNameBinding) }
                    labeled(c("票单价格 (¥)", "Price (¥)")) {
                        HStack {
                            stepper(ticket.price, text: money(ticket.price), range: 0...9999) { ticketEdit?.price = $0 }
                            Spacer(minLength: CheinSpace.side)
                        }
                        HStack {
                            ForEach([0, 19, 39, 59], id: \.self) { value in
                                Button { ticketEdit?.price = value } label: {
                                    L18Label(copy: value == 0 ? c("免费", "Free") : c("\(value)", "\(value)"), style: .footnote, weight: .semibold)
                                        .padding(.horizontal, 10)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                }
                                .buttonStyle(L18TopicEditorPressStyle())
                            }
                        }
                    }
                    labeled(c("发行数量 (张)", "Quantity")) {
                        HStack {
                            stepper(ticket.stock, text: c("\(ticket.stock) 张", "\(ticket.stock)"), range: 1...9999, step: 10) { ticketEdit?.stock = $0 }
                            L18Label(copy: c("每次 ±10", "±10 each tap"), style: .caption, color: CheinColor.textTertiary)
                        }
                        HStack {
                            L18Label(copy: c("满售预计收入", "If every ticket sells"), style: .footnote, color: CheinColor.textSecondary)
                            Spacer(minLength: CheinSpace.side)
                            L18Label(copy: c("¥\(ticket.price * ticket.stock)", "¥\(ticket.price * ticket.stock)"), style: .body, weight: .bold)
                        }
                    }
                    L18Card {
                        valueRow(c("售票开始", "Sales start"), fmtDate(ticket.saleStart)) { openDate("saleStart", current: ticket.saleStart, backTicket: true) }
                        valueRow(c("售票结束", "Sales end"), fmtDate(ticket.saleEnd)) { openDate("saleEnd", current: ticket.saleEnd, backTicket: true) }
                        valueRow(c(form.playMode == 1 ? "集合时间" : "探索有效期", form.playMode == 1 ? "Meet time" : "Explore window"), form.startDate.isEmpty ? c("与主题日期保持一致", "Same as the theme dates") : fmtDate(form.startDate)) {
                            openDate("start", current: form.startDate, backTicket: true)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if ticket.child {
                        labeled(c("儿童年龄 (岁)", "Child age (years)")) {
                            HStack {
                                L18Label(copy: c("最小 / 最大", "Youngest / oldest"), style: .footnote, color: CheinColor.textSecondary)
                                Spacer(minLength: CheinSpace.side)
                                L18Label(copy: c("3 – 12 岁", "3–12"), style: .footnote)
                            }
                        }
                    }
                    labeled(c("退款规则", "Refunds")) {
                        L18Label(copy: form.playMode == 2
                            ? c("有效期开始前可全额退款；开始后或已核销不退", "Full refund before the window starts. No refund after it starts or after a redemption.")
                            : c("集合时间前可全额退款；错过集合或已核销不退", "Full refund before the meet time. No refund if they miss the meet or the ticket is redeemed."), style: .footnote, color: CheinColor.textSecondary)
                    }
                    labeled(c("特别提示", "Note")) {
                        TextField(c("例如：建议穿着运动鞋，自备饮用水…", "For example: wear walking shoes and bring water…").text(lang), text: ticketNoteBinding, axis: .vertical)
                            .font(.chein(.body)).foregroundStyle(CheinColor.textPrimary).lineLimit(2...6)
                    }
                    CheinButton(c("保存票种", "Save ticket").text(lang)) { saveTicket() }
                        .padding(.horizontal, CheinSpace.side)
                    if ticketIndex >= 0 {
                        Button { askDeleteTicket() } label: {
                            L18Label(copy: c("删除这个票种", "Delete this ticket type"), style: .body, weight: .semibold, color: CheinColor.destructive)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var dateSheet: some View {
        let titles = [
            "start": c("选择开始时间", "Choose a start time"),
            "end": c("选择结束时间", "Choose an end time"),
            "recruit": c("招商截止日期", "Recruitment deadline"),
            "saleStart": c("售票开始", "Sales start"),
            "saleEnd": c("售票结束", "Sales end")
        ]
        let title = titles[dateEdit.target] ?? c("选择时间", "Choose a time")
        let ready = dateEdit.day > 0
        return VStack(spacing: 0) {
            HStack {
                CheinGlassClose { sheet = dateEdit.backTicket ? .ticket : nil }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: title, style: .body, weight: .semibold, align: .center)
                Spacer(minLength: CheinSpace.side)
                CheinFormConfirm(isComplete: ready, missing: c("请选择日期", "Choose a date").text(lang)) { confirmDate() }
                    .accessibilityLabel(c("确定", "Confirm").text(lang))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack {
                        Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left").frame(width: CheinHit.minimum, height: CheinHit.minimum) }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(c("上个月", "Previous month").text(lang))
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: c("\(dateEdit.year)年\(dateEdit.month)月", "\(Self.monthEn[dateEdit.month] ?? "") \(dateEdit.year)"), style: .body, weight: .semibold)
                        Spacer(minLength: CheinSpace.side)
                        Button { shiftMonth(1) } label: { Image(systemName: "chevron.right").frame(width: CheinHit.minimum, height: CheinHit.minimum) }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(c("下个月", "Next month").text(lang))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    let weeks = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7)) {
                        ForEach(weeks.indices, id: \.self) { index in
                            Text(weeks[index]).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary).frame(minHeight: CheinHit.minimum)
                        }
                        ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(minHeight: CheinHit.minimum) }
                        ForEach(1...daysInMonth, id: \.self) { day in
                            let disabled = isPast(day)
                            let on = dateEdit.day == day && dateEdit.pickedMonth == dateEdit.month && dateEdit.pickedYear == dateEdit.year
                            Button {
                                guard !disabled else { return }
                                dateEdit.day = day
                                dateEdit.pickedYear = dateEdit.year
                                dateEdit.pickedMonth = dateEdit.month
                            } label: {
                                Text("\(day)")
                                    .font(.chein(.body, weight: on ? .bold : .regular))
                                    .foregroundStyle(disabled ? CheinColor.textTertiary : on ? CheinColor.primaryText : CheinColor.textPrimary)
                                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                    .background(on ? CheinColor.primaryFill : Color.clear, in: Circle())
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .disabled(disabled)
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if dateEdit.target != "recruit" {
                        labeled(c("时间", "Time"), trailing: c(String(format: "%02d:%02d", dateEdit.hour, dateEdit.minute), String(format: "%02d:%02d", dateEdit.hour, dateEdit.minute))) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(7...22, id: \.self) { hour in
                                        Button { dateEdit.hour = hour } label: {
                                            Text(lang == .en ? String(format: "%02d", hour) : String(format: "%02d时", hour))
                                                .font(.chein(.footnote, weight: dateEdit.hour == hour ? .bold : .regular))
                                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                                                .background(dateEdit.hour == hour ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                                                .foregroundStyle(dateEdit.hour == hour ? CheinColor.primaryText : CheinColor.textPrimary)
                                        }
                                        .buttonStyle(L18TopicEditorPressStyle())
                                    }
                                }
                            }
                            HStack {
                                ForEach([0, 15, 30, 45], id: \.self) { minute in
                                    Button { dateEdit.minute = minute } label: {
                                        Text(lang == .en ? String(format: "%02d", minute) : String(format: "%02d分", minute))
                                            .font(.chein(.footnote, weight: dateEdit.minute == minute ? .bold : .regular))
                                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                                            .background(dateEdit.minute == minute ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                                            .foregroundStyle(dateEdit.minute == minute ? CheinColor.primaryText : CheinColor.textPrimary)
                                    }
                                    .buttonStyle(L18TopicEditorPressStyle())
                                }
                            }
                        }
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var previewSheet: some View {
        VStack(spacing: 0) {
            HStack {
                CheinGlassClose { sheet = nil }
                    .accessibilityLabel(c("退出预览，回到配置", "Leave the preview and return to setup").text(lang))
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: c("玩家看到的样子", "What players see"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: CheinSpace.side)
                Button { attemptPublish() } label: {
                    L18Label(copy: mode == .edit ? c("保存修改", "Save changes") : c("发布", "Publish"), style: .body, weight: .semibold, color: CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .opacity(issues.isEmpty ? 1 : 0.55)
                .accessibilityLabel(c("预览主题，填完后可发布", "Preview. You can publish once it's filled in.").text(lang))
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ZStack(alignment: .bottomLeading) {
                        CheinColor.secondaryFill
                        VStack(alignment: .leading, spacing: 8) {
                            L18Label(copy: show(form.name.isEmpty ? "未命名主题" : form.name), style: .title2, weight: .bold)
                            HStack {
                                tag(modeName(form.playMode), ink: CheinColor.textSecondary)
                                ForEach(form.cats, id: \.self) { key in tag(c(Self.catName[key] ?? key, Self.catEn[key] ?? key), ink: CheinColor.textSecondary) }
                                if !form.chapters.isEmpty {
                                    let count = form.chapters.reduce(0) { $0 + $1.nodes.count }
                                    tag(c("\(count) 个节点", "\(count) stops"), ink: CheinColor.textSecondary)
                                }
                            }
                        }
                        .padding(CheinSpace.side)
                    }
                    .frame(maxWidth: .infinity, minHeight: 180, alignment: .bottomLeading)
                    if !issues.isEmpty {
                        ForEach(issues) { issue in
                            Button { goIssue(issue.key) } label: {
                                HStack {
                                    Text("*").foregroundStyle(CheinColor.destructive)
                                    VStack(alignment: .leading) {
                                        L18Label(copy: issue.label, style: .body, weight: .semibold)
                                        L18Label(copy: issue.whereText, style: .caption, color: CheinColor.textTertiary)
                                    }
                                    Spacer(minLength: CheinSpace.side)
                                    L18Label(copy: c("去修改", "Edit"), style: .footnote, weight: .semibold)
                                }
                                .frame(minHeight: CheinHit.minimum)
                                .padding(.horizontal, CheinSpace.side)
                            }
                            .buttonStyle(L18TopicEditorPressStyle())
                            .accessibilityLabel(c("\(issue.label.zh)，去修改", "\(issue.label.en), edit").text(lang))
                        }
                    }
                    if !form.desc.isEmpty {
                        L18Label(copy: show(form.desc), style: .body).padding(.horizontal, CheinSpace.side)
                    }
                    if !form.tickets.isEmpty {
                        L18SectionTitle(copy: c("票务", "Tickets"))
                        L18Card {
                            ForEach(form.tickets) { ticket in
                                valueRow(show(ticket.name.isEmpty ? "未命名票种" : ticket.name), c("\(money(ticket.price).zh) · \(ticket.stock) 张", "\(money(ticket.price).en) · \(ticket.stock)")) { goIssue("tickets") }
                            }
                            valueRow(c("档期", "Dates"), form.startDate.isEmpty ? c("未设置", "Not set") : c("\(fmtDate(form.startDate).zh) – \(fmtDate(form.endDate).zh)", "\(fmtDate(form.startDate).en) – \(fmtDate(form.endDate).en)")) { goIssue("dates") }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    L18SectionTitle(copy: c("主题设置", "Theme setup"))
                    L18Card {
                        valueRow(c("主题详情", "Theme details"), detailGaps.isEmpty ? c("已填完", "All filled in") : c("还有 \(detailGaps.count) 项未填", "\(detailGaps.count) still empty")) { sheet = .detail }
                        valueRow(c("模式", "Mode"), modeName(form.playMode)) { modePick = form.playMode; sheet = .mode }
                        if form.playMode == 1 {
                            valueRow(c("角色", "Characters"), form.castOn ? c("\(form.cast.count) 位", "\(form.cast.count)") : c("已隐藏", "Hidden")) { sheet = .cast }
                        }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: c("发布后的合作", "After you publish"))
                    L18Card {
                        L18ToggleRow(title: c("开放给商家承接", "Open for merchants to host"), isOn: merchantBinding)
                        L18ToggleRow(title: c("邀请俱乐部带队", "Invite a club to lead"), isOn: clubInviteBinding)
                        HStack {
                            VStack(alignment: .leading) {
                                L18Label(copy: c("内容安全检查", "Content check"), style: .body)
                                L18Label(copy: c("发布时自动进行", "Runs when you publish"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            L18Label(copy: c("必须", "Required"), style: .footnote, color: CheinColor.textTertiary)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: c("画面风格", "Look"))
                    Button { sheet = .look } label: {
                        HStack {
                            L18Label(copy: c("\(styleName(form.lookStyle).zh) · \(Self.paletteNames[form.lookPalette].0)", "\(styleName(form.lookStyle).en) · \(Self.paletteNames[form.lookPalette].1)"), style: .body, weight: .semibold)
                            Spacer(minLength: CheinSpace.side)
                            Circle().fill(Self.paletteColor[form.lookPalette % Self.paletteColor.count]).frame(width: CheinSpace.side, height: CheinSpace.side)
                        }
                        .padding(CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(L18TopicEditorPressStyle())
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(c("画面风格，去修改", "Look, edit").text(lang))
                    if !form.chapters.isEmpty {
                        L18SectionTitle(copy: c("剧情", "Story"))
                        L18Card {
                            ForEach(Array(form.chapters.enumerated()), id: \.element.id) { index, chapter in
                                valueRow(chTitle(chapter, index), c("\(chapter.nodes.count) 站", "\(chapter.nodes.count) stops")) {
                                    readIndex = index
                                    sheet = .read
                                }
                            }
                            CheinButton(c("阅读剧情", "Read the story").text(lang), kind: .secondary) {
                                readIndex = 0
                                sheet = .read
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    L18SectionTitle(copy: c("通关勋章", "Clear badge"))
                    L18Card {
                        valueRow(c("\(form.name.isEmpty ? "未命名主题" : form.name) · 通关", "\(Self.english[form.name] ?? (form.name.isEmpty ? "Untitled theme" : form.name)) · cleared"), form.passRule == "all" ? c("完成全部节点即通关", "Clear it by finishing every stop") : c("完成大部分节点即通关", "Clear it by finishing most stops")) { sheet = .detail }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    HStack {
                        let prices = form.tickets.map(\.price)
                        let minPrice = prices.min() ?? 0
                        L18Label(copy: c(money(minPrice).zh + (form.tickets.count > 1 ? " 起" : ""), money(minPrice).en + (form.tickets.count > 1 ? " and up" : "")), style: .title3, weight: .bold)
                        Spacer(minLength: CheinSpace.side)
                        CheinButton(c("立即报名", "Sign up").text(lang)) {
                            report(c("预览中，玩家在这里报名购票", "This is a preview. Players sign up and buy a ticket here."))
                        }
                    }
                    .padding(CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
    }

    private var imageSheet: some View {
        VStack(spacing: 0) {
            header(c("选择图片", "Choose an image"), complete: pickSel != nil, missing: c("先选一张图片", "Choose an image first")) { insertImage() }
            ScrollView {
                segment([c("相册", "Library"), c("拍照", "Camera"), c("图库", "Gallery")], selected: pickSrc) { next in
                    pickSrc = next
                    if next == 1 {
                        report(c("相机已打开（原型）", "Camera opened (prototype)"))
                        if pickSel == nil { pickSel = 0 }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if pickSel != nil {
                    L18Label(copy: c("已选 1 张 · 点 ✓ 插入", "1 selected · tap ✓ to insert"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                } else {
                    L18Label(copy: c("选一张图片，插入到故事流末尾", "Pick an image to add at the end of the story"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                    ForEach(0..<12, id: \.self) { index in
                        Button { pickSel = pickSel == index ? nil : index } label: {
                            ZStack {
                                CheinColor.secondaryFill
                                if pickSel == index { Image(systemName: "checkmark").foregroundStyle(CheinColor.primaryText) }
                            }
                            .frame(height: 100)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        }
                        .buttonStyle(L18TopicEditorPressStyle())
                        .accessibilityLabel(c("图片 \(index + 1)", "Image \(index + 1)").text(lang))
                    }
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private var readSheet: some View {
        let index = min(readIndex, max(0, form.chapters.count - 1))
        return VStack(spacing: 0) {
            HStack {
                CheinBackButton { sheet = .preview }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: c("剧情", "Story"), style: .body, weight: .semibold)
                Spacer(minLength: CheinSpace.side)
                Button {
                    storyIndex = index
                    sheet = .story
                } label: {
                    L18Label(copy: c("去修改", "Edit"), style: .footnote, weight: .semibold)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Capsule())
                }
                .buttonStyle(L18TopicEditorPressStyle())
            }
            .padding(.horizontal, CheinSpace.side)
            ScrollView {
                if form.chapters.indices.contains(index) {
                    let chapter = form.chapters[index]
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Label(copy: chTitle(chapter, index), style: .title3, weight: .bold)
                        L18Label(copy: show(chapter.story.isEmpty ? "（这一章还没有开场白）" : chapter.story), style: .body)
                        ForEach(chapter.blocks.filter { $0.type == "text" && !$0.text.isEmpty && $0.text != chapter.story }) { block in
                            L18Label(copy: show(block.text), style: .body)
                        }
                        ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { ni, node in
                            L18Label(copy: c("第 \(ni + 1) 站 · \(node.name) · \(node.game)", "Stop \(ni + 1) · \(Self.english[node.name] ?? node.name) · \(Self.english[node.game] ?? node.game)"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        if !chapter.outro.isEmpty { L18Label(copy: show(chapter.outro), style: .body) }
                        HStack {
                            if index > 0 {
                                CheinButton(c("上一章", "Previous chapter").text(lang), kind: .secondary) { readIndex = index - 1 }
                            }
                            if index < form.chapters.count - 1 {
                                CheinButton(c("下一章", "Next chapter").text(lang)) { readIndex = index + 1 }
                            } else {
                                CheinButton(c("读完了", "Finished").text(lang)) { sheet = .preview }
                            }
                        }
                    }
                    .padding(CheinSpace.side)
                }
            }
        }
    }

    private var menuSheet: some View {
        let items: [L18MenuItem] = mode == .edit
            ? [
                L18MenuItem(id: "preview", title: c("预览玩家视角", "Preview the player view")),
                L18MenuItem(id: "share", title: L18Copy.share),
                L18MenuItem(id: "detail", title: c("查看项目详情", "View the project")),
                L18MenuItem(id: "cancel", title: c("取消发布", "Cancel publishing"), destructive: true),
                L18MenuItem(id: "off", title: c("下架", "Unlist"), destructive: true)
            ]
            : [
                L18MenuItem(id: "preview", title: c("预览", "Preview")),
                L18MenuItem(id: "draft", title: c("保存草稿", "Save draft")),
                L18MenuItem(id: "template", title: c("从模板开始", "Start from a template")),
                L18MenuItem(id: "clear", title: c("清空本地草稿", "Clear the local draft"), destructive: true)
            ]
        return L18MenuSheet(title: mode == .edit ? c("城市线索路线", "City clue route") : nil, items: items) { item in
            switch item.id {
            case "preview": sheet = .preview
            case "share": share = show(form.name.isEmpty ? "未命名主题" : form.name)
            case "detail":
                opened = CheinLink.to("project-detail")
                report(c("已打开项目详情", "Opened the project"))
            case "draft": saveDraft()
            case "template":
                opened = CheinLink.to("template")
                report(c("已打开模板库", "Opened the template library"))
            case "cancel":
                ask = L18Ask(title: c("取消发布？", "Cancel publishing?"), message: c("主题会撤回为草稿，已提交的审核一并撤回。", "The theme goes back to a draft, and the review is withdrawn too."), confirm: c("取消发布", "Cancel publishing"), cancel: c("再想想", "Not now"), danger: true, action: .cancelPublish)
            case "off":
                ask = L18Ask(title: c("确认下架？", "Unlist it?"), message: c("下架后玩家将无法购买，已售出的票需要先处理退款。", "Once it's unlisted, players can't buy it. Refund tickets already sold first."), confirm: c("下架", "Unlist"), cancel: L18Copy.cancel, danger: true, action: .unlist)
            default:
                askClear()
            }
        }
    }

    private var withdrawSheet: some View {
        L18MenuSheet(title: c("撤回后可以继续修改", "You can keep editing after withdrawing"), items: [
            L18MenuItem(id: "withdraw", title: c("撤回审核", "Withdraw from review"), destructive: true)
        ]) { _ in
            askWithdraw(backTo: "normal")
        }
    }

    private var clubSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            header(c("归属俱乐部", "Home club"), complete: false, missing: c("", ""), confirm: false) { sheet = .detail }
            ForEach(Self.clubs, id: \.self) { name in
                Button {
                    form.club = name
                    markDirty()
                    sheet = .detail
                    report(c("已选择 \(name)", "Selected \(Self.english[name] ?? name)"))
                } label: {
                    L18Label(copy: show(name), style: .body)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L18TopicEditorPressStyle())
            }
            Button {
                opened = CheinLink.to("club-create")
                report(c("已打开创建俱乐部", "Opened create a club"))
            } label: {
                L18Label(copy: c("去创建俱乐部", "Create a club"), style: .body, weight: .semibold)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.side)
            }
            .buttonStyle(L18TopicEditorPressStyle())
        }
    }

    private func choiceSheet(_ title: CheinCopy, _ rows: [(CheinCopy, CheinCopy)]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(title, complete: false, missing: c("", ""), confirm: false) { sheet = .detail }
            ForEach(rows.indices, id: \.self) { index in
                Button {
                    sheet = .detail
                    report(rows[index].1)
                } label: {
                    L18Label(copy: rows[index].0, style: .body)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                }
                .buttonStyle(L18TopicEditorPressStyle())
            }
        }
    }

    private func dialog(_ box: L18Ask<Ask>) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                switch box.action {
                case .withdraw(let back):
                    live = back
                    report(c("已撤回，回到草稿", "Withdrawn. It's a draft again."))
                case .unlist:
                    live = "off-shelf"
                    soldLocked = false
                    report(c("已下架", "Unlisted"))
                case .cancelPublish:
                    live = "draft"
                    report(c("已取消发布", "Publishing cancelled"))
                case .clearDraft:
                    form = mode == .edit ? Draft.project() : Draft()
                    report(c("已清空本地草稿", "Local draft cleared"))
                case .deleteChapter(let id):
                    rememberUndo(c("已删除章节", "Chapter deleted"))
                    form.chapters.removeAll { $0.id == id }
                    markDirty()
                    sheet = nil
                case .deleteNode(let id, let chapter):
                    rememberUndo(c("已删除节点", "Stop deleted"))
                    if form.chapters.indices.contains(chapter) {
                        let name = form.chapters[chapter].nodes.first { $0.id == id }?.name ?? ""
                        form.chapters[chapter].nodes.removeAll { $0.id == id }
                        form.chapters[chapter].blocks.removeAll { $0.type == "game" && $0.node == name }
                    }
                    markDirty()
                    sheet = nil
                case .deleteRole(let index):
                    if form.cast.indices.contains(index) { form.cast.remove(at: index) }
                    sheet = .cast
                    report(c("已删除角色", "Character deleted"))
                case .deleteTicket(let index):
                    if form.tickets.indices.contains(index) { form.tickets.remove(at: index) }
                    sheet = nil
                    report(c("已删除票种", "Ticket deleted"))
                case .saveEdit:
                    live = "submitting"
                case .realName:
                    opened = CheinLink.to("im-chat")
                    report(c("已为你接入客服", "Connected you with support"))
                case .missing(let key):
                    goIssue(key)
                case .lock:
                    break
                }
                ask = nil
            }, onCancel: { ask = nil })
        }
    }

    private var detailGaps: [String] {
        var gaps: [String] = []
        if form.desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { gaps.append("主题描述") }
        if !form.coverV { gaps.append("竖版封面") }
        if form.cats.isEmpty { gaps.append("主题类别") }
        return gaps
    }

    private var detailMissingText: CheinCopy {
        let text = detailGaps.map { Self.english[$0] ?? $0 }.joined(separator: ", ")
        return c(detailGaps.joined(separator: "、"), text.isEmpty ? "Fill in the theme details" : text)
    }

    private var dateGaps: Int {
        (form.startDate.isEmpty ? 1 : 0) + (form.endDate.isEmpty ? 1 : 0) + (form.merchantOpen && form.recruitDate.isEmpty ? 1 : 0)
    }

    private var identityGaps: Int {
        (form.realName.isEmpty ? 1 : 0) + (form.idNo.isEmpty ? 1 : 0)
    }

    private var ticketGapTotal: Int {
        dateGaps + (form.tickets.isEmpty ? 4 : 0) + identityGaps
    }

    private var issues: [Issue] {
        var list: [Issue] = []
        if form.name.trimmingCharacters(in: .whitespaces).isEmpty {
            list.append(Issue(key: "name", label: c("主题名称", "Theme name"), whereText: c("创作 · 顶部标题", "Draft · title at the top")))
        }
        for gap in detailGaps {
            list.append(Issue(key: "detail", label: show(gap), whereText: c("主题详情", "Theme details")))
        }
        if form.chapters.isEmpty {
            list.append(Issue(key: "chapters", label: c("至少创建一个章节", "Create at least one chapter"), whereText: c("创作 · 章节", "Draft · chapters")))
        }
        for (index, chapter) in form.chapters.enumerated() where chapter.nodes.isEmpty {
            let title = chTitle(chapter, index)
            list.append(Issue(key: "chapters", label: c("\(title.zh) 还没有节点", "\(title.en) has no stops yet"), whereText: c("创作 · 章节", "Draft · chapters")))
        }
        if form.startDate.isEmpty { list.append(Issue(key: "dates", label: c("开始日期", "Start date"), whereText: c("票务设置 · 档期", "Ticketing · schedule"))) }
        if form.endDate.isEmpty { list.append(Issue(key: "dates", label: c("结束日期", "End date"), whereText: c("票务设置 · 档期", "Ticketing · schedule"))) }
        if form.merchantOpen && form.recruitDate.isEmpty {
            list.append(Issue(key: "dates", label: c("招商截止日期", "Recruiting deadline"), whereText: c("票务设置 · 档期", "Ticketing · schedule")))
        }
        if form.tickets.isEmpty {
            list.append(Issue(key: "tickets", label: c("至少添加一个票种", "Add at least one ticket"), whereText: c("票务设置 · 票务", "Ticketing · tickets")))
        }
        if form.realName.isEmpty || form.idNo.isEmpty {
            list.append(Issue(key: "identity", label: c("发布者实名", "Publisher identity"), whereText: c("票务设置 · 发布者实名", "Ticketing · publisher identity")))
        }
        return list
    }

    private var nameBinding: Binding<String> { Binding(get: { form.name }, set: { form.name = String($0.prefix(30)); markDirty() }) }
    private var descBinding: Binding<String> { Binding(get: { form.desc }, set: { form.desc = String($0.prefix(200)); markDirty() }) }
    private var plotBinding: Binding<String> { Binding(get: { form.plot }, set: { form.plot = $0; markDirty() }) }
    private var realNameBinding: Binding<String> { Binding(get: { form.realName }, set: { form.realName = $0; markDirty() }) }
    private var idBinding: Binding<String> { Binding(get: { form.idNo }, set: { form.idNo = String($0.prefix(18)); markDirty() }) }
    private var merchantBinding: Binding<Bool> { Binding(get: { form.merchantOpen }, set: { form.merchantOpen = $0; markDirty() }) }
    private var clubInviteBinding: Binding<Bool> { Binding(get: { form.clubInvite }, set: { form.clubInvite = $0; markDirty() }) }
    private var teamBinding: Binding<Bool> { Binding(get: { form.teamOn }, set: { form.teamOn = $0; markDirty() }) }
    private var squareBinding: Binding<Bool> { Binding(get: { form.square }, set: { form.square = $0; markDirty() }) }
    private var castNamedBinding: Binding<Bool> { Binding(get: { form.castNamed }, set: { form.castNamed = $0; markDirty() }) }
    private var castOnBinding: Binding<Bool> {
        Binding(get: { form.castOn }, set: { new in
            form.castOn = new
            markDirty()
            report(new ? c("角色已露面", "Characters are visible") : c("角色已隐藏，角色都留着", "Characters are hidden. They stay in the theme."))
        })
    }

    private func chapterTitleBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.chapters.indices.contains(index) ? form.chapters[index].title : "" }, set: { new in
            guard form.chapters.indices.contains(index) else { return }
            form.chapters[index].title = String(new.prefix(30))
            markDirty()
        })
    }

    private func chapterStoryBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.chapters.indices.contains(index) ? form.chapters[index].story : "" }, set: { new in
            guard form.chapters.indices.contains(index) else { return }
            form.chapters[index].story = String(new.prefix(500))
            markDirty()
        })
    }

    private func chapterOutroBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.chapters.indices.contains(index) ? form.chapters[index].outro : "" }, set: { new in
            guard form.chapters.indices.contains(index) else { return }
            form.chapters[index].outro = new
            markDirty()
        })
    }

    private func blockTextBinding(_ ci: Int, _ bi: Int) -> Binding<String> {
        Binding(get: {
            guard form.chapters.indices.contains(ci), form.chapters[ci].blocks.indices.contains(bi) else { return "" }
            return form.chapters[ci].blocks[bi].text
        }, set: { new in
            guard form.chapters.indices.contains(ci), form.chapters[ci].blocks.indices.contains(bi) else { return }
            form.chapters[ci].blocks[bi].text = new
            if bi == 0, form.chapters[ci].story.isEmpty { form.chapters[ci].story = new }
            let texts = form.chapters[ci].blocks.filter { $0.type == "text" }
            if new.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, texts.count > 1, form.chapters[ci].blocks[bi].type == "text", bi > 0 {
                form.chapters[ci].blocks.remove(at: bi)
            }
            markDirty()
        })
    }

    private func identNameBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.idents.indices.contains(index) ? form.idents[index].name : "" }, set: { new in
            guard form.idents.indices.contains(index) else { return }
            form.idents[index].name = new
        })
    }

    private func identNoteBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.idents.indices.contains(index) ? form.idents[index].note : "" }, set: { new in
            guard form.idents.indices.contains(index) else { return }
            form.idents[index].note = new
        })
    }

    private var roleNameBinding: Binding<String> { Binding(get: { roleEdit?.name ?? "" }, set: { roleEdit?.name = $0 }) }
    private var roleIdentityBinding: Binding<String> { Binding(get: { roleEdit?.identity ?? "" }, set: { roleEdit?.identity = $0 }) }
    private func roleLine(_ key: WritableKeyPath<Role, String>) -> Binding<String> {
        Binding(get: { roleEdit?[keyPath: key] ?? "" }, set: { roleEdit?[keyPath: key] = $0 })
    }
    private var editTitle: Binding<String> { Binding(get: { chapterEdit?.title ?? "" }, set: { chapterEdit?.title = String($0.prefix(30)) }) }
    private var editReward: Binding<String> { Binding(get: { chapterEdit?.reward ?? "" }, set: { chapterEdit?.reward = $0 }) }
    private var editStory: Binding<String> { Binding(get: { chapterEdit?.story ?? "" }, set: { chapterEdit?.story = $0 }) }
    private func editFlag(_ key: WritableKeyPath<Chapter, Bool>) -> Binding<Bool> {
        Binding(get: { chapterEdit?[keyPath: key] ?? false }, set: { chapterEdit?[keyPath: key] = $0 })
    }
    private var nodeNameBinding: Binding<String> { Binding(get: { nodeEdit?.name ?? "" }, set: { nodeEdit?.name = $0 }) }
    private var nodeDescBinding: Binding<String> { Binding(get: { nodeEdit?.desc ?? "" }, set: { nodeEdit?.desc = $0 }) }
    private var ticketNameBinding: Binding<String> { Binding(get: { ticketEdit?.name ?? "" }, set: { ticketEdit?.name = $0 }) }
    private var ticketNoteBinding: Binding<String> { Binding(get: { ticketEdit?.note ?? "" }, set: { ticketEdit?.note = $0 }) }

    private func markDirty() { if form.saved != "saved" { form.saved = "local" } }
    private func nid(_ prefix: String) -> String { seq += 1; return "\(prefix)-\(seq)" }
    private func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }
    private func show(_ text: String) -> CheinCopy { c(text, Self.english[text] ?? text) }
    private func report(_ copy: CheinCopy) { toast = copy }

    private func missCount(_ n: Int) -> CheinCopy {
        c("* 还有 \(n) 项未填", n == 1 ? "* 1 item to fill in" : "* \(n) items to fill in")
    }

    private func modeName(_ mode: Int) -> CheinCopy {
        mode == 2 ? c("自由探索", "Free explore") : c("城市定向", "City orienteering")
    }

    private func styleName(_ index: Int) -> CheinCopy { Self.styleNames[index % Self.styleNames.count] }

    private func money(_ n: Int) -> CheinCopy { n > 0 ? c("¥\(n)", "¥\(n)") : c("免费", "Free") }

    private func chTitle(_ chapter: Chapter, _ index: Int) -> CheinCopy {
        if chapter.opening {
            return show(chapter.title.isEmpty ? "序章" : chapter.title)
        }
        let raw = chapter.title
        if raw.range(of: "^第.{1,3}章", options: .regularExpression) != nil { return show(raw) }
        if raw.isEmpty { return c("第\(index + 1)章", "Chapter \(index + 1)") }
        return c("第\(index + 1)章 \(raw)", "Chapter \(index + 1) \(Self.english[raw] ?? raw)")
    }

    private func fmtDate(_ value: String) -> CheinCopy {
        if value.isEmpty { return c("未设置", "Not set") }
        let bits = value.split(separator: " ")
        let date = bits[0].split(separator: "-")
        guard date.count == 3, let month = Int(date[1]), let day = Int(date[2]) else { return c(value, value) }
        let time = bits.count > 1 ? " \(bits[1])" : ""
        return c("\(month)月\(day)日\(time)", "\(day) \(Self.monthEn[month] ?? "")\(time)")
    }

    private func ticketLine(_ ticket: Ticket) -> CheinCopy {
        let mode = modeName(form.playMode)
        let child = ticket.child ? c(" · 1 大 1 小", " · 1 adult, 1 child") : c("", "")
        return c("\(money(ticket.price).zh) · \(mode.zh) · \(ticket.stock) 张\(child.zh)", "\(money(ticket.price).en) · \(mode.en) · \(ticket.stock)\(child.en)")
    }

    private func blockKind(_ type: String) -> CheinCopy {
        switch type {
        case "divider": c("分割线", "Divider")
        case "image": c("图片", "Image")
        case "audio": c("音频", "Audio")
        case "branch": c("分支任务", "Branch quest")
        default: c("玩法节点", "Game stop")
        }
    }

    private func lockOr(_ run: () -> Void) { if isLocked { askLock() } else { run() } }

    private func askLock() {
        ask = L18Ask(
            title: c("这些改动存不下来", "These changes can't be saved"),
            message: c("主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。要改这些只能先下架 → 退款 → 重发。其余文案与图片的修改可以正常保存。", "This theme is approved and on sale, so the dates, chapter structure, ticket types, and prices stay locked. To change those, unlist it, refund, then publish again. Other words and pictures can still be saved."),
            confirm: L18Copy.gotIt,
            cancel: nil,
            danger: false,
            action: .lock
        )
    }

    private func askSave() {
        ask = L18Ask(
            title: c("保存修改后需重新审核", "Saving sends it for review again"),
            message: c("主题与引用的玩法将一起审核。审核通过前，玩家看到的仍是上一版。", "The theme and the games it uses are reviewed together. Until that passes, players still see the previous version."),
            confirm: c("提交审核", "Submit for review"),
            cancel: L18Copy.cancel,
            danger: false,
            action: .saveEdit
        )
    }

    private func askWithdraw(backTo: String) {
        ask = L18Ask(
            title: c("撤回这次提交？", "Withdraw this submission?"),
            message: c("撤回后主题回到草稿，可以修改后重新提交。", "After withdrawing, the theme returns to draft. Edit it and resubmit."),
            confirm: c("撤回", "Withdraw"),
            cancel: L18Copy.cancel,
            danger: true,
            action: .withdraw(backTo)
        )
    }

    private func askClear() {
        ask = L18Ask(
            title: c("清空本地草稿？", "Clear the local draft?"),
            message: c("本机保存的内容会被清空，云端草稿不受影响。", "What's saved on this device is cleared. The cloud draft stays."),
            confirm: c("清空", "Clear"),
            cancel: L18Copy.cancel,
            danger: true,
            action: .clearDraft
        )
    }

    private func askRealName() {
        ask = L18Ask(
            title: c("修改实名", "Change your legal name"),
            message: c("修改实名请联系客服，工作日 10:00–19:00 在线。", "Contact support to change your legal name. They're here on weekdays, 10:00–19:00."),
            confirm: c("联系客服", "Contact support"),
            cancel: L18Copy.cancel,
            danger: false,
            action: .realName
        )
    }

    private func saveDraft() {
        form.saved = "saved"
        live = "draft"
        sheet = nil
        report(c("已保存草稿", "Draft saved"))
    }

    private func attemptPublish() {
        let list = issues
        if !list.isEmpty {
            let shown = list.prefix(5).map { $0.label.zh }.joined(separator: "、")
            let shownEn = list.prefix(5).map { $0.label.en }.joined(separator: ", ")
            let more = list.count > 5
            sheet = nil
            ask = L18Ask(
                title: c("还有 \(list.count) 项未填", list.count == 1 ? "1 item still empty" : "\(list.count) items still empty"),
                message: c("\(shown)\(more ? " 等" : "")。填完后才能发布。", "\(shownEn)\(more ? ", and more" : ""). Fill these in before you publish."),
                confirm: L18Copy.fillIn,
                cancel: nil,
                danger: false,
                action: .missing(list[0].key)
            )
            return
        }
        if mode == .edit {
            sheet = nil
            askSave()
        } else {
            sheet = nil
            live = "submitting"
        }
    }

    private func goIssue(_ key: String) {
        switch key {
        case "detail":
            live = "normal"
            sheet = .detail
        case "name", "chapters":
            live = "normal"
            sheet = nil
        default:
            live = "step3"
            sheet = nil
        }
    }

    private func beginChapter(opening: Bool) {
        chapterEditIndex = -1
        chapterEdit = Chapter.fresh(id: nid("ch"), title: opening ? "序章" : "", opening: opening)
        sheet = .chapter
    }

    private func beginChapterEdit(_ index: Int) {
        chapterEditIndex = index
        chapterEdit = form.chapters[index]
        sheet = .chapter
    }

    private func saveChapter() {
        guard var chapter = chapterEdit else { return }
        if chapter.title.trimmingCharacters(in: .whitespaces).isEmpty {
            chapter.title = chapter.opening ? "序章" : ""
        }
        if chapter.blocks.isEmpty {
            chapter.blocks = [Block(id: nid("b"), type: "text", text: chapter.story, node: "", playing: false, img: 0)]
        } else if chapter.blocks[0].type == "text", chapter.blocks[0].text.isEmpty {
            chapter.blocks[0].text = chapter.story
        }
        if chapterEditIndex < 0 {
            if chapter.opening { form.chapters.insert(chapter, at: 0) } else { form.chapters.append(chapter) }
            report(chapter.opening ? c("已添加序章", "Prologue added") : c("已添加章节", "Chapter added"))
        } else if form.chapters.indices.contains(chapterEditIndex) {
            form.chapters[chapterEditIndex] = chapter
            report(c("章节已保存", "Chapter saved"))
        }
        markDirty()
        sheet = nil
    }

    private func askDeleteChapter() {
        guard let chapter = chapterEdit else { return }
        let title = chTitle(chapter, max(0, chapterEditIndex))
        sheet = nil
        ask = L18Ask(
            title: c("确认删除章节", "Delete this chapter?"),
            message: c("「\(title.zh)」及其 \(chapter.nodes.count) 个节点会被删除。删除后 5 秒内可以撤销。", "“\(title.en)” and its \(chapter.nodes.count) stops will be deleted. You can undo for a few seconds."),
            confirm: L18Copy.delete,
            cancel: L18Copy.cancel,
            danger: true,
            action: .deleteChapter(chapter.id)
        )
    }

    private func beginNode(_ index: Int) {
        let chapter = form.chapters[index]
        if form.playMode == 1 && chapter.story.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            report(c("先写这一章的剧情，再创建节点", "Write this chapter's story before you add a stop"))
            openStory(index)
            return
        }
        nodeChapter = index
        nodeIndex = -1
        nodeDirect = false
        nodeEdit = Stop(id: nid("n"), name: "", addr: "", game: "", desc: "", visit: 0, radius: 300, photos: 0)
        gameQuery = ""
        locQuery = ""
        sheet = .node
    }

    private func beginNodeEdit(_ chapter: Int, _ index: Int) {
        guard form.chapters.indices.contains(chapter), form.chapters[chapter].nodes.indices.contains(index) else { return }
        nodeChapter = chapter
        nodeIndex = index
        nodeEdit = form.chapters[chapter].nodes[index]
        gameQuery = ""
        locQuery = ""
        if !nodeDirect { sheet = .node }
    }

    private func saveNode() {
        guard var node = nodeEdit else { return }
        if node.name.trimmingCharacters(in: .whitespaces).isEmpty {
            report(c("请填写节点名称", "Enter a name for the stop"))
            return
        }
        if node.game.isEmpty { node.game = Self.games[0].title }
        guard form.chapters.indices.contains(nodeChapter) else { return }
        if nodeIndex < 0 {
            form.chapters[nodeChapter].nodes.append(node)
            form.chapters[nodeChapter].blocks.append(Block(id: nid("b"), type: "game", text: "", node: node.name, playing: false, img: 0))
            report(c("已添加节点", "Stop added"))
        } else {
            let old = form.chapters[nodeChapter].nodes[nodeIndex].name
            form.chapters[nodeChapter].nodes[nodeIndex] = node
            for bi in form.chapters[nodeChapter].blocks.indices where form.chapters[nodeChapter].blocks[bi].type == "game" && form.chapters[nodeChapter].blocks[bi].node == old {
                form.chapters[nodeChapter].blocks[bi].node = node.name
            }
            report(c("节点已保存", "Stop saved"))
        }
        markDirty()
        sheet = nil
    }

    private func askDeleteNode() {
        guard let node = nodeEdit else { return }
        sheet = nil
        ask = L18Ask(
            title: c("确认删除节点", "Delete this stop?"),
            message: c("删除「\(node.name)」。删除后 5 秒内可以撤销，过后不可恢复。", "Delete “\(Self.english[node.name] ?? node.name)”. You can undo for a few seconds. After that, it's gone."),
            confirm: L18Copy.delete,
            cancel: L18Copy.cancel,
            danger: true,
            action: .deleteNode(node.id, nodeChapter)
        )
    }

    private func pickPlace(_ place: Place) {
        if nodeDirect {
            guard form.chapters.indices.contains(nodeChapter), form.chapters[nodeChapter].nodes.indices.contains(nodeIndex) else { return }
            form.chapters[nodeChapter].nodes[nodeIndex].name = place.name
            form.chapters[nodeChapter].nodes[nodeIndex].addr = place.addr
            markDirty()
            sheet = nil
            nodeDirect = false
            report(c("地点已更新", "Place updated"))
            return
        }
        if nodeEdit?.name.isEmpty != false { nodeEdit?.name = place.name }
        nodeEdit?.addr = place.addr
        sheet = .node
    }

    private func beginTicket(child: Bool) {
        ticketIndex = -1
        ticketEdit = Ticket(id: nid("k"), name: child ? "亲子票" : "", price: child ? 59 : 39, stock: 50, child: child, saleStart: "", saleEnd: "", note: "")
        sheet = .ticket
    }

    private func beginTicketEdit(_ index: Int) {
        ticketIndex = index
        ticketEdit = form.tickets[index]
        sheet = .ticket
    }

    private func saveTicket() {
        guard var ticket = ticketEdit else { return }
        if ticket.name.trimmingCharacters(in: .whitespaces).isEmpty { ticket.name = ticket.child ? "亲子票" : "标准票" }
        if ticketIndex < 0 {
            form.tickets.append(ticket)
            report(c("已添加票种", "Ticket added"))
        } else if form.tickets.indices.contains(ticketIndex) {
            form.tickets[ticketIndex] = ticket
            report(c("票种已保存", "Ticket saved"))
        }
        markDirty()
        sheet = nil
    }

    private func askDeleteTicket() {
        guard ticketIndex >= 0 else { return }
        ask = L18Ask(
            title: c("删除这个票种？", "Delete this ticket type?"),
            message: c("删除后玩家将看不到这个票种。", "Once deleted, players can no longer see this ticket type."),
            confirm: L18Copy.delete,
            cancel: L18Copy.cancel,
            danger: true,
            action: .deleteTicket(ticketIndex)
        )
    }

    private func beginRole(_ index: Int) {
        roleIndex = index
        if index < 0 {
            roleEdit = Role(id: nid("r"), name: "", identity: "", color: Int.random(in: 0..<Self.face.count), low: "", mid: "", high: "")
        } else {
            roleEdit = form.cast[index]
        }
        sheet = .role
    }

    private func saveRole() {
        guard let role = roleEdit else { return }
        if role.name.trimmingCharacters(in: .whitespaces).isEmpty {
            report(c("请填写名字", "Enter a name"))
            return
        }
        if roleIndex < 0 { form.cast.append(role) } else if form.cast.indices.contains(roleIndex) { form.cast[roleIndex] = role }
        markDirty()
        sheet = .cast
    }

    private func askDeleteRole() {
        ask = L18Ask(
            title: c("删除这个角色？", "Delete this role?"),
            message: c("故事流里这个角色的对白会改为旁白。", "This character's dialogue in the story flow will become narration."),
            confirm: c("删除角色", "Delete role"),
            cancel: L18Copy.cancel,
            danger: true,
            action: .deleteRole(roleIndex)
        )
    }

    private func openStory(_ index: Int) {
        storyIndex = index
        sheet = .story
    }

    private func addBlock(_ index: Int, _ type: String) {
        guard form.chapters.indices.contains(index) else { return }
        if type == "game", form.chapters[index].nodes.isEmpty {
            beginNode(index)
            return
        }
        var block = Block(id: nid("b"), type: type, text: "", node: "", playing: false, img: 0)
        if type == "branch" { block.text = "往哪边走？" }
        if type == "audio" { block.text = "钟声采样.m4a" }
        if type == "game" { block.node = form.chapters[index].nodes[0].name }
        form.chapters[index].blocks.append(block)
        markDirty()
    }

    private func cycleCover(_ index: Int) {
        guard form.chapters.indices.contains(index) else { return }
        let current = form.chapters[index].cover ?? -1
        form.chapters[index].cover = current + 1
        markDirty()
    }

    private func insertImage() {
        guard let pickSel else {
            report(c("先选一张图片", "Choose an image first"))
            return
        }
        guard form.chapters.indices.contains(pickChapter) else { return }
        form.chapters[pickChapter].blocks.append(Block(id: nid("b"), type: "image", text: "", node: "", playing: false, img: pickSel))
        markDirty()
        sheet = live == "step2" ? nil : .story
        report(c("已插入图片", "Image inserted"))
    }

    private func toggleCat(_ key: String) {
        if let index = form.cats.firstIndex(of: key) {
            form.cats.remove(at: index)
        } else if form.cats.count >= 3 {
            report(c("最多选择 3 个类别", "Choose up to 3 categories"))
            return
        } else {
            form.cats.append(key)
        }
        markDirty()
    }

    private func toggleAudio() {
        if form.audio.isEmpty {
            form.audio = "老城厢钟声.mp3"
            report(c("已上传主题配乐", "Theme music uploaded"))
        } else {
            form.audio = ""
            report(c("已移除", "Removed"))
        }
        markDirty()
    }

    private func toggleForeshadow() {
        if form.foreshadow.isEmpty {
            form.foreshadow = "钟楼的第十三声"
            report(c("已埋下伏笔「钟楼的第十三声」", "Planted the foreshadowing “The bell tower's thirteenth chime”"))
        } else {
            form.foreshadow = ""
            report(c("已移除伏笔", "Foreshadowing removed"))
        }
        markDirty()
    }

    private func openDate(_ target: String, current: String, backTicket: Bool) {
        var edit = DateEdit()
        edit.target = target
        edit.backTicket = backTicket
        edit.hour = target == "end" || target == "saleEnd" ? 21 : 9
        if let parsed = Self.parseDate(current) {
            edit.year = parsed.y
            edit.month = parsed.m
            edit.day = parsed.d
            edit.pickedYear = parsed.y
            edit.pickedMonth = parsed.m
            edit.hour = parsed.hh
            edit.minute = parsed.mm
        }
        dateEdit = edit
        sheet = .date
    }

    private func confirmDate() {
        guard dateEdit.day > 0 else {
            report(c("请选择日期", "Choose a date"))
            return
        }
        let day = String(format: "%04d-%02d-%02d", dateEdit.pickedYear, dateEdit.pickedMonth, dateEdit.day)
        let value = dateEdit.target == "recruit" ? day : day + String(format: " %02d:%02d", dateEdit.hour, dateEdit.minute)
        if dateEdit.backTicket, dateEdit.target != "start" {
            if dateEdit.target == "saleEnd", let start = ticketEdit?.saleStart, !start.isEmpty, value <= start {
                report(c("结束时间必须晚于开始时间", "The end has to be after the start"))
                return
            }
            if dateEdit.target == "saleStart" { ticketEdit?.saleStart = value }
            if dateEdit.target == "saleEnd" { ticketEdit?.saleEnd = value }
            sheet = .ticket
        } else if dateEdit.target == "start" && dateEdit.backTicket {
            if !form.endDate.isEmpty && value >= form.endDate {
                report(c("结束时间必须晚于开始时间", "The end has to be after the start"))
                return
            }
            form.startDate = value
            sheet = .ticket
        } else {
            if dateEdit.target == "end", !form.startDate.isEmpty, value <= form.startDate {
                report(c("结束时间必须晚于开始时间", "The end has to be after the start"))
                return
            }
            if dateEdit.target == "start", !form.endDate.isEmpty, value >= form.endDate {
                report(c("结束时间必须晚于开始时间", "The end has to be after the start"))
                return
            }
            if dateEdit.target == "recruit", !form.startDate.isEmpty, value > String(form.startDate.prefix(10)) {
                report(c("招商截止要早于开始日期", "Recruiting has to close before the start date"))
                return
            }
            if dateEdit.target == "start" { form.startDate = value }
            if dateEdit.target == "end" { form.endDate = value }
            if dateEdit.target == "recruit" { form.recruitDate = value }
            markDirty()
            sheet = nil
        }
        markDirty()
    }

    private func shiftMonth(_ delta: Int) {
        var month = dateEdit.month + delta
        var year = dateEdit.year
        if month < 1 { month = 12; year -= 1 }
        if month > 12 { month = 1; year += 1 }
        if year < 2026 || (year == 2026 && month < 12) {
            report(c("不能早于本月", "Can't go earlier than this month"))
            return
        }
        dateEdit.year = year
        dateEdit.month = month
    }

    private var leadingBlanks: Int {
        let comps = DateComponents(year: dateEdit.year, month: dateEdit.month, day: 1)
        let date = Calendar(identifier: .gregorian).date(from: comps) ?? Date()
        return Calendar(identifier: .gregorian).component(.weekday, from: date) - 1
    }

    private var daysInMonth: Int {
        let comps = DateComponents(year: dateEdit.year, month: dateEdit.month)
        let date = Calendar(identifier: .gregorian).date(from: comps) ?? Date()
        return Calendar(identifier: .gregorian).range(of: .day, in: .month, for: date)?.count ?? 30
    }

    private func isPast(_ day: Int) -> Bool {
        if dateEdit.year == 2026 && dateEdit.month == 12 { return day < 11 }
        return false
    }

    private func rememberUndo(_ label: CheinCopy, idents: [Ident]? = nil, roles: [Role]? = nil) {
        undoSnap = form.chapters
        undoIdents = idents
        undoRoles = roles
        undo = label
        undoToken += 1
    }

    private func moveRole(_ index: Int, _ delta: Int) {
        let next = index + delta
        guard form.cast.indices.contains(next) else { return }
        let item = form.cast.remove(at: index)
        form.cast.insert(item, at: next)
        markDirty()
    }

    private func moveChapter(_ index: Int, _ delta: Int) {
        let next = index + delta
        guard form.chapters.indices.contains(next) else { return }
        let item = form.chapters.remove(at: index)
        form.chapters.insert(item, at: next)
        markDirty()
    }

    private func moveNode(_ chapter: Int, _ index: Int, _ delta: Int) {
        guard form.chapters.indices.contains(chapter) else { return }
        let next = index + delta
        guard form.chapters[chapter].nodes.indices.contains(next) else { return }
        let item = form.chapters[chapter].nodes.remove(at: index)
        form.chapters[chapter].nodes.insert(item, at: next)
        markDirty()
    }

    private func moveBlock(_ chapter: Int, _ index: Int, _ delta: Int) {
        guard form.chapters.indices.contains(chapter) else { return }
        let next = index + delta
        guard form.chapters[chapter].blocks.indices.contains(next) else { return }
        let item = form.chapters[chapter].blocks.remove(at: index)
        form.chapters[chapter].blocks.insert(item, at: next)
        markDirty()
    }

    private func moveIdent(_ index: Int, _ delta: Int) {
        let next = index + delta
        guard form.idents.indices.contains(next) else { return }
        let item = form.idents.remove(at: index)
        form.idents.insert(item, at: next)
    }

    private func reorderGesture(id: String, onMove: @escaping (Int) -> Void, onDelete: @escaping () -> Void) -> some Gesture {
        DragGesture(minimumDistance: 0).onChanged { value in
            if holdTask == nil && holdID != id {
                holdTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    guard !Task.isCancelled else { return }
                    holdID = id
                    holdArmed = true
                    holdAte = true
                    trashShown = true
                }
            }
            guard holdID == id else {
                if abs(value.translation.width) > 8 || abs(value.translation.height) > 8 {
                    holdTask?.cancel()
                    holdTask = nil
                }
                return
            }
            holdDY = value.translation.height
            trashHot = value.translation.height > 120
        }.onEnded { value in
            let mine = holdID == id
            holdTask?.cancel()
            holdTask = nil
            if mine {
                if trashHot || value.translation.height > 140 { onDelete() }
                else if value.translation.height > 56 { onMove(1) }
                else if value.translation.height < -56 { onMove(-1) }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    holdAte = false
                }
            }
            if holdID == id {
                holdID = nil
                holdArmed = false
                holdDY = 0
                trashShown = false
                trashHot = false
            }
        }
    }

    private var frontIsMenu: Bool {
        if share != nil { return false }
        return sheet.map(isMenu) ?? false
    }

    private var coverBehind: Bool {
        if share != nil { return sheet != nil }
        return sheetBehind != nil
    }

    private func isMenu(_ kind: Sheet) -> Bool {
        switch kind {
        case .menu, .withdraw, .hours, .nextStop, .clubs: true
        default: false
        }
    }

    private func dismissCover() {
        if share != nil {
            share = nil
            return
        }
        if let behind = sheetBehind {
            sheet = behind
        } else {
            sheet = nil
        }
    }

    private var trashTray: some View {
        VStack(spacing: 4) {
            Image(systemName: "trash")
                .font(.chein(.title3))
            L18Label(copy: c("拖到这里删除", "Drag here to delete"), style: .caption, weight: .semibold)
        }
        .foregroundStyle(trashHot ? CheinColor.primaryText : CheinColor.textSecondary)
        .frame(maxWidth: .infinity, minHeight: 86)
        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.card))
        .overlay {
            if trashHot {
                CheinColor.destructive.clipShape(CheinRadius.continuous(CheinRadius.card))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.side)
        .animation(CheinMotion.glass, value: trashShown)
        .animation(CheinMotion.pop, value: trashHot)
    }

    private func dateRow(_ key: String, _ title: CheinCopy) -> some View {
        let value: String = key == "start" ? form.startDate : key == "end" ? form.endDate : form.recruitDate
        return Button { lockOr { openDate(key, current: value, backTicket: false) } } label: {
            HStack {
                HStack(spacing: 2) {
                    L18Label(copy: title, style: .body)
                    Text("*").foregroundStyle(CheinColor.destructive)
                }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: fmtDate(value), style: .footnote, color: value.isEmpty ? CheinColor.textTertiary : CheinColor.textSecondary)
                Image(systemName: "chevron.right").font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(L18TopicEditorPressStyle())
    }

    private func sectionHead(_ title: CheinCopy, missing: Int, anchor: String, scroll: @escaping () -> Void = {}) -> some View {
        HStack {
            L18Label(copy: title, style: .body, weight: .semibold)
            Spacer(minLength: CheinSpace.side)
            if missing > 0 {
                Button(action: scroll) {
                    L18Label(copy: missCount(missing), style: .footnote, weight: .semibold, color: CheinColor.destructive)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .accessibilityLabel(c("还有 \(missing) 项未填，去填写", "\(missing) to fill in").text(lang))
                .accessibilityIdentifier(anchor)
            }
        }
        .padding(.top, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
    }

    private func valueRow(_ title: CheinCopy, _ value: CheinCopy?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                L18Label(copy: title, style: .body)
                Spacer(minLength: CheinSpace.side)
                if let value { L18Label(copy: value, style: .footnote, color: CheinColor.textSecondary) }
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEditorPressStyle())
    }

    private func header(_ title: CheinCopy, complete: Bool, missing: CheinCopy, confirm: Bool = true, close: (() -> Void)? = nil, action: @escaping () -> Void) -> some View {
        L18SheetHeader(title: title, complete: confirm ? complete : true, missing: missing, onClose: { (close ?? { sheet = nil })() }, onConfirm: confirm ? action : nil)
    }

    private func backHeader(_ title: CheinCopy, back: @escaping () -> Void) -> some View {
        HStack {
            CheinBackButton(action: back)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: title, style: .body, weight: .semibold, align: .center)
            Spacer(minLength: CheinSpace.side)
            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func sheetChrome<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .background(CheinColor.ground.ignoresSafeArea())
            .presentationDetents([.large])
            .presentationBackground(CheinColor.ground)
    }

    private func labeled<Content: View>(_ title: CheinCopy, trailing: CheinCopy? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                L18Label(copy: title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                Spacer(minLength: CheinSpace.side)
                if let trailing { L18Label(copy: trailing, style: .caption, color: CheinColor.textTertiary) }
            }
            content()
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func chipWrap(_ items: [(CheinCopy, Bool)], label: ((CheinCopy) -> CheinCopy)? = nil, pick: @escaping (Int) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(items.indices, id: \.self) { index in
                CheinChip(items[index].0.text(lang), isOn: items[index].1) { pick(index) }
                    .accessibilityLabel((label?(items[index].0) ?? items[index].0).text(lang))
            }
        }
        .cheinHaptic(.selection, trigger: items.map(\.1))
    }

    private func segment(_ items: [CheinCopy], selected: Int, label: ((CheinCopy) -> CheinCopy)? = nil, pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 4) {
            ForEach(items.indices, id: \.self) { index in
                Button { pick(index) } label: {
                    L18Label(copy: items[index], style: .footnote, weight: .semibold, color: selected == index ? CheinColor.primaryText : CheinColor.textPrimary, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .padding(.horizontal, 6)
                        .background(selected == index ? CheinColor.primaryFill : Color.clear, in: Capsule())
                }
                .buttonStyle(L18TopicEditorPressStyle())
                .accessibilityLabel((label?(items[index]) ?? items[index]).text(lang))
            }
        }
        .padding(4)
        .background(CheinColor.secondaryFill, in: Capsule())
        .cheinHaptic(.selection, trigger: selected)
    }

    private func stepper(_ value: Int, text: CheinCopy, range: ClosedRange<Int>, step: Int = 1, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 0) {
            Button { set(max(range.lowerBound, value - step)) } label: {
                Image(systemName: "minus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(Text(lang == .en ? "Decrease" : "减少"))
            L18Label(copy: text, style: .body, weight: .semibold, align: .center).frame(minWidth: 58)
            Button { set(min(range.upperBound, value + step)) } label: {
                Image(systemName: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
            .accessibilityLabel(Text(lang == .en ? "Increase" : "增加"))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .cheinHaptic(.selection, trigger: value)
    }

    private func modeOption(_ value: Int, _ title: CheinCopy, _ detail: CheinCopy) -> some View {
        Button { modePick = value } label: {
            HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                Image(systemName: value == 2 ? "location.north" : "flag").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                VStack(alignment: .leading, spacing: 4) {
                    L18Label(copy: title, style: .body, weight: .semibold)
                    L18Label(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                if modePick == value { Image(systemName: "checkmark").font(.chein(.body, weight: .bold)) }
            }
            .padding(CheinSpace.side)
            .frame(minHeight: CheinSpace.rowHeight)
            .background(modePick == value ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .padding(.horizontal, CheinSpace.side)
    }

    private func tag(_ copy: CheinCopy, ink: Color) -> some View {
        L18Label(copy: copy, style: .caption, weight: .semibold, color: ink)
            .padding(.horizontal, 8)
            .frame(minHeight: 28)
            .background(CheinColor.secondaryFill, in: Capsule())
    }

    private func pill(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L18Label(copy: title, style: .footnote, weight: .semibold)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L18TopicEditorPressStyle())
    }

    private func storyAdd(_ title: CheinCopy, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).frame(width: CheinHit.minimum, height: 28)
                L18Label(copy: title, style: .caption, align: .center)
            }
            .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .buttonStyle(L18TopicEditorPressStyle())
        .accessibilityLabel(c("添加\(title.zh)", "Add \(title.en)").text(lang))
    }

    private func coverThumb(wide: Bool, delete: @escaping () -> Void) -> some View {
        ZStack(alignment: .topTrailing) {
            CheinColor.secondaryFill.frame(width: wide ? 120 : 72, height: wide ? 72 : 96).clipShape(CheinRadius.continuous(CheinRadius.m))
            Button(action: delete) {
                Image(systemName: "xmark").frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEditorPressStyle())
        }
    }

    private func smallButton(_ title: CheinCopy, primary: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L18Label(copy: title, style: .footnote, weight: .semibold, color: primary ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
        }
        .buttonStyle(L18TopicEditorPressStyle())
    }

    private func result(tone: L18Banner.Tone, title: CheinCopy, message: CheinCopy, why: CheinCopy? = nil, buttons: AnyView) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Banner(title: title, message: message, tone: tone)
            if let why {
                L18Label(copy: why, style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
            }
            buttons.padding(.horizontal, CheinSpace.side)
        }
    }

    private func block(_ page: CheinCopy, _ title: CheinCopy, _ detail: CheinCopy, _ button: CheinCopy, go: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: page, style: .largeTitle, weight: .bold)
            L18Label(copy: title, style: .title3, weight: .semibold)
            L18Label(copy: detail, style: .body, color: CheinColor.textSecondary)
            CheinButton(button.text(lang), action: go)
        }
        .padding(CheinSpace.side)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

extension TopicEditorScreen {
    struct Draft: Equatable {
        var name = ""
        var desc = ""
        var plot = ""
        var cats: [String] = []
        var coverV = false
        var coversH = 0
        var audio = ""
        var playMode = 1
        var castOn = false
        var castNamed = true
        var idents: [Ident] = [Ident(id: "i1", name: "记者", note: "来调查钟楼停摆的真相")]
        var cast: [Role] = Role.samples
        var lookPreset = ""
        var lookStyle = 0
        var lookPalette = 0
        var foreshadow = ""
        var passRule = "all"
        var square = true
        var club = ""
        var chapters: [Chapter] = []
        var tickets: [Ticket] = []
        var startDate = ""
        var endDate = ""
        var recruitDate = ""
        var merchantOpen = true
        var clubInvite = true
        var teamOn = false
        var teamWhen = 0
        var teamMax = 4
        var realName = ""
        var idNo = ""
        var saved = ""

        static func step2() -> Draft {
            var draft = Draft()
            draft.chapters = [Chapter.fresh(id: "ch-step", title: "第一章")]
            return draft
        }

        static func project() -> Draft {
            var draft = Draft()
            draft.name = "城市线索路线"
            draft.desc = "沿着城市年轮，找到建筑细节与街区故事。4 小时 · 6 个节点，跟着线索走完整条路线。"
            draft.plot = "钟楼在 1937 年停摆，年份藏在老城厢的门牌里。"
            draft.cats = ["city", "culture"]
            draft.coverV = true
            draft.coversH = 1
            draft.castOn = true
            draft.lookPreset = "letter"
            draft.lookStyle = 1
            draft.lookPalette = 1
            draft.chapters = Chapter.route
            draft.tickets = [
                Ticket(id: "k1", name: "早鸟票", price: 29, stock: 30, child: false, saleStart: "2026-12-01 10:00", saleEnd: "2026-12-19 22:00", note: "建议穿着运动鞋，自备饮用水"),
                Ticket(id: "k2", name: "标准票", price: 39, stock: 80, child: false, saleStart: "2026-12-01 10:00", saleEnd: "2026-12-26 22:00", note: "")
            ]
            draft.startDate = "2026-12-20 09:00"
            draft.endDate = "2026-12-27 21:00"
            draft.recruitDate = "2026-12-15"
            draft.realName = "陈*远"
            draft.idNo = "3101**********2817"
            draft.saved = "saved"
            return draft
        }
    }

    struct Chapter: Identifiable, Equatable {
        var id: String
        var title: String
        var story: String
        var outro: String
        var reward: String
        var hostUnlock: Bool
        var ending: Bool
        var need: String
        var minStops: Int
        var opening: Bool
        var audio: Bool
        var cover: Int?
        var nodes: [Stop]
        var blocks: [Block]

        static func fresh(id: String, title: String, opening: Bool = false) -> Chapter {
            Chapter(id: id, title: title, story: "", outro: "", reward: "", hostUnlock: false, ending: false, need: "all", minStops: 1, opening: opening, audio: false, cover: nil, nodes: [], blocks: [Block(id: id + "-b", type: "text", text: "", node: "", playing: false, img: 0)])
        }

        static var route: [Chapter] {
            [
                make("ch1", "第一章 · 门牌上的年份", "老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。", [
                    Stop(id: "n1", name: "思南公馆", addr: "复兴中路 505 号", game: "细节观察", desc: "", visit: 0, radius: 300, photos: 1),
                    Stop(id: "n2", name: "周公馆", addr: "思南路 73 号", game: "秘密问答", desc: "", visit: 0, radius: 300, photos: 1)
                ]),
                make("ch2", "第二章 · 消失的钟楼", "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。", [
                    Stop(id: "n3", name: "上海音乐厅", addr: "延安东路 523 号", game: "细节观察", desc: "", visit: 0, radius: 300, photos: 1),
                    Stop(id: "n4", name: "大世界", addr: "西藏南路 1 号", game: "街头拼图", desc: "", visit: 0, radius: 300, photos: 1)
                ]),
                make("ch3", "第三章 · 年轮的终点", "最后一组数字指向外滩。把所有年份相加，就是答案。", [
                    Stop(id: "n5", name: "和平饭店", addr: "南京东路 20 号", game: "暗号接头", desc: "", visit: 0, radius: 300, photos: 1),
                    Stop(id: "n6", name: "外滩信号塔", addr: "中山东二路 1 号", game: "拍照时刻", desc: "", visit: 0, radius: 300, photos: 1)
                ])
            ]
        }

        private static func make(_ id: String, _ title: String, _ story: String, _ nodes: [Stop]) -> Chapter {
            var blocks = [Block(id: id + "-t", type: "text", text: story, node: "", playing: false, img: 0)]
            blocks += nodes.map { Block(id: $0.id + "-g", type: "game", text: "", node: $0.name, playing: false, img: 0) }
            return Chapter(id: id, title: title, story: story, outro: "", reward: "", hostUnlock: false, ending: false, need: "all", minStops: nodes.count, opening: false, audio: false, cover: nil, nodes: nodes, blocks: blocks)
        }
    }

    struct Stop: Identifiable, Equatable {
        var id: String
        var name: String
        var addr: String
        var game: String
        var desc: String
        var visit: Int
        var radius: Int
        var photos: Int
    }

    struct Block: Identifiable, Equatable {
        var id: String
        var type: String
        var text: String
        var node: String
        var playing: Bool
        var img: Int
    }

    struct Ticket: Identifiable, Equatable {
        var id: String
        var name: String
        var price: Int
        var stock: Int
        var child: Bool
        var saleStart: String
        var saleEnd: String
        var note: String
    }

    struct Role: Identifiable, Equatable {
        var id: String
        var name: String
        var identity: String
        var color: Int
        var low: String
        var mid: String
        var high: String

        static let samples: [Role] = [
            Role(id: "r1", name: "苏禾", identity: "主唱，三年前先走的人", color: 0, low: "你走吧，别回头。", mid: "下次再一起唱吧。", high: "谢谢你今晚来了。"),
            Role(id: "r2", name: "老周", identity: "钟表铺老板", color: 1, low: "", mid: "", high: "")
        ]
    }

    struct Ident: Identifiable, Equatable {
        var id: String
        var name: String
        var note: String
    }

    struct Place: Equatable { var name: String; var addr: String }
    struct GameItem: Identifiable { var id: String; var title: String; var sub: String; var cat: String; var mins: Int; var people: String; var diff: String; var uses: Int }
    struct Issue: Identifiable { var id: String { key + label.zh }; var key: String; var label: CheinCopy; var whereText: CheinCopy }
    struct Preset { var id: String; var name: String; var en: String; var style: Int; var palette: Int }

    struct DateEdit {
        var target = "start"
        var backTicket = false
        var year = 2026
        var month = 12
        var day = 0
        var pickedYear = 2026
        var pickedMonth = 12
        var hour = 9
        var minute = 0
    }

    enum Sheet: String, Identifiable {
        case detail, covers, mode, cast, role, look, chapter, node, games, loc, ticket, date, preview, story, image, read, menu, withdraw, hours, clubs, nextStop
        var id: String { rawValue }
    }

    enum Ask: Equatable {
        case lock, unlist, cancelPublish, clearDraft, saveEdit, realName
        case withdraw(String)
        case deleteChapter(String)
        case deleteNode(String, Int)
        case deleteRole(Int)
        case deleteTicket(Int)
        case missing(String)
    }

    static let face: [Color] = [CheinColor.warning, CheinColor.accent, CheinColor.success, CheinColor.destructive, CheinColor.sealInk, CheinColor.textSecondary]
    static let paletteColor: [Color] = [CheinColor.sealInk, CheinColor.warning, CheinColor.accent, CheinColor.textSecondary, CheinColor.destructive]
    static let styleNames: [CheinCopy] = [
        CheinCopy(zh: "星尘", en: "Stardust"),
        CheinCopy(zh: "纸本", en: "Paper"),
        CheinCopy(zh: "末世", en: "Aftermath"),
        CheinCopy(zh: "城市", en: "City")
    ]
    static let paletteNames: [(String, String)] = [("默认", "Default"), ("暖黄", "Warm yellow"), ("雾蓝", "Mist blue"), ("素白", "Plain white"), ("绯红", "Crimson")]
    static let presets: [Preset] = [
        Preset(id: "cat", name: "一猫三主", en: "One cat, three hosts", style: 0, palette: 0),
        Preset(id: "letter", name: "迟到情书", en: "A late love letter", style: 1, palette: 1),
        Preset(id: "seven", name: "七封信", en: "Seven letters", style: 1, palette: 2),
        Preset(id: "painting", name: "爷爷的画", en: "Grandfather's painting", style: 2, palette: 2),
        Preset(id: "strike", name: "旧物罢工", en: "The old things strike", style: 3, palette: 0),
        Preset(id: "starry", name: "星夜", en: "Starry night", style: 0, palette: 2),
        Preset(id: "xuan", name: "宣纸", en: "Rice paper", style: 1, palette: 3),
        Preset(id: "snow", name: "雪原", en: "Snowfield", style: 2, palette: 2),
        Preset(id: "dusk", name: "黄昏城", en: "Dusk city", style: 3, palette: 1)
    ]
    static let catOrder = ["city", "food", "coffee", "culture", "art", "photo", "family", "sport", "stage", "pet", "cloth", "other"]
    static let catName = ["city": "城市漫步", "food": "美食", "coffee": "咖啡", "culture": "文化", "art": "艺术", "photo": "摄影", "family": "亲子", "sport": "运动", "stage": "演出", "pet": "宠物", "cloth": "穿搭", "other": "其他"]
    static let catEn = ["city": "City walk", "food": "Food", "coffee": "Coffee", "culture": "Culture", "art": "Art", "photo": "Photography", "family": "Family", "sport": "Sports", "stage": "Shows", "pet": "Pets", "cloth": "Style", "other": "Other"]
    static let clubs = ["外滩夜行俱乐部", "苏州河摄影社", "寻味城市小队"]
    static let monthEn = [1: "Jan", 2: "Feb", 3: "Mar", 4: "Apr", 5: "May", 6: "Jun", 7: "Jul", 8: "Aug", 9: "Sep", 10: "Oct", 11: "Nov", 12: "Dec"]
    static let places: [Place] = [
        Place(name: "思南公馆", addr: "复兴中路 505 号"), Place(name: "周公馆", addr: "思南路 73 号"),
        Place(name: "上海音乐厅", addr: "延安东路 523 号"), Place(name: "大世界", addr: "西藏南路 1 号"),
        Place(name: "和平饭店", addr: "南京东路 20 号"), Place(name: "外滩信号塔", addr: "中山东二路 1 号"),
        Place(name: "武康大楼", addr: "淮海中路 1842 号"), Place(name: "永康路", addr: "永康路 1 号"),
        Place(name: "新天地", addr: "太仓路 181 号"), Place(name: "豫园", addr: "安仁街 218 号"),
        Place(name: "田子坊", addr: "泰康路 210 弄"), Place(name: "苏州河步道", addr: "光复路 1 号")
    ]
    static let games: [GameItem] = [
        GameItem(id: "g1", title: "细节观察", sub: "在建筑上找到指定细节并拍照", cat: "城市探索", mins: 20, people: "1-4 人", diff: "简单", uses: 1280),
        GameItem(id: "g2", title: "秘密问答", sub: "回答与地点有关的问题解锁下一站", cat: "解谜", mins: 15, people: "1-6 人", diff: "中等", uses: 960),
        GameItem(id: "g3", title: "暗号接头", sub: "向店员说出暗号，换取线索卡", cat: "互动", mins: 10, people: "2-6 人", diff: "简单", uses: 742),
        GameItem(id: "g4", title: "街头拼图", sub: "收集碎片，拼出完整的街区地图", cat: "解谜", mins: 30, people: "1-4 人", diff: "困难", uses: 503),
        GameItem(id: "g5", title: "拍照时刻", sub: "在指定机位复刻一张老照片", cat: "拍照", mins: 15, people: "1-8 人", diff: "简单", uses: 1650),
        GameItem(id: "g6", title: "盲品挑战", sub: "蒙眼品尝，猜出三种味道", cat: "美食", mins: 20, people: "2-6 人", diff: "中等", uses: 388),
        GameItem(id: "g7", title: "城市接力", sub: "小队分段接力完成路线", cat: "团队", mins: 40, people: "4-12 人", diff: "中等", uses: 214),
        GameItem(id: "g8", title: "分支剧情", sub: "每个选择通往不同的结局", cat: "剧情", mins: 35, people: "1-4 人", diff: "困难", uses: 177)
    ]

    static func parseDate(_ value: String) -> (y: Int, m: Int, d: Int, hh: Int, mm: Int)? {
        let bits = value.split(separator: " ")
        let date = bits.first?.split(separator: "-") ?? []
        guard date.count == 3, let y = Int(date[0]), let m = Int(date[1]), let d = Int(date[2]) else { return nil }
        var hh = 9
        var mm = 0
        if bits.count > 1 {
            let time = bits[1].split(separator: ":")
            if time.count == 2, let h = Int(time[0]), let minute = Int(time[1]) { hh = h; mm = minute }
        }
        return (y, m, d, hh, mm)
    }

    static let english: [String: String] = [
        "未命名主题": "Untitled theme", "主题描述会显示在这里": "The description shows up here",
        "城市线索路线": "City clue route",
        "沿着城市年轮，找到建筑细节与街区故事。4 小时 · 6 个节点，跟着线索走完整条路线。": "Follow the city's rings and find the details and the street stories. 4 hours · 6 stops, following the clues the whole way.",
        "钟楼在 1937 年停摆，年份藏在老城厢的门牌里。": "The bell tower stopped in 1937. The year is hidden in the old town's doorplates.",
        "第一章 · 门牌上的年份": "Chapter 1 · The year on the doorplate",
        "第二章 · 消失的钟楼": "Chapter 2 · The vanished bell tower",
        "第三章 · 年轮的终点": "Chapter 3 · End of the rings",
        "序章": "Prologue", "第一章": "Chapter 1",
        "老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。": "The doorplates of the old town hide the year each building went up. Find them and piece together the first clue.",
        "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。": "The bell tower stopped in 1937. Follow the streets the bells once reached and find what they left.",
        "最后一组数字指向外滩。把所有年份相加，就是答案。": "The last numbers point to the Bund. Add every year together. That sum is the answer.",
        "（这一章还没有开场白）": "(This chapter has no opening line yet)",
        "思南公馆": "Sinan Mansions", "复兴中路 505 号": "505 Fuxing Middle Road",
        "周公馆": "Zhou Residence", "思南路 73 号": "73 Sinan Road",
        "上海音乐厅": "Shanghai Concert Hall", "延安东路 523 号": "523 Yan'an East Road",
        "大世界": "Great World", "西藏南路 1 号": "1 Xizang South Road",
        "和平饭店": "Peace Hotel", "南京东路 20 号": "20 East Nanjing Road",
        "外滩信号塔": "The Bund Signal Tower", "中山东二路 1 号": "1 Zhongshan East 2nd Road",
        "武康大楼": "Wukang Building", "淮海中路 1842 号": "1842 Huaihai Middle Road",
        "永康路": "Yongkang Road", "永康路 1 号": "1 Yongkang Road",
        "新天地": "Xintiandi", "太仓路 181 号": "181 Taicang Road",
        "豫园": "Yu Garden", "安仁街 218 号": "218 Anren Street",
        "田子坊": "Tianzifang", "泰康路 210 弄": "Lane 210, Taikang Road",
        "苏州河步道": "Suzhou Creek promenade", "光复路 1 号": "1 Guangfu Road",
        "选择地点": "Choose a place", "添加地点": "Add a place", "选择玩法模板": "Choose a game",
        "细节观察": "Detail Watch", "在建筑上找到指定细节并拍照": "Find a detail on the building and photograph it",
        "秘密问答": "Secret Question", "回答与地点有关的问题解锁下一站": "Answer a question about the place to unlock the next stop",
        "暗号接头": "Code Drop", "向店员说出暗号，换取线索卡": "Tell the staff the code and get a clue card",
        "街头拼图": "Street Puzzle", "收集碎片，拼出完整的街区地图": "Collect pieces and assemble the block map",
        "拍照时刻": "Photo Moment", "在指定机位复刻一张老照片": "Recreate an old photo from a marked spot",
        "盲品挑战": "Blind Taste", "蒙眼品尝，猜出三种味道": "Taste blindfolded and name three flavors",
        "城市接力": "City Relay", "小队分段接力完成路线": "A team relays the route in legs",
        "分支剧情": "Branching Story", "每个选择通往不同的结局": "Each choice leads to a different ending",
        "城市探索": "City exploring", "解谜": "Puzzle", "互动": "Interactive", "拍照": "Photo", "美食": "Food", "团队": "Team", "剧情": "Story",
        "简单": "Easy", "中等": "Medium", "困难": "Hard",
        "1-4 人": "1–4 people", "1-6 人": "1–6 people", "2-6 人": "2–6 people", "1-8 人": "1–8 people", "4-12 人": "4–12 people",
        "记者": "Reporter", "来调查钟楼停摆的真相": "Here to find out why the bell tower stopped",
        "苏禾": "Suhe", "老周": "Lao Zhou", "未命名角色": "Untitled role", "还没有身份": "No identities yet",
        "主唱，三年前先走的人": "Lead singer, who left three years ago", "钟表铺老板": "Owner of the clock shop",
        "你走吧，别回头。": "Go. Don't look back.", "下次再一起唱吧。": "Let's sing together again.", "谢谢你今晚来了。": "Thank you for coming tonight.",
        "早鸟票": "Early bird", "标准票": "Standard", "亲子票": "Family ticket", "未命名票种": "Untitled ticket type",
        "建议穿着运动鞋，自备饮用水": "Wear walking shoes and bring water",
        "未上传": "Not uploaded", "老城厢钟声.mp3": "Old town bells.mp3", "钟楼的第十三声": "The bell tower's thirteenth chime",
        "添加": "Add", "未选择": "Not chosen", "往哪边走？": "Which way?", "钟声采样.m4a": "Bell sample.m4a",
        "音频片段": "Audio clip", "写一个问题": "Write a question", "未命名": "Untitled",
        "主题描述": "Theme description", "竖版封面": "Portrait cover", "主题类别": "Theme category",
        "外滩夜行俱乐部": "Bund Night Walk Club", "苏州河摄影社": "Suzhou Creek Photo Club", "寻味城市小队": "Flavor City Crew"
    ]
}

struct L18TopicEditorPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L18PopCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var shown = false

    var body: some View {
        content()
            .scaleEffect(shown ? 1 : 1.08)
            .opacity(shown ? 1 : 0)
            .animation(CheinMotion.pop, value: shown)
            .task { shown = true }
    }
}

struct L18PushCover<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @State private var shown = false

    var body: some View {
        content()
            .scaleEffect(shown ? 1 : 0.92)
            .opacity(shown ? 1 : 0)
            .animation(CheinMotion.push, value: shown)
            .task { shown = true }
    }
}

struct L18SwipeBack: ViewModifier {
    var onBack: () -> Void
    @State private var dx: CGFloat = 0
    @State private var tracking = false
    @State private var finishing = false

    func body(content: Content) -> some View {
        content
            .offset(x: dx)
            .simultaneousGesture(
                DragGesture(minimumDistance: 8).onChanged { value in
                    guard value.startLocation.x < 24 || tracking else { return }
                    tracking = true
                    let raw = value.translation.width
                    dx = raw < 0 ? raw / 3 : raw
                }.onEnded { value in
                    guard tracking else { return }
                    tracking = false
                    finishing = value.predictedEndTranslation.width > 180
                    dx = finishing ? 390 : 0
                    if finishing { onBack() }
                }
            )
            .animation(tracking ? nil : (finishing ? CheinMotion.swipeBackFinish : CheinMotion.swipeBackCancel), value: dx)
    }
}

struct L18MotionSheet<Front: View, Behind: View>: View {
    var pop: Bool
    var showsBehind: Bool
    var onDismiss: () -> Void
    @ViewBuilder var behind: () -> Behind
    @ViewBuilder var front: () -> Front
    @State private var drag: CGFloat = 0
    @State private var tracking = false
    @State private var shown = false
    @State private var closing = false

    var body: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            let fade = max(0, 1 - max(0, drag) / height)
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.5 * (shown ? fade : 0))
                    .ignoresSafeArea()
                    .onTapGesture { close(height) }
                if showsBehind {
                    behind()
                        .scaleEffect(0.92)
                        .offset(y: 8)
                        .opacity(0.8)
                        .allowsHitTesting(false)
                }
                VStack(spacing: 0) {
                    Capsule()
                        .fill(CheinColor.textTertiary)
                        .frame(width: 36, height: 5)
                        .padding(.top, 8)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                        .opacity(shown ? 1 : 0.6)
                        .animation(CheinMotion.glass, value: shown)
                        .accessibilityLabel(Text("调整高度"))
                    front()
                }
                .frame(maxWidth: .infinity, maxHeight: pop ? nil : .infinity, alignment: .top)
                .background(CheinColor.ground.ignoresSafeArea())
                .offset(y: shown ? drag : height)
                .simultaneousGesture(dragGesture(height))
            }
            .animation(tracking ? nil : (pop ? CheinMotion.pop : CheinMotion.sheet), value: drag)
            .animation(pop ? CheinMotion.pop : CheinMotion.sheet, value: shown)
            .animation(CheinMotion.sheet, value: showsBehind)
        }
        .task { shown = true }
        .task(id: closing) {
            guard closing else { return }
            try? await Task.sleep(nanoseconds: 320_000_000)
            onDismiss()
        }
    }

    private func dragGesture(_ height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6).onChanged { value in
            guard !closing else { return }
            if !tracking && value.startLocation.y >= 96 { return }
            tracking = true
            let raw = value.translation.height
            drag = raw < 0 ? raw / 3 : raw
        }.onEnded { value in
            guard tracking, !closing else {
                tracking = false
                return
            }
            tracking = false
            if value.predictedEndTranslation.height > height * 0.5 {
                close(height)
            } else {
                drag = 0
            }
        }
    }

    private func close(_ height: CGFloat) {
        guard !closing else { return }
        closing = true
        tracking = false
        drag = height
        shown = false
    }
}

#Preview("publish-topic") {
    TopicEditorScreen(mode: .publish, state: "normal")
}
