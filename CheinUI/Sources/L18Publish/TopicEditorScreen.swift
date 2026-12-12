import SwiftUI
import CheinDesign

enum TopicEditorMode { case publish, edit }

struct TopicEditorScreen: View {
    var mode: TopicEditorMode
    var state: String
    @Environment(\.cheinLang) private var lang
    @State private var live: String
    @State private var name: String
    @State private var desc: String
    @State private var cats: [String]
    @State private var plot: String
    @State private var playMode: Int
    @State private var castOn: Bool
    @State private var chapters: [Chapter]
    @State private var tickets: [Ticket]
    @State private var startDate: String
    @State private var endDate: String
    @State private var recruitDate: String
    @State private var merchantOpen: Bool
    @State private var clubInvite: Bool
    @State private var teamOn: Bool
    @State private var realName: String
    @State private var idNo: String
    @State private var locked: Bool
    @State private var storyIndex = 0
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var sheet: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var share: CheinCopy?
    @State private var undo: CheinCopy?
    @State private var undoToken = 0
    @State private var failWhy = false

    struct Chapter: Identifiable, Equatable {
        var id = UUID()
        var title: String
        var story: String
        var outro: String
        var opening: Bool
        var nodes: [Stop]
    }

    struct Stop: Identifiable, Equatable {
        var id = UUID()
        var name: String
        var place: String
        var game: String
    }

    struct Ticket: Identifiable, Equatable {
        var id = UUID()
        var name: String
        var price: Int
        var stock: Int
        var child: Bool
    }

    enum Sheet: String, Identifiable {
        case detail, mode, preview, chapter, more, node
        var id: String { rawValue }
    }

    enum Ask: Equatable {
        case lock, withdraw, unlist, cancelPublish, clearDraft, deleteChapter, saveEdit, missing
    }

    init(mode: TopicEditorMode, state: String) {
        self.mode = mode
        self.state = state
        _live = State(initialValue: state)
        if mode == .edit {
            _name = State(initialValue: "城市线索路线")
            _desc = State(initialValue: "沿着城市年轮，找到建筑细节与街区故事。4 小时 · 6 个节点，跟着线索走完整条路线。")
            _cats = State(initialValue: ["城市漫步", "文化"])
            _plot = State(initialValue: "钟楼在 1937 年停摆，年份藏在老城厢的门牌里。")
            _playMode = State(initialValue: 1)
            _castOn = State(initialValue: true)
            _chapters = State(initialValue: TopicEditorScreen.sampleChapters)
            _tickets = State(initialValue: [
                Ticket(name: "早鸟票", price: 29, stock: 30, child: false),
                Ticket(name: "标准票", price: 39, stock: 80, child: false)
            ])
            _startDate = State(initialValue: "2026-12-20 09:00")
            _endDate = State(initialValue: "2026-12-27 21:00")
            _recruitDate = State(initialValue: "2026-12-15")
            _merchantOpen = State(initialValue: true)
            _clubInvite = State(initialValue: true)
            _teamOn = State(initialValue: false)
            _realName = State(initialValue: "陈*远")
            _idNo = State(initialValue: "3101**********2817")
            _locked = State(initialValue: state == "published")
        } else {
            _name = State(initialValue: "")
            _desc = State(initialValue: "")
            _cats = State(initialValue: [])
            _plot = State(initialValue: "")
            _playMode = State(initialValue: 1)
            _castOn = State(initialValue: false)
            _chapters = State(initialValue: state == "step2" ? [Chapter(title: "第一章", story: "", outro: "", opening: false, nodes: [])] : [])
            _tickets = State(initialValue: [])
            _startDate = State(initialValue: "")
            _endDate = State(initialValue: "")
            _recruitDate = State(initialValue: "")
            _merchantOpen = State(initialValue: true)
            _clubInvite = State(initialValue: true)
            _teamOn = State(initialValue: false)
            _realName = State(initialValue: "")
            _idNo = State(initialValue: "")
            _locked = State(initialValue: false)
        }
    }

    private var pageTitle: CheinCopy {
        mode == .edit ? CheinCopy(zh: "编辑主题", en: "Edit theme") : CheinCopy(zh: "发布主题", en: "Publish theme")
    }

    private var detailMissing: Int {
        (desc.isEmpty ? 1 : 0) + (cats.isEmpty ? 1 : 0) + 0
    }

    var body: some View {
        ZStack {
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                nav
                switch live {
                case "loading": ScrollView { L18Skeleton(rows: 5) }
                case "signed-out":
                    block(pageTitle, CheinCopy(zh: "登录后创建主题", en: "Log in to create a theme"), CheinCopy(zh: "登录城瘾，创建你的城市路线主题", en: "Log in to Chein to create your city route theme"), L18Copy.login) {
                        opened = CheinLink.to("login")
                        report(CheinCopy(zh: "已打开登录", en: "Opened log in"))
                    }
                case "no-permission":
                    block(pageTitle, CheinCopy(zh: "当前请求无法读取主题", en: "This theme can't be read"), CheinCopy(zh: "这份主题不属于当前账号，或已被转交给其他主理人", en: "This theme isn't on this account, or it was handed to another host"), CheinCopy(zh: "返回我的项目", en: "Back to My projects")) {
                        opened = CheinLink.to("my-projects")
                        report(CheinCopy(zh: "已回到我的项目", en: "Back to my projects"))
                    }
                case "error":
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Label(copy: CheinCopy(zh: "这份主题加载失败", en: "Couldn't load this theme"), style: .title3, weight: .semibold)
                        L18Label(copy: CheinCopy(zh: "网络开小差了，内容没有丢失", en: "Network hiccup; your content isn’t lost"), style: .body, color: CheinColor.textSecondary)
                        CheinButton(CheinCopy(zh: "重新加载", en: "Reload").text(lang)) {
                            live = "normal"
                            report(CheinCopy(zh: "正在重新加载主题", en: "The theme is loading again"))
                        }
                    }
                    .padding(CheinSpace.side)
                    .frame(maxHeight: .infinity, alignment: .top)
                case "step2": story
                case "step3", "failed": ticketsPage
                default: createPage
                }
            }
            if let ask { dialog(ask) }
        }
        .overlay(alignment: .bottom) {
            VStack {
                if let undo {
                    HStack {
                        L18Label(copy: undo, style: .footnote, weight: .semibold)
                        Spacer(minLength: CheinSpace.side)
                        Button {
                            chapters = TopicEditorScreen.sampleChapters
                            self.undo = nil
                            report(CheinCopy(zh: "已撤销", en: "Revoked"))
                        } label: {
                            L18Label(copy: CheinCopy(zh: "撤销", en: "Undo"), style: .footnote, weight: .semibold)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .background(CheinColor.surface, in: Capsule())
                    .padding(.horizontal, CheinSpace.side)
                }
                if let toast { L18Toast(copy: toast) }
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .sheet(item: $sheet) { sheetBody($0) }
        .sheet(item: $share) { L18ShareSheet(message: $0) }
        .task(id: undoToken) {
            guard undo != nil else { return }
            let nanos = UInt64(CheinUndo.window * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanos)
            undo = nil
        }
        .accessibilityIdentifier(opened ?? (mode == .edit ? "project-edit" : "publish-topic"))
    }

    private var nav: some View {
        HStack {
            CheinBackButton { report(CheinCopy(zh: "已返回", en: "Went back")) }
            Spacer(minLength: CheinSpace.side)
            if live == "step2" {
                L18Label(copy: CheinCopy(zh: "故事流", en: "Story flow"), style: .body, weight: .semibold)
            }
            Spacer(minLength: CheinSpace.side)
            if !["signed-out", "no-permission", "loading", "error"].contains(live) {
                L18IconButton(system: "eye", label: CheinCopy(zh: "预览", en: "Preview")) { sheet = .preview }
                L18IconButton(system: "ellipsis", label: L18Copy.more) { sheet = .more }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private var createPage: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    banners
                    L18Multiline(title: CheinCopy(zh: "未命名主题", en: "Untitled theme"), text: $name)
                        .padding(.horizontal, CheinSpace.side)
                    Button { sheet = .detail } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: "主题详情", en: "Theme details"), style: .body, weight: .semibold)
                                L18Label(copy: detailMissing == 0 && !desc.isEmpty ? CheinCopy(zh: "已填完", en: "All filled in") : CheinCopy(zh: "还有 \(max(detailMissing, desc.isEmpty ? 1 : 0)) 项未填", en: "\(max(detailMissing, desc.isEmpty ? 1 : 0)) items to fill in"), style: .footnote, color: CheinColor.warning)
                            }
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                        .padding(.horizontal, CheinSpace.side)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                    HStack(spacing: CheinSpace.cardGap) {
                        modeCard
                        Button { live = "step3" } label: {
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: "票务", en: "Tickets"), style: .caption, color: CheinColor.textTertiary)
                                L18Label(copy: CheinCopy(zh: "票务设置", en: "Ticketing settings"), style: .body, weight: .semibold)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                            .padding(CheinSpace.side)
                            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    if playMode == 1 {
                        HStack {
                            VStack(alignment: .leading) {
                                L18Label(copy: CheinCopy(zh: "角色", en: "Role"), style: .body, weight: .semibold)
                                L18Label(copy: CheinCopy(zh: castOn ? "2 位" : "2 位 · 已隐藏", en: castOn ? "2 characters" : "2 characters · hidden"), style: .footnote, color: CheinColor.textSecondary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            Toggle("", isOn: $castOn).labelsHidden().tint(CheinColor.success)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinSpace.rowHeight)
                        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                        .padding(.horizontal, CheinSpace.side)
                        .cheinHaptic(.selection, trigger: castOn)
                    }
                    L18SectionTitle(copy: CheinCopy(zh: "章节", en: "Chapters"), trailing: chapters.isEmpty ? nil : CheinCopy(zh: "\(chapters.count) 章", en: "\(chapters.count) chapters"))
                    if chapters.isEmpty {
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L18Label(copy: CheinCopy(zh: "还没有章节", en: "No chapters yet"), style: .body, weight: .semibold)
                            CheinButton(CheinCopy(zh: "创建章节", en: "Create chapter").text(lang)) { sheet = .chapter }
                        }
                        .padding(CheinSpace.side)
                    } else {
                        ForEach(chapters) { chapter in
                            chapterCard(chapter)
                        }
                        HStack(spacing: CheinSpace.cardGap) {
                            Button { sheet = .chapter } label: {
                                L18Label(copy: CheinCopy(zh: "添加章节", en: "Add chapter"), style: .footnote, weight: .semibold)
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                            if playMode == 1 {
                                Button {
                                    report(CheinCopy(zh: "已添加序章", en: "Prologue added"))
                                } label: {
                                    L18Label(copy: CheinCopy(zh: "添加序章", en: "Add prologue"), style: .footnote, weight: .semibold)
                                        .frame(minHeight: CheinHit.minimum)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            if !["review", "published", "off-shelf", "submitting"].contains(live) {
                bottomBar
            }
        }
    }

    @ViewBuilder
    private var banners: some View {
        if locked && ["normal", "published"].contains(live) && mode == .edit && live != "published" {
            lockBanner
        }
        if mode == .edit && ["normal", "step3"].contains(live) && !locked {
            L18Banner(title: CheinCopy(zh: "正在编辑已发布的「\(name)」", en: "Editing the published “\(name)”"), message: CheinCopy(zh: "保存修改后需重新审核", en: "Changes must be reviewed again after saving"), tone: .info)
        }
        if live == "draft" {
            L18Banner(title: CheinCopy(zh: "草稿已保存到云端，不发布、不送审", en: "Draft saved to the cloud. It is not published or sent for review"), tone: .info)
        }
        if live == "published" {
            L18Banner(title: CheinCopy(zh: "已上架 · 正在售票", en: "Listed · Tickets on sale"), message: CheinCopy(zh: "主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。其余文案与图片的修改可以正常保存。", en: "Approved and on sale. Dates, chapter structure, ticket types and prices stay locked. Copy and pictures can still be saved."), tone: .ok)
        }
        if live == "off-shelf" {
            L18Banner(title: CheinCopy(zh: "已下架", en: "Unlisted"), message: CheinCopy(zh: "玩家已无法购买；已售出的票需要先处理退款。修改后可重新提交上架。", en: "Players can no longer buy it. Tickets already sold need a refund first."), tone: .bad)
            CheinButton(CheinCopy(zh: "重新上架", en: "Relist").text(lang)) {
                live = "review"
                report(CheinCopy(zh: "已重新提交上架", en: "Relisted for review"))
            }
            .padding(.horizontal, CheinSpace.side)
            CheinButton(CheinCopy(zh: "处理退款", en: "Process refund").text(lang), kind: .secondary) {
                opened = CheinLink.to("refund")
                report(CheinCopy(zh: "已打开退款", en: "Opened refunds"))
            }
            .padding(.horizontal, CheinSpace.side)
        }
        if live == "review" {
            L18Banner(title: CheinCopy(zh: "已提交审核", en: "Submitted for review"), message: CheinCopy(zh: "主题与引用的玩法将一起审核。审核通过后会出现在你的项目里。", en: "The theme and its games are reviewed together. Once approved, it shows up in your projects."), tone: .wait)
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(CheinCopy(zh: "撤回", en: "Withdraw").text(lang), kind: .secondary) {
                    ask = L18Ask(title: CheinCopy(zh: "撤回这次提交？", en: "Withdraw this submission?"), message: CheinCopy(zh: "撤回后主题回到草稿，可以修改后重新提交。", en: "After withdrawing, the theme returns to draft. Edit it and resubmit."), confirm: CheinCopy(zh: "撤回", en: "Withdraw"), cancel: L18Copy.cancel, danger: true, action: .withdraw)
                }
                CheinButton(L18Copy.projects.text(lang)) {
                    opened = CheinLink.to("my-projects")
                    report(CheinCopy(zh: "已打开我的项目", en: "Opened my projects"))
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
        if live == "rejected" {
            L18Banner(title: CheinCopy(zh: "审核未通过", en: "Not approved"), message: CheinCopy(zh: "封面图包含第三方商标，请替换后重新提交", en: "The cover image contains a third-party trademark. Please replace it and resubmit"), tone: .bad)
        }
        if live == "submitting" {
            L18Banner(title: mode == .edit ? CheinCopy(zh: "保存中...", en: "Saving...") : CheinCopy(zh: "发布中...", en: "Publishing..."), message: CheinCopy(zh: "正在做内容安全检查", en: "Running the content safety check"), tone: .info)
        }
    }

    private var lockBanner: some View {
        L18Banner(title: CheinCopy(zh: "已过审开卖：日期、章节节点结构、票种与价格已锁定", en: "Approved and on sale: dates, chapter and node structure, ticket types and prices are locked"), tone: .wait)
    }

    private var modeCard: some View {
        Button {
            if locked { askLock() } else { sheet = .mode }
        } label: {
            VStack(alignment: .leading) {
                L18Label(copy: CheinCopy(zh: "模式", en: "Mode"), style: .caption, color: CheinColor.textTertiary)
                L18Label(copy: playMode == 2 ? CheinCopy(zh: "自由探索", en: "Free Explore") : CheinCopy(zh: "城市定向", en: "City Orienteering"), style: .body, weight: .semibold)
                L18Label(copy: CheinCopy(zh: "切换", en: "Switch"), style: .caption, color: CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
    }

    private func chapterCard(_ chapter: Chapter) -> some View {
        L18Card {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: CheinCopy(zh: chapter.title, en: chapter.title), style: .body, weight: .semibold)
                    .padding(.horizontal, CheinSpace.side)
                if chapter.nodes.isEmpty {
                    L18Label(copy: CheinCopy(zh: "还没有节点", en: "No nodes yet"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                }
                ForEach(chapter.nodes) { node in
                    HStack {
                        L18Label(copy: CheinCopy(zh: node.name, en: node.name), style: .body, weight: .semibold)
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: CheinCopy(zh: node.game, en: node.game), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                }
                if playMode == 1 {
                    CheinButton(CheinCopy(zh: "编辑故事流", en: "Edit story flow").text(lang)) {
                        storyIndex = chapters.firstIndex { $0.id == chapter.id } ?? 0
                        live = "step2"
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                CheinButton(CheinCopy(zh: "创建节点", en: "Create node").text(lang), kind: .secondary) {
                    if locked { askLock(); return }
                    sheet = .node
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .contextMenu {
            Button(role: .destructive) {
                ask = L18Ask(
                    title: CheinCopy(zh: "确认删除章节", en: "Confirm delete chapter"),
                    message: CheinCopy(zh: "「\(chapter.title)」及其 \(chapter.nodes.count) 个节点会被删除。删除后 5 秒内可以撤销。", en: "“\(chapter.title)” and its \(chapter.nodes.count) stops will be deleted. You can undo for a few seconds."),
                    confirm: L18Copy.delete,
                    cancel: L18Copy.cancel,
                    danger: true,
                    action: .deleteChapter
                )
            } label: {
                Text(L18Copy.delete.text(lang))
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: CheinSpace.cardGap) {
            L18IconButton(system: "list.bullet", label: CheinCopy(zh: "内容", en: "Content")) {
                report(CheinCopy(zh: "已切到内容", en: "Showing the draft"))
            }
            L18IconButton(system: "map", label: CheinCopy(zh: "地图模式", en: "Map mode")) {
                opened = CheinLink.to("publish-map")
                report(CheinCopy(zh: "已打开地图模式", en: "Opened map mode"))
            }
            if mode == .edit {
                CheinButton(CheinCopy(zh: "保存修改", en: "Save changes").text(lang), kind: .secondary) {
                    ask = L18Ask(title: CheinCopy(zh: "保存修改后需重新审核", en: "Changes must be reviewed again after saving"), message: CheinCopy(zh: "主题与引用的玩法将一起审核。审核通过前，玩家看到的仍是上一版。", en: "The theme and its referenced games are reviewed together. Until approved, players still see the previous version."), confirm: CheinCopy(zh: "提交审核", en: "Submit for review"), cancel: L18Copy.cancel, danger: false, action: .saveEdit)
                }
            } else {
                CheinButton(CheinCopy(zh: "保存草稿", en: "Save draft").text(lang), kind: .secondary) {
                    live = "draft"
                    report(CheinCopy(zh: "已保存草稿", en: "Draft saved"))
                }
            }
            CheinButton(CheinCopy(zh: "下一步", en: "Next").text(lang)) { live = "step3" }
        }
        .padding(CheinSpace.side)
    }

    private var story: some View {
        let chapter = chapters.indices.contains(storyIndex) ? chapters[storyIndex] : Chapter(title: "第一章", story: "", outro: "", opening: false, nodes: [])
        return VStack(spacing: 0) {
            L18SheetHeader(title: CheinCopy(zh: chapter.title, en: chapter.title), complete: true, missing: L18Copy.gotIt, onClose: { live = "normal" }, onConfirm: { live = "normal" })
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L18Label(copy: CheinCopy(zh: "草稿 · 已存本机", en: "Draft · Saved on this device"), style: .footnote, color: CheinColor.textSecondary)
                    HStack(spacing: CheinSpace.cardGap) {
                        ForEach([
                            CheinCopy(zh: "段落", en: "Paragraph"),
                            CheinCopy(zh: "图片", en: "Image"),
                            CheinCopy(zh: "音频", en: "Audio"),
                            CheinCopy(zh: "玩法", en: "Games"),
                            CheinCopy(zh: "分支", en: "Branch"),
                            CheinCopy(zh: "分割线", en: "Divider")
                        ], id: \.zh) { item in
                            Button {
                                report(CheinCopy(zh: "已添加\(item.zh)", en: "Added \(item.en)"))
                            } label: {
                                L18Label(copy: item, style: .caption, weight: .semibold)
                                    .frame(minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    L18Multiline(title: CheinCopy(zh: "开场白：玩家进入本章先看到的话", en: "Opening line: what players see first when entering this chapter"), text: storyBinding(\.story))
                    L18Label(copy: CheinCopy(zh: "开始撰写…", en: "Start writing…"), style: .body, color: CheinColor.textTertiary)
                    L18Multiline(title: CheinCopy(zh: "结语：本章完成时弹窗里的话", en: "Epilogue: the words in the popup when the chapter completes"), text: storyBinding(\.outro))
                    L18Label(copy: CheinCopy(zh: "长按图片、音频、玩法、分支或分割线可拖动排序，拖到底部删除", en: "Long-press images, audio, games, branches or dividers to reorder; drag to bottom to delete"), style: .footnote, color: CheinColor.textTertiary)
                    CheinButton(CheinCopy(zh: "在文末继续写", en: "Keep writing at the end").text(lang), kind: .secondary) {
                        report(CheinCopy(zh: "可以在文末继续写", en: "You can keep writing at the end"))
                    }
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private func storyBinding(_ keyPath: WritableKeyPath<Chapter, String>) -> Binding<String> {
        Binding {
            chapters.indices.contains(storyIndex) ? chapters[storyIndex][keyPath: keyPath] : ""
        } set: { newValue in
            guard chapters.indices.contains(storyIndex) else { return }
            chapters[storyIndex][keyPath: keyPath] = newValue
        }
    }

    private var ticketsPage: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    Group {
                    if live == "failed" {
                        L18Banner(title: CheinCopy(zh: "这次还没有保存", en: "Not saved yet"), message: CheinCopy(zh: "网络开小差了，发布没有完成。", en: "The network hiccuped and publishing didn't finish."), tone: .bad)
                        Button { failWhy.toggle() } label: {
                            L18Label(copy: CheinCopy(zh: "为什么会这样", en: "Why this happened"), style: .footnote, weight: .semibold)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, CheinSpace.side)
                        if failWhy {
                            L18Label(copy: CheinCopy(zh: "草稿已存本机，可稍后重试", en: "Draft saved on this device; try again later"), style: .footnote, color: CheinColor.textSecondary)
                                .padding(.horizontal, CheinSpace.side)
                        }
                        CheinButton(L18Copy.retry.text(lang)) {
                            live = "submitting"
                            report(CheinCopy(zh: "正在重新发布", en: "Publishing again"))
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    L18Label(copy: CheinCopy(zh: "票务设置", en: "Ticketing settings"), style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: CheinCopy(zh: "档期", en: "Schedule"))
                    L18Card {
                        dateRow(CheinCopy(zh: "开始日期", en: "Start date"), startDate)
                        dateRow(CheinCopy(zh: "结束日期", en: "End date"), endDate)
                        if merchantOpen { dateRow(CheinCopy(zh: "招商截止日期", en: "Recruitment deadline"), recruitDate) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: CheinCopy(zh: "商家招商", en: "Merchant recruitment"))
                    L18Card {
                        L18ToggleRow(title: CheinCopy(zh: "开放给商家承接", en: "Open to merchants"), isOn: $merchantOpen)
                        Button {
                            opened = CheinLink.to("topic-merchant-info")
                            report(CheinCopy(zh: "已打开商家承接说明", en: "Opened merchant hosting"))
                        } label: {
                            L18Label(copy: CheinCopy(zh: "开放招商需要俱乐部主理人身份，发布时会再核一次", en: "Opening to merchants requires club manager status, which is checked again when you publish"), style: .footnote, color: CheinColor.textSecondary)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: CheinCopy(zh: "俱乐部承接", en: "Club takeover"))
                    L18Card { L18ToggleRow(title: CheinCopy(zh: "邀请俱乐部带队", en: "Invite a club to lead"), isOn: $clubInvite) }
                        .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: CheinCopy(zh: "玩家组队", en: "Player teams"))
                    L18Card { L18ToggleRow(title: CheinCopy(zh: "支持组队", en: "Team play supported"), isOn: $teamOn) }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    L18SectionTitle(copy: CheinCopy(zh: "票务", en: "Tickets"))
                    if tickets.isEmpty {
                        L18Label(copy: CheinCopy(zh: "至少添加一个票种", en: "Add at least one ticket type"), style: .footnote, color: CheinColor.warning)
                            .padding(.horizontal, CheinSpace.side)
                    }
                    ForEach(tickets) { ticket in
                        L18Card {
                            HStack {
                                VStack(alignment: .leading) {
                                    L18Label(copy: CheinCopy(zh: ticket.name, en: ticket.name), style: .body, weight: .semibold)
                                    L18Label(copy: CheinCopy(zh: "¥\(ticket.price) · \(ticket.stock) 张", en: "¥\(ticket.price) · \(ticket.stock) tickets"), style: .footnote, color: CheinColor.textSecondary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                L18Label(copy: CheinCopy(zh: "编辑", en: "Edit"), style: .footnote, weight: .semibold)
                            }
                            .padding(.horizontal, CheinSpace.side)
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    CheinButton(CheinCopy(zh: tickets.isEmpty ? "添加票种" : "添加新票种", en: tickets.isEmpty ? "Add ticket type" : "Add new ticket type").text(lang)) {
                        if locked { askLock(); return }
                        tickets.append(Ticket(name: "新票种", price: 39, stock: 20, child: false))
                        report(CheinCopy(zh: "已添加票种", en: "Ticket type added"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    CheinButton(CheinCopy(zh: "亲子票（1 大 1 小）", en: "Family ticket (1 adult, 1 child)").text(lang), kind: .secondary) {
                        if locked { askLock(); return }
                        tickets.append(Ticket(name: "亲子票", price: 59, stock: 10, child: true))
                        report(CheinCopy(zh: "已添加亲子票", en: "Family ticket added"))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    L18SectionTitle(copy: CheinCopy(zh: "发布者实名", en: "Publisher's real name"))
                    L18Multiline(title: CheinCopy(zh: "真实姓名，与身份证一致", en: "Real name, matching your ID"), text: $realName)
                        .padding(.horizontal, CheinSpace.side)
                    L18Multiline(title: CheinCopy(zh: "身份证号，18 位", en: "18-digit ID number"), text: $idNo)
                        .padding(.horizontal, CheinSpace.side)
                    Button {
                        report(CheinCopy(zh: "已为你接入客服", en: "Connected you to support"))
                    } label: {
                        L18Label(copy: CheinCopy(zh: "修改实名请联系客服", en: "To change your real name, contact support"), style: .footnote, weight: .semibold)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, CheinSpace.side)
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            HStack(spacing: CheinSpace.cardGap) {
                CheinButton(CheinCopy(zh: "回到创作", en: "Back to the draft").text(lang), kind: .secondary) { live = "normal" }
                CheinButton(CheinCopy(zh: "预览", en: "Preview").text(lang)) { sheet = .preview }
            }
            .padding(CheinSpace.side)
        }
    }

    private func dateRow(_ title: CheinCopy, _ value: String) -> some View {
        Button {
            if locked { askLock() } else { report(CheinCopy(zh: "已打开日期", en: "Opened the date picker")) }
        } label: {
            HStack {
                L18Label(copy: title, style: .body)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: CheinCopy(zh: value.isEmpty ? "未设置" : value, en: value.isEmpty ? "Not set" : value), style: .footnote, color: CheinColor.textSecondary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func sheetBody(_ kind: Sheet) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch kind {
                case .detail:
                    L18SheetHeader(title: CheinCopy(zh: "主题详情", en: "Theme details"), complete: !name.isEmpty && !desc.isEmpty, missing: CheinCopy(zh: "还差主题名称和描述", en: "The theme still needs a name and a description"), onClose: { sheet = nil }, onConfirm: { sheet = nil })
                    L18Multiline(title: CheinCopy(zh: "主题名称", en: "Theme name"), text: $name).padding(.horizontal, CheinSpace.side)
                    L18Multiline(title: CheinCopy(zh: "主题描述", en: "Theme description"), text: $desc).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "\(desc.count)/200", en: "\(desc.count)/200"), style: .caption, color: CheinColor.textTertiary).padding(.horizontal, CheinSpace.side)
                    L18Multiline(title: CheinCopy(zh: "剧情详情", en: "Story details"), text: $plot).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "主题类别", en: "Theme category"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinSpace.cardGap) {
                            ForEach(Self.topicCats, id: \.zh) { cat in
                                CheinChip(cat.text(lang), isOn: cats.contains(cat.zh)) {
                                    if cats.contains(cat.zh) { cats.removeAll { $0 == cat.zh } } else { cats.append(cat.zh) }
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .cheinHaptic(.selection, trigger: cats)
                    L18Label(copy: CheinCopy(zh: "竖版封面 · 上传 3:4", en: "Portrait cover · upload 3:4"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "横版封面 · 上传 16:9", en: "Landscape cover · upload 16:9"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                case .mode:
                    L18SheetHeader(title: CheinCopy(zh: "主题模式", en: "Theme mode"), onClose: { sheet = nil })
                    L18Label(copy: CheinCopy(zh: "这个主题怎么玩？", en: "How do you play this theme?"), style: .title3, weight: .bold, align: .center)
                        .frame(maxWidth: .infinity)
                    modeOption(1, CheinCopy(zh: "城市定向", en: "City Orienteering"), CheinCopy(zh: "按章节剧情一站站推进，适合重剧本路线", en: "Advances chapter by chapter, story stop by stop. Great for story-heavy routes"))
                    modeOption(2, CheinCopy(zh: "自由探索", en: "Free Explore"), CheinCopy(zh: "先摆点，玩家自由决定顺序，商家可承接", en: "Place the spots first; players choose the order and merchants can take them on"))
                    CheinButton(CheinCopy(zh: "使用此模式", en: "Use this mode").text(lang)) {
                        sheet = nil
                        report(playMode == 2 ? CheinCopy(zh: "已切换为自由探索", en: "Switched to Free Explore") : CheinCopy(zh: "已切换为城市定向", en: "Switched to City Orienteering"))
                    }
                    .padding(CheinSpace.side)
                case .preview:
                    preview
                case .chapter:
                    L18SheetHeader(title: CheinCopy(zh: "添加章节", en: "Add chapter"), complete: true, missing: L18Copy.gotIt, onClose: { sheet = nil }, onConfirm: {
                        chapters.append(Chapter(title: "新章节", story: "", outro: "", opening: false, nodes: []))
                        sheet = nil
                        report(CheinCopy(zh: "已添加章节", en: "Chapter added"))
                    })
                    L18Label(copy: CheinCopy(zh: "章节名称", en: "Chapter name"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "完成要求 · 全部完成", en: "Finish rule · complete all stops"), style: .body).padding(.horizontal, CheinSpace.side)
                case .node:
                    L18SheetHeader(title: CheinCopy(zh: "新建节点", en: "New stop"), complete: false, missing: CheinCopy(zh: "先给节点起个名字并选地点", en: "Name the stop and pick a place"), onClose: { sheet = nil }, onConfirm: { sheet = nil })
                    L18Label(copy: CheinCopy(zh: "名称", en: "Name"), style: .footnote, color: CheinColor.textSecondary).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "地点 · 选择地点", en: "Place · choose a place"), style: .body).padding(.horizontal, CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "玩法 · 选择玩法模板", en: "Game · choose a template"), style: .body).padding(.horizontal, CheinSpace.side)
                case .more:
                    more
                }
            }
        }
        .background(CheinColor.ground.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(CheinColor.ground)
    }

    private func modeOption(_ value: Int, _ title: CheinCopy, _ sub: CheinCopy) -> some View {
        Button { playMode = value } label: {
            HStack {
                VStack(alignment: .leading) {
                    L18Label(copy: title, style: .body, weight: .semibold)
                    L18Label(copy: sub, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinSpace.side)
                if playMode == value { Image(systemName: "checkmark").font(.chein(.body, weight: .bold)) }
            }
            .frame(minHeight: CheinSpace.rowHeight)
            .padding(.horizontal, CheinSpace.side)
        }
        .buttonStyle(.plain)
        .foregroundStyle(CheinColor.textPrimary)
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18SheetHeader(title: CheinCopy(zh: "玩家看到的样子", en: "What players see"), onClose: { sheet = nil })
            L18Label(copy: CheinCopy(zh: name.isEmpty ? "未命名主题" : name, en: name.isEmpty ? "Untitled theme" : name), style: .title2, weight: .bold)
                .padding(.horizontal, CheinSpace.side)
            L18Label(copy: playMode == 2 ? CheinCopy(zh: "自由探索", en: "Free Explore") : CheinCopy(zh: "城市定向", en: "City Orienteering"), style: .footnote, color: CheinColor.textSecondary)
                .padding(.horizontal, CheinSpace.side)
            let issues = publishIssues
            if !issues.isEmpty {
                ForEach(issues, id: \.zh) { issue in
                    L18Label(copy: issue, style: .footnote, color: CheinColor.warning).padding(.horizontal, CheinSpace.side)
                }
            }
            L18GateButton(
                title: mode == .edit ? CheinCopy(zh: "保存修改", en: "Save changes") : CheinCopy(zh: "发布", en: "Publish"),
                ready: issues.isEmpty,
                missing: issues.first ?? CheinCopy(zh: "还有项目没填", en: "Something is still empty"),
                action: {
                    sheet = nil
                    live = "submitting"
                    report(mode == .edit ? CheinCopy(zh: "修改已提交审核", en: "Changes submitted for review") : CheinCopy(zh: "已提交审核", en: "Submitted for review"))
                },
                onMissing: { missing in
                    ask = L18Ask(title: CheinCopy(zh: "还有 \(issues.count) 项未填", en: "\(issues.count) items not filled in"), message: CheinCopy(zh: "\(missing.zh)。填完后才能发布。", en: "\(missing.en) You can publish once everything is filled in."), confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .missing)
                }
            )
            .padding(CheinSpace.side)
            CheinButton(CheinCopy(zh: "立即报名", en: "Sign up now").text(lang)) {
                report(CheinCopy(zh: "预览中，玩家在这里报名购票", en: "Preview mode. Players sign up and buy tickets here"))
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private var publishIssues: [CheinCopy] {
        var list: [CheinCopy] = []
        if name.trimmingCharacters(in: .whitespaces).isEmpty { list.append(CheinCopy(zh: "主题名称", en: "Theme name")) }
        if desc.isEmpty { list.append(CheinCopy(zh: "主题描述", en: "Theme description")) }
        if cats.isEmpty { list.append(CheinCopy(zh: "主题类别", en: "Theme category")) }
        if chapters.isEmpty { list.append(CheinCopy(zh: "至少创建一个章节", en: "Create at least one chapter")) }
        if startDate.isEmpty { list.append(CheinCopy(zh: "开始日期", en: "Start date")) }
        if endDate.isEmpty { list.append(CheinCopy(zh: "结束日期", en: "End date")) }
        if tickets.isEmpty { list.append(CheinCopy(zh: "至少添加一个票种", en: "Add at least one ticket type")) }
        if realName.isEmpty || idNo.isEmpty { list.append(CheinCopy(zh: "发布者实名", en: "Publisher's real name")) }
        return list
    }

    private var more: some View {
        let items: [L18MenuItem] = mode == .edit
            ? [
                L18MenuItem(id: "preview", title: CheinCopy(zh: "预览玩家视角", en: "Preview the player view")),
                L18MenuItem(id: "share", title: L18Copy.share),
                L18MenuItem(id: "detail", title: CheinCopy(zh: "查看项目详情", en: "View project")),
                L18MenuItem(id: "cancel", title: CheinCopy(zh: "取消发布", en: "Unpublish"), destructive: true),
                L18MenuItem(id: "off", title: CheinCopy(zh: "下架", en: "Unpublish"), destructive: true)
            ]
            : [
                L18MenuItem(id: "preview", title: CheinCopy(zh: "预览", en: "Preview")),
                L18MenuItem(id: "draft", title: CheinCopy(zh: "保存草稿", en: "Save draft")),
                L18MenuItem(id: "template", title: CheinCopy(zh: "从模板开始", en: "Start from a template")),
                L18MenuItem(id: "clear", title: CheinCopy(zh: "清空本地草稿", en: "Clear local drafts"), destructive: true)
            ]
        return L18MenuSheet(title: CheinCopy(zh: name.isEmpty ? "未命名主题" : name, en: name.isEmpty ? "Untitled theme" : name), items: items) { item in
            switch item.id {
            case "preview": sheet = .preview
            case "share": share = CheinCopy(zh: name.isEmpty ? "未命名主题" : name, en: name.isEmpty ? "Untitled theme" : name)
            case "detail":
                opened = CheinLink.to("project-detail")
                report(CheinCopy(zh: "已打开项目详情", en: "Opened the project"))
            case "draft":
                live = "draft"
                report(CheinCopy(zh: "已保存草稿", en: "Draft saved"))
            case "template":
                opened = CheinLink.to("template")
                report(CheinCopy(zh: "已打开模板库", en: "Opened the template library"))
            case "cancel":
                ask = L18Ask(title: CheinCopy(zh: "取消发布？", en: "Unpublish?"), message: CheinCopy(zh: "主题会撤回为草稿，已提交的审核一并撤回。", en: "The theme reverts to a draft and any submitted review is withdrawn."), confirm: CheinCopy(zh: "取消发布", en: "Unpublish"), cancel: CheinCopy(zh: "再想想", en: "Not now"), danger: true, action: .cancelPublish)
            case "off":
                ask = L18Ask(title: CheinCopy(zh: "确认下架？", en: "Unlist this?"), message: CheinCopy(zh: "下架后玩家将无法购买，已售出的票需要先处理退款。", en: "Once unpublished, players can't buy it. Tickets already sold must be refunded first."), confirm: CheinCopy(zh: "下架", en: "Unpublish"), cancel: L18Copy.cancel, danger: true, action: .unlist)
            default:
                ask = L18Ask(title: CheinCopy(zh: "清空本地草稿？", en: "Clear the local draft?"), message: CheinCopy(zh: "本机保存的内容会被清空，云端草稿不受影响。", en: "What's saved on this device will be cleared. The cloud draft stays."), confirm: CheinCopy(zh: "清空", en: "Clear"), cancel: L18Copy.cancel, danger: true, action: .clearDraft)
            }
        }
    }

    private func dialog(_ box: L18Ask<Ask>) -> some View {
        ZStack {
            CheinColor.ground.opacity(0.72).ignoresSafeArea()
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                switch box.action {
                case .withdraw:
                    live = mode == .edit ? "normal" : "draft"
                    report(CheinCopy(zh: "已撤回，回到草稿", en: "Withdrawn. It's a draft again"))
                case .unlist:
                    live = "off-shelf"
                    locked = false
                    report(CheinCopy(zh: "已下架", en: "Unlisted"))
                case .cancelPublish:
                    live = "draft"
                    report(CheinCopy(zh: "已取消发布", en: "Unpublished"))
                case .clearDraft:
                    if mode == .publish {
                        name = ""
                        desc = ""
                        chapters = []
                        tickets = []
                    }
                    report(CheinCopy(zh: "已清空本地草稿", en: "Local drafts cleared"))
                case .deleteChapter:
                    if let last = chapters.last {
                        chapters.removeAll { $0.id == last.id }
                        undo = CheinCopy(zh: "已删除章节", en: "Chapter deleted")
                        undoToken += 1
                    }
                case .saveEdit:
                    live = "submitting"
                    report(CheinCopy(zh: "修改已提交审核", en: "Changes submitted for review"))
                case .lock, .missing:
                    break
                }
                ask = nil
            }, onCancel: { ask = nil })
        }
    }

    private func askLock() {
        ask = L18Ask(
            title: CheinCopy(zh: "这些改动存不下来", en: "These changes can't be saved"),
            message: CheinCopy(zh: "主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。要改这些只能先下架 → 退款 → 重发。其余文案与图片的修改可以正常保存。", en: "This theme is approved and on sale, so the dates, chapter structure, ticket types and prices stay locked. To change them, unlist, refund, then publish again. Copy and pictures can still be saved."),
            confirm: L18Copy.gotIt,
            cancel: nil,
            danger: false,
            action: .lock
        )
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

    private func report(_ copy: CheinCopy) { toast = copy }

    static let topicCats: [CheinCopy] = [
        CheinCopy(zh: "城市漫步", en: "City walk"),
        CheinCopy(zh: "美食", en: "Food"),
        CheinCopy(zh: "咖啡", en: "Coffee"),
        CheinCopy(zh: "文化", en: "Culture"),
        CheinCopy(zh: "艺术", en: "Art"),
        CheinCopy(zh: "摄影", en: "Photography"),
        CheinCopy(zh: "亲子", en: "Family"),
        CheinCopy(zh: "运动", en: "Sports"),
        CheinCopy(zh: "演出", en: "Shows"),
        CheinCopy(zh: "宠物", en: "Pets"),
        CheinCopy(zh: "穿搭", en: "Style"),
        CheinCopy(zh: "其他", en: "Other")
    ]

    static let sampleChapters: [Chapter] = [
        Chapter(title: "第一章 · 门牌上的年份", story: "老城厢的门牌藏着建筑落成的年份。", outro: "", opening: false, nodes: [
            Stop(name: "思南公馆", place: "复兴中路 505 号", game: "细节观察"),
            Stop(name: "周公馆", place: "思南路 73 号", game: "秘密问答")
        ]),
        Chapter(title: "第二章 · 消失的钟楼", story: "钟楼在 1937 年停摆。", outro: "", opening: false, nodes: [
            Stop(name: "上海音乐厅", place: "延安东路 523 号", game: "音乐角落"),
            Stop(name: "大世界", place: "西藏南路 1 号", game: "街头拼图")
        ]),
        Chapter(title: "第三章 · 年轮的终点", story: "最后一组数字指向外滩。", outro: "", opening: false, nodes: [
            Stop(name: "和平饭店", place: "南京东路 20 号", game: "暗号接头"),
            Stop(name: "外滩信号塔", place: "中山东二路 1 号", game: "拍照时刻")
        ])
    ]
}

#Preview("publish-topic") {
    TopicEditorScreen(mode: .publish, state: "normal")
}
