import Foundation
import SwiftUI
import CheinDesign
import CheinAssets
import CheinRoute
import PhotosUI
import UniformTypeIdentifiers

enum TopicEditorMode { case publish, edit }

struct TopicEditorScreen: View {
    var mode: TopicEditorMode
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.scenePhase) private var scenePhase
    @State private var live: String
    @State private var signInResume: String?
    @State private var form: Draft
    /// The draft as it was opened (or last saved): Cancel asks before dropping anything past it.
    @State private var baseline: Draft
    /// Live topic categories (`L18PublishData`); nil keeps the prototype category set.
    @State private var liveCats: [L18PublishOption]?
    /// Live media: the real photo picker for 竖版 / 横版封面, then the project editor's topic image upload.
    @State private var mediaPicking = false
    @State private var mediaItem: PhotosPickerItem?
    @State private var mediaUse: L18ImageUse = .topicCover
    @State private var mediaUploading = false
    /// Live reason under 这次还没有保存.
    @State private var liveFail: CheinCopy?
    /// The publish-check line the page can lead to (去修改 on the failed card).
    @State private var liveProblem: L18TopicProblem?
    /// Files the server took with a warning (no source on record), shown on the result card.
    @State private var liveSourceNotes = 0
    @State private var soldLocked: Bool
    @State private var seq = 40
    @State private var storyIndex = 0
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var pushed: L18Route?
    @State private var sheet: Sheet?
    @State private var sheetBehind: Sheet?
    @State private var ask: L18Ask<Ask>?
    @State private var share: CheinCopy?
    @State private var holdAte = false
    @State private var drag: L18TopicEdDrag?
    @State private var frames = L18TopicEdFrames()
    @State private var buzz = L18TopicEdBuzz()
    @State private var toastToken = 0
    @State private var busy: String?
    @State private var draftTask: Task<Void, Never>?
    @State private var menu: MenuKind?
    @State private var undo: CheinCopy?
    @State private var undoFloating = false
    @State private var undoSnap: [Chapter] = []
    @State private var undoIdents: [Ident]?
    @State private var undoRoles: [Role]?
    @State private var undoToken = 0
    @FocusState private var focusBlock: String?
    @FocusState private var titleFocus: Bool
    @State private var scrollTarget: String?
    @State private var storyEndTick = 0
    @Namespace private var segmentSpace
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
    /// Live 节点地点 search (`l18SearchPlaces`); the sample places stay for previews and tests.
    @StateObject private var placeSearch = L18TopicPlaceSearch()
    /// Live 玩法模板: the author's own templates (nil until loaded), and each chosen id's check.
    @State private var liveTemplates: [Studio2GameRef]?
    @State private var templatesFailed = false
    @State private var templateChecks: [Int: L18TopicTemplateCheck] = [:]
    /// Live 故事流 pictures: the system photo picker, and each picked file kept in memory until its upload answers
    /// (shown at once; retried from the block).
    @State private var storyPicking = false
    @State private var storyPickItem: PhotosPickerItem?
    /// Live: the stop sheet's photo picker and the stop whose photo is uploading.
    @State private var stopPicking = false
    @State private var stopPickItem: PhotosPickerItem?
    @State private var stopPhotoUploading: String?
    @State private var storyPickChapter = 0
    @State private var storyFiles: [String: Data] = [:]
    /// A picture / audio block whose picked file is gone (app closed, signed out): the next pick replaces its file.
    @State private var storyReplaceID: String?
    /// A 分支任务 just added from the story: taken out again when its sheet closes without 完成 and without any text.
    @State private var forkIsNew = false
    /// 分支任务 sheet: the block being edited, its chapter, and whether it opened over the story sheet.
    @State private var forkEdit: Block?
    /// Live 故事流 audio: the system file importer (MP3 / M4A / AAC, ≤ 10 MB).
    @State private var audioPicking = false
    @State private var audioPickChapter = 0
    @State private var forkChapter = 0
    @State private var forkFromStory = false
    @State private var dateEdit = DateEdit()
    @State private var pickSrc = 0
    @State private var pickSel: Int?
    @State private var pickChapter = 0
    @State private var readIndex = 0
    /// zz-opt.js `PICK` (tto-cover): source tab, picked photo, crop zoom, grid ↔ crop step. Kept across opens like the module-level object.
    @State private var coverSrc = 0
    @State private var coverSel: String?
    @State private var coverZoom: Double = 1
    @State private var coverCrop = false
    /// zz-opt.js `DT` (tto-date): picked day/time and the visible month.
    @State private var wheel = WheelDate()
    /// publish-topic with live data (L18TopicSend.swift): the route this visit saves and sends, and what the page shows
    /// of it. `editTopicID` is the route opened with `topicId` (nil for a new route).
    private let editTopicID: Int?
    @State private var liveSend: L18TopicLive?
    /// The theme values the page can show of the route it loaded or restored (nil until one is).
    @State private var liveStoredRead: L18TopicStoredTheme?
    /// 到访方式 of the route's stored stops by server id (nil: not offered or not read).
    @State private var liveVisits: [Int: L18StopVisit]?
    @State private var liveVisitBusy = false
    @State private var livePlace: L18TopicDraftPlace?
    @State private var liveOutcome: L18TopicOutcome?
    @State private var liveUnconfirmed: L18TopicStep?
    @State private var liveIdentity: L18PublisherIdentityStatus?
    @State private var liveConsent = false
    @State private var liveReadOnly = false
    @State private var liveCloudDraft = false
    /// The page opened on this device's copy of an own theme; 放弃 deletes that copy too.
    @State private var liveRestoredCopy = false
    /// This device's copy of an own theme is the copy of its last cloud save: 放弃 keeps it.
    @State private var liveCopySaved = false
    @State private var liveOffer: L18TopicSavedDraft?
    /// The account and topic whose route this page has loaded (set only after a finished read).
    @State private var liveRouteKey: String?
    /// Refused by the review: the server's reason (`.some(nil)` when it gave none).
    @State private var liveRefusal: String?? = nil
    /// An approved route not on sale yet: only its listing fields change.
    @State private var liveLimited = false
    /// 归属俱乐部 with live data: the clubs the author owns (nil until read).
    @State private var liveClubs: [L18PublishOption]?
    /// The club-creation check (nil until it answers): no 去创建俱乐部 where creating is closed.
    @State private var liveCreation: L18ClubCreation?

    init(mode: TopicEditorMode, state: String, initialName: String = "", initialColor: String = "", initialDesc: String = "",
         topicID: Int? = nil) {
        self.mode = mode
        self.state = state
        let liveEdit: Bool = topicID != nil && state == "normal" && CheinData.resolve(L18PublishData.self) != nil
        editTopicID = liveEdit ? topicID : nil
        _live = State(initialValue: liveEdit ? "loading" : state)
        if liveEdit {
            // The opened route's own content replaces this once its edit detail is read.
            var blank = Draft()
            blank.idents = []
            blank.cast = []
            _form = State(initialValue: blank)
            _baseline = State(initialValue: blank)
        } else if mode == .edit {
            _form = State(initialValue: Draft.project())
            _baseline = State(initialValue: Draft.project())
        } else if state == "step2" {
            _form = State(initialValue: Draft.step2())
            _baseline = State(initialValue: Draft.step2())
        } else {
            let name = initialName.trimmingCharacters(in: .whitespacesAndNewlines)
            var draft = Draft()
            if CheinData.resolve(L18PublishData.self) != nil {
                draft.idents = []
                draft.cast = []
            }
            if mode == .publish, state == "normal", !name.isEmpty {
                draft.name = String(name.prefix(16))
                draft.color = initialColor
                // club-ai-plan seed: the generated plan becomes the starting description (200-char field).
                let seed: String = initialDesc.trimmingCharacters(in: .whitespacesAndNewlines)
                if !seed.isEmpty { draft.desc = String(seed.prefix(200)) }
                _toast = State(initialValue: CheinCopy(zh: "已创建「\(draft.name)」", en: "Created “\(draft.name)”"))
            }
            _form = State(initialValue: draft)
            _baseline = State(initialValue: draft)
        }
        _soldLocked = State(initialValue: mode == .edit && state == "published")
    }

    // The page is built in steps: as one expression the compiler could not type-check it in time.
    var body: some View {
        sendingPage
            .onDisappear {
                cancelDraftSave()
                liveForgetIdentity()
            }
            .onChange(of: sheet) { old, new in
                if old == .fork, new != .fork { dropUnfinishedFork() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { liveRefreshClubs() }
            }
            .onChange(of: pushed == nil) { _, back in
                if back { liveRefreshClubs() }
            }
            .onChange(of: state) { _, next in cancelDraftSave(); live = next }
            .onChange(of: live) { _, next in
                cancelDraftSave()
                if next == "published" { soldLocked = true }
                // A signed-out page keeps nothing of the old account's templates.
                if next == "signed-out" { liveTemplates = nil; templateChecks = [:]; storyFiles = [:] }
                if next == "off-shelf" || next == "draft" { soldLocked = false }
                if next == "step2", form.chapters.isEmpty {
                    form.chapters = [Chapter.fresh(id: nid("ch"), title: "第一章")]
                }
            }
            .accessibilityIdentifier(opened ?? (mode == .edit ? "project-edit" : "publish-topic"))
            // Full-screen cover (NATIVE-RULES R3): Cancel leading, Done trailing, both system toolbar items.
            .navigationTitle(live == "step2" && mode == .edit ? c("故事流", "Story flow").text(lang) : "")
            .l18TitleMode(large: false)
            .toolbar { editorToolbar }
            .l18EditorCancel(dirty: edited, shell: kitForm || L18EditorShell.states.contains(live)) { cancelEditing() }
            .l18Push($pushed)
            // 创建玩法: template-editor hands back a template the server saved; it goes onto the stop being edited.
            .environment(\.l18TemplateCreated, { made in adoptCreatedTemplate(templateID: made.id, title: made.title) })
            .environment(\.l18MapDraft, pushed?.pageID == "publish-map"
                ? L18MapDraft(chapters: $form.chapters, selection: $form.mapSelection, title: chTitle, copy: show,
                              name: form.name.isEmpty ? c("未命名主题", "Untitled theme") : show(form.name)) : nil)
    }

    /// What the page shows in its present state.
    private var stateContent: some View {
        Group {
            if live == "loading" {
                // Prototype r2: R.skeleton('detail').
                ScrollView { L18R2Skeleton(kind: .detail) }
                    .scrollDisabled(true)
            } else if live == "signed-out" {
                ScrollView {
                    L18Cuv.signedOut { openPage("login") }
                }
            } else if live == "no-permission" {
                ScrollView {
                    L18Cuv(
                        icon: "lock.fill",
                        title: c("无法打开这份主题", "Can’t open this theme"),
                        detail: c("它不属于当前账号", "It belongs to another account"),
                        button: c("我的项目", "My projects")
                    ) {
                        openPage("my-projects")
                    }
                }
            } else if live == "error" {
                ScrollView {
                    L18Cuv.error(
                        c("加载失败", "Couldn't load"),
                        button: c("重新加载", "Reload"),
                        busy: busy == "reload"
                    ) {
                        runBusy("reload", nanos: 900_000_000) {
                            reloadPage()
                        }
                    }
                }
            } else if live == "step2" {
                VStack(alignment: .leading, spacing: 0) {
                    if mode == .publish {
                        L18Label(copy: c("故事流", "Story flow"), style: .largeTitle, weight: .bold)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.top, CheinRadius.xs)
                            .padding(.bottom, CheinSpace.titleToContent)
                            .accessibilityAddTraits(.isHeader)
                    }
                    storySheetLike
                }
            } else if kitForm {
                // forms-1219g: 主题信息 on the form kit; 下一步 carries the basics into 故事流.
                TopicBasicsForm(state: live, savingDraft: busy == "draft", onNext: { values in
                    await applyBasics(values, next: true)
                }, onDraft: { values in
                    Task { @MainActor in await applyBasics(values, next: false) }
                })
                .id(live)
            } else if live == "step3" || live == "failed" {
                ticketsPage
                    // The nested .lt uses -10 pt, only when no status banner precedes it.
                    .padding(.top, mode == .publish && live == "step3" && !typeSize.isAccessibilitySize ? -10 : 0)
            } else {
                createPage
            }
        }
        .transition(.opacity)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The ground, the content, the sheets and the drag layers.
    private var layeredPage: some View {
        ZStack {
            // r2 publish-topic / project-edit: the plain page ground (no ambient wash).
            CheinColor.ground.ignoresSafeArea()
            VStack(spacing: 0) {
                stateContent
                if undo != nil && !undoFloating {
                    undoBar
                        .transition(.l18TopicFloat)
                }
                if showsBar { bottomBar }
            }
            .animation(CheinMotion.push, value: live)
            if live == "submitting" {
                publishingMask
                    .transition(.opacity)
            }
            L18MotionSheet(
                layers: coverLayers,
                id: { $0.sheet?.rawValue ?? "share" },
                kind: { $0.sheet == nil ? .medium : .tall },
                onDismiss: dismissCover
            ) { layer in
                Group {
                    if let kind = layer.sheet {
                        sheetBody(kind)
                    } else if let message = layer.share {
                        L18ShareSheet(message: message)
                    }
                }
                // A sheet opened from a sheet is hosted inside it: the top layer holds the menus, dialogs and pickers.
                .modifier(topLayer(active: isTopLayer(layer), toastBottom: CheinSpace.sectionTop))
            }
            L18TopicAuditLayer(mode: mode, state: live, openProjects: { openPage("my-projects") }, settle: { live = "normal" })
                .zIndex(8)
            if drag != nil {
                VStack {
                    Spacer(minLength: 0)
                    L18TopicEdTrash(hot: drag?.over ?? false)
                        .padding(.horizontal, L18TopicEdDnD.trayInset)
                        .padding(.bottom, L18TopicEdDnD.trayInset)
                }
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(6)
            }
            if let undo, undoFloating, drag == nil {
                VStack {
                    Spacer(minLength: 0)
                    L18TopicEdUndoPill(label: undo) { performUndo() }
                        .padding(.bottom, CheinSpace.sectionTop)
                }
                .transition(.l18TopicFloat)
                .zIndex(6)
            }
        }
    }

    /// The page with its animations, dialogs and drag feedback.
    private var framedPage: some View {
        layeredPage
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { frames.root = geo.frame(in: .global) }
                        .onChange(of: geo.frame(in: .global)) { _, frame in frames.root = frame }
                }
            )
            .animation(CheinMotion.glass, value: drag != nil)
            .animation(CheinMotion.pop, value: undo)
            .animation(CheinMotion.push, value: opened)
            .l18SwipeGuard(pushed == nil && sheet == nil && share == nil && ask == nil && menu == nil && drag == nil)
            // No sheet open: the page is the top layer.
            .modifier(topLayer(active: coverLayers.isEmpty,
                               toastBottom: showsBar ? CheinSpace.cta + CheinSpace.sectionTop + CheinSpace.side : CheinSpace.sectionTop))
            .l18TopicBuzz(buzz)
            .onChange(of: drag?.id) { old, new in
                if new != nil, old == nil {
                    holdAte = true
                    buzz.play(.medium)
                }
                if new == nil, old != nil {
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 80_000_000)
                        holdAte = false
                    }
                }
            }
            .onChange(of: drag?.to) { old, new in
                if old != nil, new != nil, old != new { buzz.play(.selection) }
            }
            .onChange(of: drag?.over) { old, new in
                if old != nil, new == true { buzz.play(.rigid) }
            }
            .onChange(of: focusBlock) { old, _ in
                dropEmptyParagraph(old)
            }
    }

    /// The page with its timers and its reads from the server.
    private var timedPage: some View {
        framedPage
            .task(id: toastToken) {
                guard toast != nil else { return }
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                guard !Task.isCancelled else { return }
                withAnimation(CheinMotion.glass) { toast = nil }
            }
            .onChange(of: sheet) { old, new in
                guard let new, let old, new != old else {
                    if new == nil { sheetBehind = nil }
                    return
                }
                if sheetBehind == new {
                    sheetBehind = nil
                } else {
                    sheetBehind = old
                }
            }
            .task(id: undoToken) {
                guard undo != nil else { return }
                try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
                guard !Task.isCancelled else { return }
                undo = nil
                undoFloating = false
            }
            .cheinResumesAfterSignIn($signInResume) { next in
                live = next
                Task { @MainActor in await loadLive() }
            }
            .task { await loadLive() }
            .task(id: L18TopicTemplates.chosenIDs(form.chapters)) { await checkTemplates() }
            .task(id: passRoute) { applyPassDefaults() }
    }

    /// The page with the picked pictures and the send step.
    private var sendingPage: some View {
        timedPage
            .onChange(of: mediaItem) { _, item in
                guard let item else { return }
                mediaItem = nil
                Task { @MainActor in await uploadLiveMedia(item) }
            }
            .onChange(of: stopPickItem) { _, item in
                guard let item else { return }
                stopPickItem = nil
                Task { @MainActor in await uploadStopPhoto(item) }
            }
            .onChange(of: storyPickItem) { _, item in
                guard let item else { return }
                storyPickItem = nil
                Task { @MainActor in await addStoryPicture(item) }
            }
            .task(id: live) { await sendWhenSubmitting() }
    }

    /// Runs when `live` turns to submitting: sends the route, or plays the prototype's own steps without live data.
    private func sendWhenSubmitting() async {
        guard live == "submitting" else { return }
        if let data = CheinData.resolve(L18PublishData.self) {
            guard liveSend != nil else {
                // 编辑主题 without a topic id has no edit-detail baseline: never report 已提交审核 for changes
                // that were not sent.
                liveFail = c("未成功，请重试", "Didn't go through. Try again.")
                buzz.play(.warning)
                live = "failed"
                return
            }
            // Not cancelled with this view task: a send in flight finishes and keeps its record.
            _ = data
            let work = Task { @MainActor in
                if let provider = CheinData.resolve(L18PublishData.self) { await liveSendRoute(provider) }
            }
            await work.value
            return
        }
        try? await Task.sleep(nanoseconds: 1_600_000_000)
        guard live == "submitting" else { return }
        form.saved = "saved"
        live = "review"
        buzz.play(.success)
        report(mode == .edit ? c("修改已提交审核", "Changes submitted for review") : c("已提交审核", "Submitted for review"))
    }

    /// Prototype default nav back: `P.nav.pop()`; the draft stays in memory, nothing toasts.
    private func leave() {
        cancelDraftSave()
        l18Leave(popAction, dismiss)
    }

    /// Pushes another page the way the prototype's `data-push` / `P.nav.push` does.
    private func openPage(_ id: String, params: [String: String] = [:]) {
        cancelDraftSave()
        opened = CheinLink.to(id)
        buzz.play(.light)
        pushed = L18Route(id, params: params)
    }

    /// `project-edit` opens `D.projects[0]` (pj1 城市线索路线) when no id is passed.
    private var projectID: String { "pj1" }

    private var pageTitle: CheinCopy {
        mode == .edit ? c("编辑主题", "Edit theme") : c("发布主题", "Publish theme")
    }

    private var showsBar: Bool {
        !kitForm && !["signed-out", "no-permission", "loading", "error", "step2"].contains(live)
    }

    /// The forms-1219g kit states (publish only): 主题信息 with its own docked 下一步 / 存草稿.
    private var kitForm: Bool { mode == .publish && live.hasPrefix("f-") }

    /// 主题信息 → the editor draft. 下一步 moves on to 故事流; 存草稿 saves through the editor's draft path.
    private func applyBasics(_ values: TopicBasicsForm.Values, next: Bool) async {
        if next {
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
        }
        form.name = values.name.trimmingCharacters(in: .whitespacesAndNewlines)
        form.desc = values.intro.trimmingCharacters(in: .whitespacesAndNewlines)
        if next {
            go("step2")
        } else {
            saveDraft()
        }
    }

    private var isLocked: Bool {
        guard mode == .edit else { return false }
        if liveReadOnly || liveLimited { return true }
        if live == "off-shelf" || live == "draft" { return false }
        let held = live == "published" || soldLocked
        return held && ["published", "step3", "normal", "submitting", "review"].contains(live)
    }

    /// Anything typed since the editor opened or last saved.
    private var edited: Bool { form != baseline && !["review", "published", "submitting"].contains(live) }

    private var showsTools: Bool {
        !kitForm && !["signed-out", "no-permission", "loading", "error", "step2"].contains(live)
    }

    @ToolbarContentBuilder
    private var editorToolbar: some ToolbarContent {
        if showsTools {
            if live != "step3" && live != "failed" {
                ToolbarItem(placement: .l18Trail) {
                    L18IconButton(system: "map", label: c("地图", "Map")) {
                        lockOr { openPage("publish-map", params: ["mode": mode == .edit ? "edit" : "pub"]) }
                    }
                }
            }
            ToolbarItem(placement: .l18Trail) {
                L18IconButton(system: "eye", label: c("预览", "Preview")) { openSheet(.preview) }
            }
            ToolbarItem(placement: .l18Trail) {
                L18IconButton(system: "ellipsis", label: L18Copy.more) { menu = .more }
            }
        }
        if !kitForm && !L18EditorShell.states.contains(live) {
        L18ConfirmItem(copy: c("完成", "Done"), busy: busy == "draft", disabled: busy != nil || live == "submitting", action: finishEditing)
        }
    }

    /// Cancel: leave at once when nothing changed, otherwise ask before dropping the edits.
    private func cancelEditing() {
        guard edited else { return leave() }
        buzz.play(.warning)
        ask = L18Ask(
            title: c("放弃未保存的修改？", "Discard unsaved changes?"),
            message: liveRestoredCopy
                ? c("本机保存的草稿也会删除。", "The draft on this device will be deleted too.")
                : c("这次的修改还没有保存为草稿。", "These changes haven't been saved as a draft."),
            confirm: L18Copy.giveUp,
            cancel: L18Copy.keepEditing,
            danger: true,
            action: .discard
        )
    }

    /// 编辑主题 on a theme that was sent before: its changes go to review. An own theme that is still a draft is saved and
    /// published like a new one (QA-479).
    private var editsSentTheme: Bool { mode == .edit && !liveCloudDraft }

    /// Done: nothing to keep → close; a draft is saved, then closes; a sent theme asks to submit the changes for review.
    private func finishEditing() {
        guard edited else { return leave() }
        if editsSentTheme { askSave() } else { saveDraft(thenLeave: true) }
    }

    private var createPage: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.s) {
                    pageHeading
                    statusBanner
                    titleField
                        .id("fabu-name")
                        .l18TopicRise(1)
                    topicGroup
                        .l18TopicRise(2)
                    chapterHeader
                        .id("fabu-chapters")
                    if form.chapters.isEmpty {
                        emptyChapters
                            .l18TopicRise(4)
                            .transition(.l18TopicInsert)
                    } else {
                        ForEach(Array(form.chapters.enumerated()), id: \.element.id) { index, chapter in
                            chapterCard(chapter, index: index)
                                .id(chapter.id)
                                .l18TopicRise(4 + index)
                                .transition(.l18TopicInsert)
                        }
                        addChapterPills
                            .transition(.l18TopicInsert)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
                .animation(CheinMotion.pop, value: form.chapters.map(\.id))
                .animation(CheinMotion.pop, value: form.chapters.map { $0.nodes.map(\.id) })
                .animation(CheinMotion.pop, value: form.playMode)
            }
            .scrollDisabled(drag != nil)
            .scrollClipDisabled(drag != nil)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                withAnimation(CheinMotion.push) { proxy.scrollTo(target, anchor: .top) }
                scrollTarget = nil
            }
        }
    }

    /// r2 `ptNav` large title: 发布主题 / 编辑主题 above the form (the cover's bar keeps Cancel / Done).
    private var pageHeading: some View {
        L18Label(copy: pageTitle, style: .largeTitle, weight: .bold)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs)
            .accessibilityAddTraits(.isHeader)
    }

    /// r2 `H()`: the small grey group label, inset to the rows' text.
    private func groupLabel(_ title: CheinCopy, trailing: CheinCopy? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            L18Label(copy: title, style: .footnote, color: CheinColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let trailing {
                L18Label(copy: trailing, style: .footnote, color: CheinColor.textTertiary)
                    .contentTransition(.numericText())
            }
        }
        .padding(.horizontal, CheinSpace.side * 2)
        .padding(.top, CheinRadius.s)
    }

    /// r2 `page1` name: 主题名称 label, one large field card, then 必填 · ● 已存本机 / ● 已存云端.
    private var titleField: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            groupLabel(c("主题名称", "Theme name"))
            TextField(c("未命名主题", "Untitled theme").text(lang), text: nameBinding, prompt: Text.cheinPrompt(c("未命名主题", "Untitled theme").text(lang)), axis: .vertical)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1...4)
                .focused($titleFocus)
                .disabled(liveReadOnly)
                .submitLabel(.done)
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, CheinRadius.s + 6)
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 6, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(c("主题名称", "Theme name").text(lang))
            HStack(spacing: CheinRadius.xs / 2) {
                if form.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    L18Label(copy: c("必填", "Required"), style: .footnote, color: CheinColor.destructive)
                    L18Label(copy: c("·", "·"), style: .footnote, color: CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
                Circle()
                    .fill(saveState.1)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                L18Label(copy: saveState.0, style: .footnote, color: CheinColor.textSecondary)
                    .contentTransition(.opacity)
            }
            .padding(.horizontal, CheinSpace.side * 2)
            .accessibilityElement(children: .combine)
            .animation(CheinMotion.pop, value: saveState.0.zh)
        }
    }

    /// r2 `saved`: ● 已存云端 (ok) or ● 已存本机 (idle).
    private var saveState: (CheinCopy, Color) {
        if liveSend != nil {
            let place: L18TopicDraftPlace? = form == baseline ? livePlace : nil
            return (L18TopicSend.chipWords(place), place == .cloud ? CheinColor.success : CheinColor.textTertiary)
        }
        if live == "draft" {
            return (c("草稿 · 已存云端", "Draft · saved to cloud"), CheinColor.success)
        }
        if form.saved == "saved" {
            return (c("已存云端", "Saved to cloud"), CheinColor.success)
        }
        return (c("已存本机", "Saved on this device"), CheinColor.textTertiary)
    }

    /// r2 `page1` topic group: 主题详情 / 模式 / 票务设置 / 角色 / 角色露面 as one inset-grouped card.
    private var topicGroup: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            groupLabel(c("主题", "Theme"))
            VStack(alignment: .leading, spacing: 0) {
                topicRow(
                    title: c("主题详情", "Details"),
                    sub: detailGaps.isEmpty ? c("已填完", "Complete") : missCount(detailGaps.count),
                    subMiss: !detailGaps.isEmpty,
                    value: nil,
                    valueMiss: false,
                    a11y: c("打开主题详情", "Open theme details")
                ) {
                    if form.coverV.isEmpty {
                        topicRowIcon("doc.text.fill")
                    } else {
                        L18LivePicture(path: form.coverV)
                            .frame(width: 40, height: 40)
                            .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    }
                } action: { openSheet(.detail) }
                topicSeparator
                topicRow(
                    title: c("模式", "Mode"),
                    value: modeName(form.playMode),
                    a11y: c("切换创作模式", "Switch creation mode")
                ) {
                    topicRowIcon(form.playMode == 2 ? "safari.fill" : "flag.fill")
                } action: {
                    modePick = form.playMode
                    openSheet(.mode)
                }
                topicSeparator
                topicRow(
                    title: c("票务设置", "Tickets"),
                    value: ticketGapTotal > 0 ? c("还差 \(ticketGapTotal) 项", "\(ticketGapTotal) left") : c("已填完", "Complete"),
                    valueMiss: ticketGapTotal > 0,
                    a11y: c("编辑票务设置", "Edit ticket settings")
                ) {
                    topicRowIcon("ticket.fill")
                } action: { go("step3") }
                // 角色 and 角色露面 have no field the page sends: not offered in a live build.
                if form.playMode == 1, !livePublish {
                    topicSeparator
                    topicRow(
                        title: c("角色", "Characters"),
                        value: c("\(form.cast.count) 位", "\(form.cast.count)"),
                        a11y: c("打开角色", "Open characters")
                    ) {
                        topicRowIcon("person.fill")
                    } action: { openSheet(.cast) }
                    .transition(.l18TopicInsert)
                    topicSeparator
                    HStack(spacing: CheinRadius.s) {
                        topicRowIcon("eye.fill")
                        L18Label(copy: c("角色露面", "Show characters"), style: .body, weight: .medium)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Toggle("", isOn: castOnBinding)
                            .labelsHidden()
                            .toggleStyle(CheinToggleStyle())
                            .accessibilityLabel(c("角色露面", "Show characters").text(lang))
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 6, alignment: .leading)
                    .cheinHaptic(.selection, trigger: form.castOn)
                    .transition(.l18TopicInsert)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
        }
        .foregroundStyle(CheinColor.textPrimary)
        .animation(CheinMotion.pop, value: form.castOn)
    }

    /// r2 row icon: a 40 pt rounded square on the system fill.
    private func topicRowIcon(_ system: String) -> some View {
        Image(systemName: system)
            .font(.chein(.subhead, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: 40, height: 40)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs + 2))
            .contentTransition(.symbolEffect(.replace))
            .accessibilityHidden(true)
    }

    private var topicSeparator: some View {
        L18TopicEdSeparator(inset: CheinSpace.side + 40 + CheinRadius.s)
    }

    private func topicRow<Leading: View>(
        title: CheinCopy,
        sub: CheinCopy? = nil,
        subMiss: Bool = false,
        value: CheinCopy?,
        valueMiss: Bool = false,
        a11y: CheinCopy,
        @ViewBuilder leading: () -> Leading,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            buzz.play(.selection)
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                leading()
                VStack(alignment: .leading, spacing: 2) {
                    L18Label(copy: title, style: .body, weight: .medium)
                    if let sub {
                        L18Label(copy: sub, style: .subhead, color: subMiss ? CheinColor.destructive : CheinColor.textSecondary)
                            .contentTransition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let value {
                    L18Label(copy: value, style: .subhead, weight: valueMiss ? .medium : nil, color: valueMiss ? CheinColor.destructive : CheinColor.textSecondary, align: .trailing)
                        .contentTransition(.opacity)
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s - 2)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 6, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdRowPress())
        .accessibilityLabel(a11y.text(lang))
        .accessibilityValue(Text([sub?.text(lang), value?.text(lang)].compactMap { $0 }.joined(separator: ", ")))
    }

    /// r2 `status()`: a quiet card with a status dot, a bold line and a grey line under it.
    private func statusCard(_ dot: Color, _ title: CheinCopy, _ detail: CheinCopy?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: CheinRadius.xs - 2) {
                Circle().fill(dot).frame(width: 6, height: 6).accessibilityHidden(true)
                L18Label(copy: title, style: .subhead, weight: .semibold)
            }
            if let detail {
                L18Label(copy: detail, style: .subhead, color: CheinColor.textSecondary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private func face(_ role: Role, size: CGFloat, style: CheinTextStyle) -> some View {
        Text(String(show(role.name.isEmpty ? "?" : role.name).text(lang).prefix(1)))
            .font(.chein(style, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(width: size, height: size)
            .background(Self.face[role.color % Self.face.count], in: Circle())
    }

    private var chapterHeader: some View {
        let nodes = form.chapters.reduce(0) { $0 + $1.nodes.count }
        return groupLabel(
            c("章节", "Chapters"),
            trailing: form.chapters.isEmpty ? nil : c(
                "\(form.chapters.count) 章 · \(nodes) 站",
                "\(form.chapters.count) \(form.chapters.count == 1 ? "chapter" : "chapters") · \(nodes) \(nodes == 1 ? "stop" : "stops")"
            )
        )
        .padding(.top, CheinRadius.xs)
    }

    private var emptyChapters: some View {
        VStack(spacing: CheinRadius.s) {
            CheinPin(style: .title2)
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: 52, height: 52)
                .background(CheinColor.secondaryFill, in: Circle())
                .accessibilityHidden(true)
            L18Label(copy: c("还没有章节", "No chapters yet"), style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            L18TopicEdPill(title: c("创建章节", "Create chapter"), icon: "plus", kind: .primary, small: true) {
                lockOr { beginChapter(opening: false) }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, CheinSpace.sectionTop)
        .padding(.horizontal, CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func chapterCard(_ chapter: Chapter, index: Int) -> some View {
        let storyDone = Self.storyWritten(chapter)
        let games = chapter.nodes.filter { !$0.game.isEmpty }.count
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                guard !holdAte else { return }
                openStory(index)
            } label: {
                HStack(spacing: 4) {
                    L18Label(copy: chTitle(chapter, index), style: .body, weight: .bold)
                    if chapter.ending {
                        L18TopicEdTag(copy: c("结局", "Ending"), tone: .warn)
                    }
                    Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: CheinHit.minimum - CheinRadius.s)
                .contentShape(Rectangle())
            }
            .buttonStyle(L18NodeTap())
            .accessibilityLabel(c("编辑\(chTitle(chapter, index).zh)故事流", "Edit the story flow of \(chTitle(chapter, index).en)").text(lang))
            // A live route has no 商家承接 field (it is not offered there): no line about it.
            if form.playMode == 2, !livePublish {
                L18Label(
                    copy: form.merchantOpen
                        ? c("已开放承接 · 咖啡 · 4 家可承接", "Open for takers · Coffee · 4 can take it")
                        : c("未开放商家承接", "Not open to merchant hosting"),
                    style: .caption,
                    color: CheinColor.textTertiary
                )
                .padding(.top, 4)
            }
            L18Flow(spacing: 6) {
                L18TopicEdTag(
                    copy: storyDone ? c("剧情已写", "Story written") : c("缺剧情", "Story missing"),
                    icon: storyDone ? "checkmark" : "exclamationmark.triangle.fill",
                    tone: storyDone ? .ok : .bad
                )
                L18TopicEdTag(copy: c("\(chapter.nodes.count) 节点", "\(chapter.nodes.count) \(chapter.nodes.count == 1 ? "stop" : "stops")"))
                if !chapter.nodes.isEmpty {
                    L18TopicEdTag(copy: c("玩法 \(games)/\(chapter.nodes.count)", "Games \(games)/\(chapter.nodes.count)"))
                }
                if !chapter.reward.isEmpty {
                    L18TopicEdTag(copy: show(chapter.reward), icon: "gift")
                }
            }
            .padding(.top, CheinRadius.xs + 2)
            .padding(.bottom, 4)
            VStack(spacing: 0) {
                ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { ni, node in
                    VStack(spacing: 0) {
                        if ni > 0 {
                            Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
                        }
                        nodeRow(chapterIndex: index, nodeIndex: ni, node: node)
                    }
                    .background(CheinColor.surface)
                    .l18TopicSlot("node:\(index)", index: ni, count: chapter.nodes.count, id: node.id, grab: !isLocked, drag: $drag, frames: frames) { from, to, del in
                        dropNode(chapter: index, from: from, to: to, delete: del)
                    }
                    .transition(.l18TopicInsert)
                }
            }
            HStack(spacing: CheinRadius.xs) {
                if form.playMode == 1 {
                    L18TopicEdPill(title: c("编辑故事流", "Edit story flow"), kind: .primary, small: true, grow: true) { openStory(index) }
                }
                L18TopicEdPill(title: c("编辑章节", "Edit chapter"), kind: .secondary, small: true, grow: true) { beginChapterEdit(index) }
                L18TopicEdPill(title: c("创建节点", "Create node"), icon: "plus", kind: form.playMode == 1 ? .secondary : .primary, small: true, grow: true) {
                    lockOr { beginNode(index) }
                }
            }
            .padding(.top, CheinRadius.xs + 2)
        }
        .padding(.top, CheinRadius.m - 2)
        .padding(.horizontal, CheinRadius.m - 2)
        .padding(.bottom, CheinRadius.s)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .l18TopicSlot("ch", index: index, count: form.chapters.count, id: chapter.id, grab: !isLocked, yields: true, drag: $drag, frames: frames) { from, to, del in
            dropChapter(from: from, to: to, delete: del)
        }
    }

    private func nodeRow(chapterIndex: Int, nodeIndex: Int, node: Stop) -> some View {
        let place = show(node.addr.isEmpty ? "选择地点" : node.addr)
        let game = show(node.game.isEmpty ? "选择玩法模板" : node.game)
        return HStack(spacing: CheinRadius.xs) {
            Button {
                guard !holdAte else { return }
                beginNodeEdit(chapterIndex, nodeIndex)
            } label: {
                Text("\(nodeIndex + 1)")
                    .font(.chein(.footnote, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: 26, height: 26)
                    .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    .frame(width: CheinHit.minimum - CheinRadius.s, height: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18NodeTap())
            .accessibilityLabel(c("第 \(nodeIndex + 1) 个节点", "Stop \(nodeIndex + 1)").text(lang))
            Button {
                guard !holdAte else { return }
                beginNodeEdit(chapterIndex, nodeIndex)
            } label: {
                stopThumb(node)
                    .frame(width: 48, height: 48)
                    .background(CheinColor.secondaryFill)
                    .clipShape(CheinRadius.continuous(CheinRadius.xs))
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18NodeTap())
            .accessibilityLabel(c("更换节点照片", "Change node photo").text(lang))
            Button {
                guard !holdAte else { return }
                beginPlaceDirect(chapterIndex, nodeIndex)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    L18Label(copy: show(node.name.isEmpty ? "添加地点" : node.name), style: .subhead, weight: .medium)
                    L18Label(copy: c(place.zh + " · " + game.zh, place.en + " · " + game.en), style: .caption, color: CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L18NodeTap())
            .accessibilityLabel(c("选择地点", "Choose a location").text(lang))
            L18TopicEdIcon(system: "ellipsis", label: c("编辑节点 \(node.name)", "Edit stop \(Self.english[node.name] ?? node.name)"), nodeControl: true) {
                guard !holdAte else { return }
                beginNodeEdit(chapterIndex, nodeIndex)
            }
        }
        .padding(.vertical, CheinRadius.xs)
        .foregroundStyle(CheinColor.textPrimary)
    }

    private var addChapterPills: some View {
        HStack(spacing: CheinRadius.xs + 2) {
            dashedPill(c("添加章节", "Add chapter")) { lockOr { beginChapter(opening: false) } }
            if form.playMode == 1 {
                let hasOpening = form.chapters.contains { $0.opening }
                dashedPill(hasOpening ? c("编辑序章", "Edit prologue") : c("添加序章", "Add prologue")) {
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
        .padding(.top, 4)
        .padding(.horizontal, CheinSpace.side)
    }

    private func dashedPill(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.chein(.subhead, weight: .semibold))
                L18Label(copy: title, style: .subhead, weight: .semibold, align: .center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 2)
            .overlay(
                CheinRadius.continuous(CheinRadius.card)
                    .strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
            .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L18TopicEdPress(scale: 0.96))
    }

    private var ticketsPage: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    statusBanner
                    L18Label(copy: c("票务设置", "Ticketing settings"), style: .largeTitle, weight: .bold)
                        .padding(.horizontal, CheinSpace.side)
                    sectionHead(c("档期", "Schedule"), missing: dateGaps, target: "fabu-dates")
                        .id("fabu-dates")
                    group {
                        dateRow("start", c("开始日期", "Start date"), icon: "calendar")
                        L18TopicEdSeparator()
                        dateRow("end", c("结束日期", "End date"), icon: "calendar")
                        if form.merchantOpen, !livePublish {
                            L18TopicEdSeparator()
                            dateRow("recruit", c("招商截止日期", "Recruitment deadline"), icon: "clock")
                                .transition(.l18TopicInsert)
                        }
                    }
                    .l18TopicRise(1)
                    // 商家招商, 俱乐部承接 and 玩家组队 have no field the page sends: not offered in a live build.
                    if !livePublish {
                    sectionHead(c("商家招商", "Merchant recruitment"), missing: 0, target: "")
                    group {
                        toggleRow("storefront", c("开放给商家承接", "Open to merchants"), isOn: merchantBinding)
                        L18TopicEdSeparator()
                        navRow(icon: "info.circle", title: c("开放招商需要俱乐部主理人身份，发布时会再核一次", "Opening to merchants requires being a club host. This is checked again when you publish"), small: true) {
                            openPage("topic-merchant-info")
                        }
                    }
                    .l18TopicRise(2)
                    sectionHead(c("俱乐部承接", "Club takeover"), missing: 0, target: "")
                    group {
                        toggleRow("person.2", c("邀请俱乐部带队", "Invite a club to lead"), isOn: clubInviteBinding)
                    }
                    .l18TopicRise(3)
                    sectionHead(c("玩家组队", "Player teams"), missing: 0, target: "")
                    group {
                        toggleRow("person.2", c("支持组队", "Team play supported"), isOn: teamBinding)
                        if form.teamOn {
                            L18TopicEdSeparator()
                            staticRow(icon: "clock", title: c("入口时机", "Entry timing")) {
                                segment([c("报名时", "When signing up"), c("报名后", "After signing up")], selected: form.teamWhen) {
                                    form.teamWhen = $0
                                    markDirty()
                                }
                                .frame(maxWidth: 200)
                            }
                            .transition(.l18TopicInsert)
                            L18TopicEdSeparator()
                            staticRow(icon: "person", title: c("队伍人数上限", "Team size limit")) {
                                stepper(form.teamMax, text: c("\(form.teamMax) 人", "\(form.teamMax) people"), range: 2...12) {
                                    form.teamMax = $0
                                    markDirty()
                                }
                            }
                            .transition(.l18TopicInsert)
                        }
                    }
                    .animation(CheinMotion.pop, value: form.teamOn)
                    .l18TopicRise(4)
                    }
                    // Live 商家招商 (openMerchantPool) and 俱乐部承接 (openClubPool, city routes without an owning club).
                    if livePublish, let open = liveMerchantPool {
                        sectionHead(c("商家招商", "Merchant recruitment"), missing: 0, target: "")
                        group {
                            toggleRow("storefront", c("开放给商家承接", "Open to merchants"), isOn: liveFlagBinding(open, \.merchantPool))
                        }
                        .l18TopicRise(2)
                    }
                    if livePublish, let lead = liveClubLead {
                        sectionHead(c("俱乐部承接", "Club takeover"), missing: 0, target: "")
                        group {
                            toggleRow("person.2", c("邀请俱乐部带队", "Invite a club to lead"), isOn: liveFlagBinding(lead, \.clubLead))
                        }
                        .l18TopicRise(3)
                    }
                    // Live 玩家组队 (teamMode, teamMaxMembers): city routes, when the stored values are ones the page can show.
                    if livePublish, let team = liveTeam {
                        sectionHead(c("玩家组队", "Player teams"), missing: 0, target: "")
                        group {
                            toggleRow("person.2", c("支持组队", "Team play supported"), isOn: liveTeamOnBinding)
                            if team.mode != 0 {
                                L18TopicEdSeparator()
                                staticRow(icon: "clock", title: c("入口时机", "Entry timing")) {
                                    segment([c("报名时", "When signing up"), c("报名后", "After signing up")], selected: team.mode == 2 ? 1 : 0) { pick in
                                        liveSetTeam(L18TopicTeam(mode: pick == 0 ? 1 : 2, maximum: team.maximum))
                                    }
                                    .frame(maxWidth: 200)
                                }
                                .transition(.l18TopicInsert)
                                L18TopicEdSeparator()
                                staticRow(icon: "person", title: c("队伍人数上限", "Team size limit")) {
                                    stepper(team.maximum, text: c("\(team.maximum) 人", cheinCount(team.maximum, "person", "people")), range: L18TopicTeam.sizes) { value in
                                        liveSetTeam(L18TopicTeam(mode: team.mode, maximum: value))
                                    }
                                }
                                .transition(.l18TopicInsert)
                            }
                        }
                        .animation(CheinMotion.pop, value: team.mode)
                        .l18TopicRise(4)
                    }
                    sectionHead(c("票务", "Tickets"), missing: form.tickets.isEmpty && !passRoute ? 1 : 0, target: "fabu-tickets")
                        .id("fabu-tickets")
                    if passRoute {
                        // Players outside mainland China enter with the pass Apple sells: no ticket, no amount, no switch.
                        group {
                            staticRow(icon: "ticket", title: c("通行证", "Pass")) { EmptyView() }
                        }
                        .l18TopicRise(5)
                    } else {
                    group {
                        ForEach(Array(form.tickets.enumerated()), id: \.element.id) { index, ticket in
                            VStack(spacing: 0) {
                                if index > 0 { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
                                ticketRow(index, ticket)
                            }
                            .transition(.l18TopicInsert)
                        }
                        if !form.tickets.isEmpty { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
                        HStack(spacing: CheinRadius.xs) {
                            L18TopicEdPill(title: form.tickets.isEmpty ? c("添加票种", "Add ticket type") : c("添加新票种", "Add new ticket type"), icon: "plus", kind: .primary, small: true, grow: true) {
                                lockOr { beginTicket(child: false) }
                            }
                            L18TopicEdPill(title: c("亲子票（1 大 1 小）", "Family ticket (1 adult, 1 child)"), kind: .secondary, small: true, grow: true) {
                                lockOr { beginTicket(child: true) }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinRadius.s)
                    }
                    .animation(CheinMotion.pop, value: form.tickets.map(\.id))
                    .l18TopicRise(5)
                    }
                    sectionHead(c("发布者实名", "Publisher's real name"), missing: identityGaps, target: "fabu-identity")
                        .id("fabu-identity")
                    group {
                        if liveSend != nil, liveIdentity == .registered || liveIdentity == .notRequired {
                            liveIdentityDone
                        } else if liveSend != nil, let liveIdentity, L18TopicSend.identityUnknown(liveIdentity) {
                            // Not read (or not confirmed): say so with 重试, never empty fields as if unregistered.
                            liveIdentityUnknown(liveIdentity)
                        } else {
                        VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
                            L18Label(copy: c("真实姓名", "Real name"), style: .footnote, color: CheinColor.textTertiary)
                            formField(c("与身份证一致", "Matches your ID card"), text: realNameBinding)
                                .accessibilityLabel(c("真实姓名", "Real name").text(lang))
                            L18Label(copy: c("身份证号", "Chinese ID number"), style: .footnote, color: CheinColor.textTertiary)
                            formField(c("18 位", "18 digits"), text: idBinding)
                                .accessibilityLabel(c("身份证号", "Chinese ID number").text(lang))
                            if liveSend != nil { liveConsentRow }
                        }
                        .padding(.vertical, CheinRadius.m - 2)
                        .padding(.horizontal, CheinSpace.side)
                        }
                    }
                    .l18TopicRise(6)
                    L18TopicEdPill(title: c("修改实名请联系客服", "To change your real name, contact support"), kind: .secondary, small: true) {
                        if liveSend != nil { openPage("complaint") } else { askRealName() }
                    }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.xs + 2)
                }
                .padding(.bottom, CheinSpace.sectionTop)
                .animation(CheinMotion.pop, value: form.merchantOpen)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                withAnimation(CheinMotion.push) { proxy.scrollTo(target, anchor: .top) }
                scrollTarget = nil
            }
        }
    }

    private func ticketRow(_ index: Int, _ ticket: Ticket) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: 3) {
                    L18Label(copy: show(ticket.name.isEmpty ? "未命名票种" : ticket.name), style: .body, weight: .semibold)
                    L18Label(copy: ticketLine(ticket), style: .caption, color: CheinColor.textTertiary)
                }
                Spacer(minLength: CheinRadius.s)
                L18TopicEdPill(title: c("编辑", "Edit"), kind: .secondary, small: true) { beginTicketEdit(index) }
            }
            HStack {
                L18Label(copy: c("票价", "Ticket price"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: CheinRadius.s)
                if isLocked {
                    L18TopicEdPill(title: money(ticket.price), trailingIcon: "lock.fill", kind: .secondary, small: true) { lockOr {} }
                } else {
                    stepper(ticket.price, text: money(ticket.price), range: 0...9999) { next in
                        form.tickets[index].price = next
                        markDirty()
                    }
                }
            }
        }
        .padding(.vertical, CheinRadius.m - 2)
        .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private var statusBanner: some View {
        if live == "failed", let step = liveUnconfirmed {
            liveUnconfirmedBanner(step)
        } else if live == "failed" {
            VStack(alignment: .leading, spacing: 0) {
                L18TopicEdResult(tone: .bad, title: !editsSentTheme ? c("这次还没有发布出去", "This didn't publish") : c("这次还没有保存", "Not saved yet"), message: liveFail ?? (mode == .publish ? c("修改后重试", "Edit and try again") : c("请检查网络后重试", "Check your connection and try again."))) {
                    L18TopicEdPill(title: L18Copy.retry, kind: .primary, small: true, busy: busy == "retry") { retryPublish() }
                        .accessibilityLabel(c("重新发布", "Republish").text(lang))
                    if let problem = liveProblem {
                        L18TopicEdPill(title: c("去修改", "Edit"), kind: .secondary, small: true) { liveOpenProblem(problem) }
                    }
                }
                Button {
                    withAnimation(CheinMotion.pop) { failWhy.toggle() }
                    buzz.play(.selection)
                } label: {
                    HStack(spacing: 4) {
                        L18Label(copy: c("为什么会这样", "Why this happened"), style: .footnote, color: CheinColor.textSecondary)
                        Image(systemName: failWhy ? "chevron.up" : "chevron.down")
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L18TopicEdPress())
                // Share the result card's 18 pt bottom inset without touching its retry control.
                .padding(.top, typeSize.isAccessibilitySize ? 0 : -14)
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(c("为什么会这样", "Why this happened").text(lang))
                if failWhy {
                    L18Label(copy: mode == .publish ? c("草稿仍在本机", "The draft is still on this device") : c("草稿已存本机，可稍后重试", "Draft saved on this device; try again later"), style: .footnote, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinSpace.side)
                        .transition(.l18TopicInsert)
                }
            }
            .l18TopicRise(0)
        } else if live == "rejected", let refusal = liveRefusal {
            let words = L18TopicSend.refusedWords(refusal)
            L18TopicEdResult(tone: .bad, title: words.title, message: words.line) {
                L18TopicEdPill(title: words.action, kind: .secondary, small: true) { go("normal") }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if live == "rejected" {
            L18TopicEdResult(
                tone: .bad,
                title: c("审核未通过", "Not approved"),
                message: c("内容仍保留，可以修改后重新提交。", "Your content is saved. Edit it and resubmit."),
                why: c("原因：封面图包含第三方商标，请替换后重新提交", "Reason: the cover image contains a third-party trademark. Replace it and resubmit.")
            ) {
                L18TopicEdPill(title: c("去修改", "Edit"), kind: .secondary, small: true) { goIssue("detail") }
                L18TopicEdPill(title: c("申诉", "Appeal"), kind: .secondary, small: true) {
                    openPage("appeal")
                }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if live == "review" {
            L18TopicEdResult(
                tone: liveOutcome == .published ? .ok : .wait,
                title: liveOutcome.map { L18TopicSend.outcomeWords($0).title } ?? c("已提交审核", "Submitted for review"),
                message: liveOutcome.map { liveOutcomeLine($0) } ?? c("主题与引用的玩法将一起审核。审核通过后会出现在你的项目里，可以去招商家承接节点、找俱乐部带团。", "The theme and its referenced games are reviewed together. Once approved, it appears in your projects, and you can recruit merchants to take on nodes or find clubs to lead groups.")
            ) {
                L18TopicEdPill(title: L18Copy.projects, kind: .primary, small: true) {
                    openPage("my-projects")
                }
                L18TopicEdPill(title: c("预览玩家视角", "Preview player view"), kind: .secondary, small: true) { openSheet(.preview) }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if live == "off-shelf" {
            L18TopicEdResult(
                tone: .bad,
                title: c("已下架", "Unlisted"),
                message: c("玩家已无法购买；已售出的票需要先处理退款。修改后可重新提交上架。", "Players can no longer buy; tickets already sold must be refunded first. After editing, you can resubmit to list it again.")
            ) {
                L18TopicEdPill(title: c("重新上架", "Relist"), kind: .primary, small: true, busy: busy == "relist") {
                    runBusy("relist", nanos: 900_000_000) {
                        go("review")
                        report(c("已重新提交上架", "Resubmitted for listing"))
                    }
                }
                L18TopicEdPill(title: c("处理退款", "Process refund"), kind: .secondary, small: true) {
                    openPage("refund")
                }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if live == "published" {
            L18TopicEdResult(
                tone: .ok,
                title: c("已上架 · 正在售票", "Listed · Tickets on sale"),
                message: c("主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。其余文案与图片的修改可以正常保存。", "This theme is approved and on sale. Start/end dates, chapter and node structure, ticket types and prices can no longer be changed. Other text and image edits can still be saved.")
            ) {
                L18TopicEdPill(title: c("查看项目", "View project"), kind: .secondary, small: true) {
                    openPage("project-detail", params: ["id": projectID])
                }
                // Live, the theme's own link is shared from the project page.
                if !livePublish {
                    L18TopicEdPill(title: L18Copy.share, kind: .secondary, small: true) {
                        share = c(form.name.isEmpty ? "未命名主题" : form.name, Self.english[form.name] ?? (form.name.isEmpty ? "Untitled theme" : form.name))
                    }
                }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if live == "draft" {
            L18TopicEdBanner(icon: "checkmark.circle", copy: liveSend != nil ? L18TopicSend.bannerWords(livePlace ?? .device) : c("草稿已保存到云端，不发布、不送审", "Draft saved to the cloud; not published or submitted for review"), tint: CheinColor.accent) {
                L18TopicEdPill(title: c("我的项目", "My projects"), kind: .secondary, small: true) {
                    openPage("my-projects")
                }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if isLocked && !liveReadOnly && (live == "normal" || live == "step3") {
            L18TopicEdBanner(icon: "lock.fill", copy: liveLimited ? c("已通过审核：仅名称、简介、封面、图片和类别可修改", "Approved: only the name, description, cover, pictures and category can change") : c("已过审开卖：日期、章节节点结构、票种与价格已锁定", "Approved and on sale: dates, chapter and node structure, ticket types and prices are locked"), tint: CheinColor.warning) {
                L18TopicEdPill(title: c("为什么", "Why"), kind: .secondary, small: true) { askLock() }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if liveReadOnly && (live == "normal" || live == "step3") {
            L18TopicEdBanner(icon: "lock.fill", copy: c("此路线部分内容无法在此编辑，仅可查看", "Parts of this route can’t be edited here. View only."), tint: CheinColor.warning) {
                L18TopicEdPill(title: L18Copy.projects, kind: .secondary, small: true) { openPage("my-projects") }
            }
            .padding(.top, 4)
            .l18TopicRise(0)
        } else if L18TopicAuditResult.shows(live) {
            // Prototype PUB_RESULTS / staging / resave: in the page under the title, never over the bar.
            L18TopicAuditResult(mode: mode, state: live, chapters: form.chapters.count, openProjects: { openPage("my-projects") })
                .padding(.top, 4)
                .l18TopicRise(0)
        } else if editsSentTheme && (live == "normal" || live == "step3") {
            statusCard(CheinColor.textTertiary, liveSend != nil ? c("编辑已提交的主题", "Editing a submitted theme") : c("编辑已发布的主题", "Editing a live theme"), c("保存后重新审核", "Saving sends it for review"))
                .padding(.top, 4)
                .l18TopicRise(0)
        }
    }

    private var bottomBar: some View {
        // At accessibility sizes the pills stack instead of squeezing their words.
        let layout: AnyLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: CheinRadius.xs + 2))
            : AnyLayout(HStackLayout(spacing: CheinRadius.xs + 2))
        return layout {
            if live == "error" {
                L18TopicEdPill(title: c("重新加载", "Reload"), kind: .primary, grow: true, busy: busy == "reload") {
                    runBusy("reload", nanos: 900_000_000) {
                        reloadPage()
                    }
                }
            } else if live == "review" {
                L18TopicEdTag(copy: liveOutcome.map { L18TopicSend.outcomeWords($0).tag } ?? c("审核中", "Under review"),
                              icon: liveOutcome == .published ? "checkmark.circle" : "clock", tone: liveOutcome == .published ? .ok : .warn)
                Spacer(minLength: CheinRadius.xs)
                // With live data there is no withdraw route on the server: the action is not offered.
                if liveSend == nil {
                    L18TopicEdPill(title: c("撤回", "Withdraw"), kind: .secondary) {
                        if mode == .edit { menu = .withdraw } else { askWithdraw(backTo: "draft") }
                    }
                }
                L18TopicEdPill(title: L18Copy.projects, kind: .primary) {
                    openPage("my-projects")
                }
            } else if live == "rejected" {
                L18TopicEdPill(title: c("票务设置", "Ticketing settings"), kind: .secondary) { go("step3") }
                L18TopicEdPill(title: c("修改后重新提交", "Resubmit after editing"), kind: .primary, grow: true) { attemptPublish() }
            } else if live == "step3" || live == "failed" {
                barTab("chevron.left", label: c("回到创作", "Back to creating"), on: false) { go("normal") }
                L18TopicEdPill(title: c("预览", "Preview"), trailingIcon: "chevron.right", kind: .primary, grow: true) { openSheet(.preview) }
                    .accessibilityLabel(c("预览主题，填完后可发布", "Preview theme. You can publish once it's filled in").text(lang))
            } else {
                // r2 `R.cta`: one primary action; 保存草稿 / 保存修改 sit in the ⋯ menu and Done, the map in the bar.
                L18TopicEdPill(title: c("下一步", "Next"), kind: .primary, grow: true) { go("step3") }
                    .accessibilityLabel(c("下一步：票务设置", "Next: Ticket settings").text(lang))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        // A VStack sibling under the page: the kit fade lies over the page's last points (it ends in 30 pt padding).
        .cheinBottomFade(overlapping: CheinRadius.s, overlaysContent: true)
        .animation(CheinMotion.pop, value: live)
    }

    private func barTab(_ icon: String, label: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.chein(.title3, weight: .semibold))
                Circle()
                    .fill(on ? CheinColor.textPrimary : Color.clear)
                    .frame(width: 4, height: 4)
            }
            .foregroundStyle(on ? CheinColor.textPrimary : CheinColor.textTertiary)
            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdPress(scale: 0.88))
        .accessibilityLabel(label.text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var undoBar: some View {
        HStack {
            L18Label(copy: undo ?? c("已删除", "Deleted"), style: .footnote, weight: .medium)
            Spacer(minLength: CheinSpace.side)
            L18TopicEdPill(title: c("撤销", "Undo"), kind: .secondary, small: true, haptic: .light) { performUndo() }
        }
        .padding(.leading, CheinSpace.side)
        .padding(.trailing, CheinRadius.xs)
        .padding(.vertical, 4)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .shadow(color: CheinColor.ground.opacity(0.4), radius: 12, x: 0, y: 8)
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs)
    }

    private var publishingMask: some View {
        ZStack {
            CheinColor.ground.opacity(0.55)
                .background(.ultraThinMaterial)
                .ignoresSafeArea()
            VStack(spacing: CheinRadius.xs + 2) {
                ProgressView()
                    .controlSize(.large)
                    .tint(CheinColor.textPrimary)
                L18Label(copy: mode == .edit ? c("保存中...", "Saving...") : c("发布中...", "Publishing..."), style: .body, weight: .bold)
                L18Label(copy: c("正在做内容安全检查", "Running content safety check"), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(.vertical, CheinSpace.titleToContent + 2)
            .padding(.horizontal, CheinSpace.sectionTop)
            .frame(minWidth: 220)
            .background(.thinMaterial, in: CheinRadius.continuous(CheinRadius.l))
            .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.textTertiary, lineWidth: 0.5))
            .l18Pop()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }

    /// step2 shows the story editor inline, styled as a sheet that is already up.
    private var storySheetLike: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(CheinColor.textTertiary)
                .frame(width: 36, height: 5)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinRadius.xs - 2)
                .accessibilityHidden(true)
            storyBody(inline: true)
        }
        .background(
            UnevenRoundedRectangle(topLeadingRadius: CheinRadius.l, topTrailingRadius: CheinRadius.l, style: .continuous)
                .fill(CheinColor.surface)
                .ignoresSafeArea(edges: .bottom)
        )
        .padding(.horizontal, 6)
        .l18TopicRise(0)
    }

    private func storyBody(inline: Bool) -> some View {
        let index = min(storyIndex, max(0, form.chapters.count - 1))
        return VStack(spacing: 0) {
            HStack {
                L18TopicEdGlass(confirm: false, label: L18Copy.close) {
                    if inline { go("normal") } else { closeSheet() }
                }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: form.chapters.indices.contains(index) ? chTitle(form.chapters[index], index) : c("章节", "Chapters"), style: .body, weight: .semibold, align: .center)
                    .lineLimit(1)
                Spacer(minLength: CheinSpace.side)
                L18TopicEdGlass(confirm: true, label: L18Copy.done) {
                    focusBlock = nil
                    if inline {
                        // step2's ✓ is `data-state="normal"`: back to the editor, no toast
                        go("normal")
                    } else {
                        closeSheet()
                        // Live: the story is saved with the route (保存草稿, 发布), not by closing the sheet.
                        if !livePublish { report(c("故事流已保存", "Story flow saved")) }
                    }
                }
            }
            .padding(.horizontal, CheinRadius.m - 2)
            .padding(.bottom, CheinRadius.m - 2)
            ScrollViewReader { proxy in
                ScrollView {
                    if form.chapters.indices.contains(index) {
                        storyFields(index)
                    }
                }
                .scrollDisabled(drag != nil)
                .scrollClipDisabled(drag != nil)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: storyEndTick) { _, _ in
                    withAnimation(CheinMotion.push) { proxy.scrollTo("story-end", anchor: .bottom) }
                }
            }
        }
    }

    private func storyFields(_ index: Int) -> some View {
        let chapter = form.chapters[index]
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                HStack(spacing: 0) {
                    Text(c("草稿", "Draft").text(lang))
                        .foregroundStyle(CheinColor.warning)
                    Text(" · " + (form.saved == "saved" ? c("已存云端", "Saved to cloud") : c("已存本机", "Saved on this device")).text(lang))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .font(.chein(.footnote))
                Spacer(minLength: CheinSpace.side)
                L18TopicEdPill(title: c("预览", "Preview"), icon: "eye", kind: .secondary, small: true) { openSheet(.preview) }
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.bottom, CheinRadius.xs + 2)
            HStack(spacing: 0) {
                storyAdd(c("段落", "Paragraph"), "text.alignleft") { addBlock(index, "text") }
                storyAdd(c("图片", "Image"), "photo") {
                    if livePublish {
                        // Live: the system photo picker; no sample photos.
                        storyReplaceID = nil
                        storyPickChapter = index
                        storyPicking = true
                        return
                    }
                    pickChapter = index
                    pickSel = nil
                    pickSrc = 0
                    openSheet(.image)
                }
                storyAdd(c("音频", "Audio"), "music.note") {
                    if livePublish {
                        // Live: a real file (MP3 / M4A / AAC); no sample clip.
                        storyReplaceID = nil
                        audioPickChapter = index
                        audioPicking = true
                        return
                    }
                    addBlock(index, "audio")
                }
                storyAdd(c("玩法", "Games"), "sparkles") { addBlock(index, "game") }
                storyAdd(c("分支", "Branch"), "arrow.triangle.branch") { addBlock(index, "branch") }
                storyAdd(c("分割线", "Divider"), "minus") { addBlock(index, "divider") }
            }
            .padding(.horizontal, CheinRadius.xs * 2)
            .padding(.bottom, CheinSpace.side + 2)
            Button { cycleCover(index) } label: {
                ZStack(alignment: .topLeading) {
                    Group {
                        if let cover = chapter.cover {
                            CheinPicture(Self.coverAt(cover))
                                .id(cover)
                                .transition(.opacity)
                        } else {
                            CheinColor.secondaryFill
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 180, maxHeight: 180)
                    if chapter.cover == nil {
                        HStack(spacing: CheinRadius.xs) {
                            Image(systemName: "photo")
                            L18Label(copy: c("添加封面", "Add cover"), style: .subhead, weight: .medium, color: CheinColor.textSecondary)
                        }
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 180)
                    }
                    L18Label(copy: c("章节开始", "Chapter start"), style: .caption, weight: .semibold)
                        .padding(.horizontal, CheinRadius.xs + 1)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.xs))
                        .padding(CheinRadius.s)
                }
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
                .animation(CheinMotion.pop, value: chapter.cover)
            }
            .buttonStyle(L18TopicEdPress())
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.bottom, CheinSpace.titleToContent - 2)
            .accessibilityLabel(c(chapter.cover == nil ? "添加封面" : "更换封面", chapter.cover == nil ? "Add cover" : "Change cover").text(lang))
            TextField(c("章节名称", "Chapter name").text(lang), text: chapterTitleBinding(index), prompt: Text.cheinPrompt(c("章节名称", "Chapter name").text(lang)))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.bottom, CheinRadius.xs + 2)
                .accessibilityLabel(c("章节名称", "Chapter name").text(lang))
            TextField(c("开场白：玩家进入本章先看到的话", "Opening line: what players see first when entering this chapter").text(lang), text: chapterStoryBinding(index), prompt: Text.cheinPrompt(c("开场白：玩家进入本章先看到的话", "Opening line: what players see first when entering this chapter").text(lang)), axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(1...)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.bottom, CheinSpace.titleToContent + 2)
                .accessibilityLabel(c("开场白", "Opening line").text(lang))
            VStack(alignment: .leading, spacing: CheinSpace.titleToContent - 2) {
                ForEach(Array(chapter.blocks.enumerated()), id: \.element.id) { bi, block in
                    blockView(index, bi, block)
                        .l18TopicSlot("blk:\(index)", index: bi, count: chapter.blocks.count, id: block.id, grab: block.type != "text", drag: $drag, frames: frames) { from, to, del in
                            dropBlock(chapter: index, from: from, to: to, delete: del)
                        }
                        .transition(.l18TopicInsert)
                }
            }
            .animation(CheinMotion.pop, value: chapter.blocks.map(\.id))
            .padding(.horizontal, CheinSpace.side + 4)
            Button {
                addBlock(index, "text")
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.chein(.subhead, weight: .semibold))
                    L18Label(copy: c("在文末继续写", "Keep writing at the end"), style: .body, weight: .medium)
                }
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(L18TopicEdPress())
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinSpace.titleToContent - 2)
            // 结语 has no field in the topic contract (MP fabu sends none): a live build does not offer it.
            if !livePublish {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L18Label(copy: c("章节结束", "Chapter end"), style: .caption, weight: .semibold, color: CheinColor.textTertiary)
                TextField(c("结语：本章完成时弹窗里的话", "Epilogue: the words in the popup when the chapter completes").text(lang), text: chapterOutroBinding(index), prompt: Text.cheinPrompt(c("结语：本章完成时弹窗里的话", "Epilogue: the words in the popup when the chapter completes").text(lang)), axis: .vertical)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1...)
                    .accessibilityLabel(c("结语", "Epilogue").text(lang))
            }
            .padding(.top, CheinSpace.side + 4)
            .overlay(alignment: .top) {
                Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5)
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinSpace.titleToContent + 2)
            }
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle").font(.chein(.caption))
                L18Label(copy: c("长按图片、音频、玩法、分支或分割线可拖动排序，拖到底部删除", "Long-press images, audio, games, branches or dividers to reorder; drag to bottom to delete"), style: .caption, color: CheinColor.textTertiary)
            }
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.top, CheinSpace.sectionTop - 2)
            Color.clear.frame(height: CheinSpace.cta * 2).id("story-end")
        }
    }

    @ViewBuilder
    private func blockView(_ ci: Int, _ bi: Int, _ block: Block) -> some View {
        if block.type == "text" {
            TextField(bi == 0 ? c("开始撰写…", "Start writing…").text(lang) : c("继续写…", "Keep writing…").text(lang), text: blockTextBinding(ci, bi), prompt: Text.cheinPrompt(bi == 0 ? c("开始撰写…", "Start writing…").text(lang) : c("继续写…", "Keep writing…").text(lang)), axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(1...)
                .focused($focusBlock, equals: block.id)
                .padding(.vertical, 2)
                .background(CheinColor.surface)
                .accessibilityLabel(c("段落", "Paragraph").text(lang))
        } else if block.type == "divider" {
            dashedRule
                .padding(.vertical, CheinRadius.xs + 2)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum - CheinRadius.s)
                .background(CheinColor.surface)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(c("分割线，长按拖动排序，拖到底部删除", "Divider, long-press to reorder, drag to bottom to delete").text(lang))
        } else {
            VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
                L18Label(copy: blockKind(block.type), style: .caption, weight: .semibold, color: CheinColor.textTertiary)
                blockBody(ci, bi, block)
            }
            .padding(CheinRadius.m - 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.secondaryFill.opacity(0.5), in: CheinRadius.continuous(CheinRadius.m))
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.secondaryFill, lineWidth: 0.5))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(c("\(blockKind(block.type).zh)，长按拖动排序，拖到底部删除", "\(blockKind(block.type).en), long-press to reorder, drag to bottom to delete").text(lang))
        }
    }

    private var dashedRule: some View {
        GeometryReader { geo in
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1))
                path.addLine(to: CGPoint(x: geo.size.width, y: 1))
            }
            .stroke(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 2, dash: [8, 8]))
        }
        .frame(height: 2)
    }

    @ViewBuilder
    private func blockBody(_ ci: Int, _ bi: Int, _ block: Block) -> some View {
        switch block.type {
        case "image":
            storyPicture(block)
                .frame(maxWidth: .infinity)
                .frame(height: 190)
                .background(CheinColor.secondaryFill)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .overlay {
                    if block.upload == "uploading" { ProgressView() }
                }
            .accessibilityLabel(c("图片", "Image").text(lang))
            if block.upload == "failed" {
                Button {
                    guard !holdAte else { return }
                    // The picked file is gone: pick it again for this block.
                    if storyFiles[block.id] == nil {
                        storyReplaceID = block.id
                        storyPicking = true
                        return
                    }
                    Task { @MainActor in await uploadStoryPicture(block.id) }
                } label: {
                    L18Label(copy: c("图片上传失败，请重试", "Image upload failed. Try again."), style: .footnote, weight: .medium, color: CheinColor.destructive)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18TopicEdPress())
            }
            // The story contract carries no caption on a picture: a live build does not offer one.
            if !livePublish {
            TextField(c("图片说明（选填）", "Caption (optional)").text(lang), text: blockTextBinding(ci, bi), prompt: Text.cheinPrompt(c("图片说明（选填）", "Caption (optional)").text(lang)), axis: .vertical)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .lineLimit(1...)
                .accessibilityLabel(c("图片说明", "Image caption").text(lang))
            }
        case "audio" where livePublish:
            // Live: the picked file, its upload state; no sample playback.
            HStack(spacing: CheinRadius.xs + 2) {
                L18TopicEdWave(playing: false)
                if block.upload == "uploading" { ProgressView() }
            }
            if block.url.isEmpty, storyFiles[block.id] == nil, block.upload != "uploading" {
                Button {
                    guard !holdAte else { return }
                    storyReplaceID = block.id
                    audioPicking = true
                } label: {
                    L18Label(copy: c("音频未上传", "Audio not uploaded"), style: .footnote, color: CheinColor.textTertiary)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18TopicEdPress())
            } else {
                L18Label(copy: c(block.text, block.text), style: .caption, color: CheinColor.textTertiary)
            }
            if block.upload == "failed", storyFiles[block.id] != nil {
                Button {
                    guard !holdAte else { return }
                    Task { @MainActor in await uploadStoryAudio(block.id) }
                } label: {
                    L18Label(copy: c("音频上传失败，请重试", "Audio upload failed. Try again."), style: .footnote, weight: .medium, color: CheinColor.destructive)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18TopicEdPress())
            }
        case "audio":
            HStack(spacing: CheinRadius.xs + 2) {
                Button {
                    guard !holdAte else { return }
                    form.chapters[ci].blocks[bi].playing.toggle()
                    buzz.play(.light)
                    report(form.chapters[ci].blocks[bi].playing ? c("正在预听", "Previewing") : c("已暂停", "Paused"))
                } label: {
                    Image(systemName: block.playing ? "pause.fill" : "play.fill")
                        .font(.chein(.subhead, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                        .background(CheinColor.primaryFill, in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .buttonStyle(L18TopicEdPress(scale: 0.88))
                .accessibilityLabel(c(block.playing ? "暂停" : "预听音频", block.playing ? "Pause" : "Preview audio").text(lang))
                L18TopicEdWave(playing: block.playing)
                Text("0:32")
                    .font(.chein(.caption).monospacedDigit())
                    .foregroundStyle(CheinColor.textTertiary)
            }
            L18Label(copy: show(block.text.isEmpty ? "音频片段" : block.text), style: .caption, color: CheinColor.textTertiary)
        case "dialogue", "line":
            // Only a saved route brings one (the mini-program offers 对白 with a cast; this page has none): shown as
            // it is and sent back unchanged.
            L18Label(copy: c(block.speaker, block.speaker), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
            L18Label(copy: c(block.text, block.text), style: .subhead)
        case "branch":
            // Tap the card to edit the question and options; the rows show the author's own text.
            Button {
                guard !holdAte else { return }
                beginFork(ci, block.id)
            } label: {
                VStack(alignment: .leading, spacing: CheinRadius.xs + 2) {
                    L18Label(copy: show(block.text.isEmpty ? "写一个问题" : block.text), style: .subhead, weight: .semibold)
                    VStack(spacing: CheinRadius.xs) {
                        ForEach(Array(forkRows(block).enumerated()), id: \.offset) { _, option in
                            L18Label(copy: option, style: .subhead)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, CheinRadius.m - 2)
                                .padding(.vertical, CheinRadius.s - 1)
                                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L18TopicEdPress())
            .accessibilityLabel(c("编辑分支任务", "Edit branch quest").text(lang))
        default:
            let node = form.chapters[ci].nodes.first { $0.name == block.node } ?? form.chapters[ci].nodes.first
            Button {
                guard !holdAte else { return }
                if let node, let ni = form.chapters[ci].nodes.firstIndex(where: { $0.id == node.id }) {
                    beginNodeEdit(ci, ni)
                } else {
                    beginNode(ci)
                }
            } label: {
                HStack(spacing: CheinRadius.s) {
                    stopThumb(node)
                        .frame(width: 52, height: 52)
                        .background(CheinColor.secondaryFill)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: 2) {
                        L18Label(copy: show(node?.name ?? "未命名"), style: .subhead, weight: .semibold)
                        let game = show(node?.game ?? "细节观察")
                        L18Label(copy: c(game.zh + " · 计入完成", game.en + " · Count as completed"), style: .footnote, color: CheinColor.textTertiary)
                    }
                    Spacer(minLength: CheinRadius.xs)
                    Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L18TopicEdPress())
            .accessibilityLabel(c("编辑节点", "Edit stop").text(lang))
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
        case .look: if liveSend != nil { liveLookSheet } else { lookSheet }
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
        case .coverPick: coverPickSheet
        case .wheelDate: wheelDateSheet
        case .fork: forkSheet
        }
    }

    // MARK: sheet chrome

    /// `.topic-template-fabu-sheethd`: glass ✕ (or ‹) on the left, centred title, ✓ / pill / nothing on the right.
    private func sheetHead<Trailing: View>(_ title: CheinCopy, back: Bool = false, onLeading: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 6) {
            L18TopicEdGlass(confirm: false, system: back ? "chevron.left" : "xmark", label: back ? L18Copy.back : L18Copy.close, action: onLeading)
            Spacer(minLength: CheinRadius.xs)
            L18Label(copy: title, style: .body, weight: .semibold, align: .center)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
            Spacer(minLength: CheinRadius.xs)
            trailing()
                .frame(minWidth: CheinHit.minimum, alignment: .trailing)
        }
        .padding(.horizontal, CheinRadius.m - 2)
        .padding(.bottom, CheinRadius.m - 2)
    }

    /// The ✓: dim until ready; an early tap says what is missing.
    private func confirmGlass(ready: Bool = true, missing: CheinCopy = L18Copy.gotIt, action: @escaping () -> Void) -> some View {
        L18TopicEdGlass(confirm: true, label: L18Copy.done, ready: ready) {
            if ready {
                action()
            } else {
                report(missing)
            }
        }
    }

    private func sheetScroll<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.bottom, CheinSpace.sectionTop + CheinSpace.side)
        }
        .scrollDisabled(drag != nil)
        .scrollClipDisabled(drag != nil)
        .scrollDismissesKeyboard(.interactively)
    }

    /// Inset-grouped container (`.topic-template-fabu-group`).
    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
    }

    private func rowLabel(_ title: CheinCopy, required: Bool, sub: CheinCopy?, small: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 0) {
                L18Label(copy: title, style: small ? .footnote : .body, color: small ? CheinColor.textSecondary : CheinColor.textPrimary)
                if required {
                    Text(" *").font(.chein(.body)).foregroundStyle(CheinColor.destructive).accessibilityHidden(true)
                }
            }
            if let sub {
                L18Label(copy: sub, style: .caption, color: CheinColor.textTertiary)
                    .contentTransition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A tappable grouped row with icon, value and chevron.
    private func navRow(icon: String?, title: CheinCopy, sub: CheinCopy? = nil, value: CheinCopy? = nil, valueSet: Bool = false, required: Bool = false, small: Bool = false, danger: Bool = false, chevron: Bool = true, action: @escaping () -> Void) -> some View {
        Button {
            buzz.play(.selection)
            action()
        } label: {
            HStack(spacing: CheinRadius.s) {
                if let icon { L18TopicEdRowIcon(system: icon) }
                if danger {
                    L18Label(copy: title, style: .body, color: CheinColor.destructive)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    rowLabel(title, required: required, sub: sub, small: small)
                }
                if let value {
                    L18Label(copy: value, style: .body, color: valueSet ? CheinColor.textPrimary : CheinColor.textTertiary, align: .trailing)
                        .contentTransition(.opacity)
                }
                if chevron {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s - 1)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 2, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdRowPress())
    }

    private func staticRow<Trailing: View>(icon: String?, title: CheinCopy, sub: CheinCopy? = nil, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: CheinRadius.s) {
            if let icon { L18TopicEdRowIcon(system: icon) }
            rowLabel(title, required: false, sub: sub, small: false)
            trailing()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.s - 1)
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + 2, alignment: .leading)
    }

    private func toggleRow(_ icon: String?, _ title: CheinCopy, sub: CheinCopy? = nil, isOn: Binding<Bool>) -> some View {
        staticRow(icon: icon, title: title, sub: sub) {
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(CheinToggleStyle())
                .accessibilityLabel(title.text(lang))
        }
        .cheinHaptic(.selection, trigger: isOn.wrappedValue)
    }

    private func formField(_ placeholder: CheinCopy, text: Binding<String>) -> some View {
        TextField(placeholder.text(lang), text: text, prompt: Text.cheinPrompt(placeholder.text(lang)))
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum + 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func areaField(_ placeholder: CheinCopy, text: Binding<String>, lines: Int = 3) -> some View {
        TextField(placeholder.text(lang), text: text, prompt: Text.cheinPrompt(placeholder.text(lang)), axis: .vertical)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(lines...)
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.s))
    }

    private func searchField(_ placeholder: CheinCopy, text: Binding<String>) -> some View {
        HStack(spacing: CheinRadius.xs) {
            Image(systemName: "magnifyingglass").font(.chein(.subhead)).foregroundStyle(CheinColor.textTertiary)
            TextField(placeholder.text(lang), text: text, prompt: Text.cheinPrompt(placeholder.text(lang)))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityLabel(placeholder.text(lang))
        }
        .padding(.horizontal, CheinRadius.s)
        .frame(minHeight: CheinHit.minimum - 4)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs)
    }

    private func dangerButton(_ title: CheinCopy, action: @escaping () -> Void) -> some View {
        L18TopicEdPill(title: title, kind: .danger, grow: true, action: action)
            .padding(.horizontal, CheinSpace.side)
    }

    @ViewBuilder
    private func styleBackground(_ style: Int) -> some View {
        switch style % 4 {
        case 1:
            LinearGradient(colors: [CheinColor.primaryFill, CheinColor.warning.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case 2:
            LinearGradient(colors: [CheinColor.textTertiary, CheinColor.ground], startPoint: .top, endPoint: .bottom)
        case 3:
            LinearGradient(colors: [CheinColor.accent.opacity(0.45), CheinColor.destructive.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing)
        default:
            RadialGradient(colors: [CheinColor.accent.opacity(0.5), CheinColor.ground], center: UnitPoint(x: 0.3, y: 0.2), startRadius: 0, endRadius: 260)
        }
    }

    private func styleInk(_ style: Int) -> Color {
        style % 4 == 1 ? CheinColor.primaryText : CheinColor.textPrimary
    }

    // MARK: detail

    private var detailSheet: some View {
        VStack(spacing: 0) {
            sheetHead(c("主题详情", "Theme details"), onLeading: { closeSheet() }) {
                confirmGlass { closeSheet() }
            }
            sheetScroll {
                ZStack(alignment: .topLeading) {
                    CheinColor.secondaryFill
                    if !form.coverV.isEmpty {
                        // The picture fills the preview without setting its height, so large text can grow it.
                        Color.clear.overlay {
                            L18LivePicture(path: form.coverV)
                                .id(form.coverV)
                                .transition(.opacity)
                        }
                    }
                    LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: CheinColor.ground.opacity(0.85), location: 1)], startPoint: .top, endPoint: .bottom)
                    L18Label(copy: c("实时预览", "Live preview"), style: .caption, color: CheinColor.textSecondary)
                        .padding(.horizontal, CheinRadius.xs)
                        .padding(.vertical, 3)
                        .background(CheinColor.ground.opacity(0.5), in: CheinRadius.continuous(CheinRadius.xs))
                        .padding(CheinRadius.s)
                    VStack(alignment: .leading, spacing: 2) {
                        Spacer(minLength: 0)
                        L18Label(copy: show(form.name.isEmpty ? "未命名主题" : form.name), style: .title3, weight: .heavy)
                            .contentTransition(.opacity)
                        Text(show(form.desc.isEmpty ? "主题描述会显示在这里" : form.desc).text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.m - 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
                .frame(minHeight: 180)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.m - 2)
                .animation(CheinMotion.glass, value: form.coverV)
                labeled(c("主题名称", "Theme name")) { formField(c("未命名主题", "Untitled theme"), text: nameBinding) }
                labeled(c("主题描述", "Theme description"), trailing: c("\(form.desc.count)/200", "\(form.desc.count)/200")) {
                    areaField(c("填写主题描述", "Enter theme description"), text: descBinding)
                }
                .id("fabu-desc")
                labeled(c("主题类别", "Theme category"), trailing: form.cats.isEmpty ? c("选择类别", "Choose a category") : c(form.cats.map { catZH($0) }.joined(separator: "、"), form.cats.map { catENName($0) }.joined(separator: ", "))) {
                    L18Flow(spacing: CheinRadius.xs) {
                        ForEach(catOrder, id: \.self) { key in
                            catChip(key)
                        }
                    }
                }
                labeled(c("竖版封面", "Vertical cover"), trailing: !form.coverV.isEmpty ? c("已上传", "Uploaded") : c("上传 3:4", "Upload 3:4")) {
                    HStack(spacing: CheinRadius.xs + 2) {
                        if !form.coverV.isEmpty {
                            coverThumb(form.coverV, wide: false, on: true) {
                                form.coverV = ""
                                buzz.play(.light)
                                report(c("已删除竖版封面", "Vertical cover removed"))
                            }
                            .accessibilityLabel(c("删除竖版封面", "Delete portrait cover").text(lang))
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                        }
                        addTile(width: 90, height: 120) {
                            if usesLiveMedia {
                                startLiveMedia(.topicCover)
                            } else {
                                openSheet(.covers)
                            }
                        }
                            .accessibilityLabel(c(!form.coverV.isEmpty ? "更换竖版封面" : "上传竖版封面", !form.coverV.isEmpty ? "Replace vertical cover" : "Upload vertical cover").text(lang))
                    }
                    .animation(CheinMotion.pop, value: form.coverV)
                }
                labeled(c("横版封面", "Landscape cover"), trailing: c("上传 16:9", "Upload 16:9")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinRadius.xs + 2) {
                            ForEach(Array(form.coversH.enumerated()), id: \.offset) { index, path in
                                coverThumb(path, wide: true, on: false) {
                                    if form.coversH.indices.contains(index) { form.coversH.remove(at: index) }
                                    buzz.play(.light)
                                }
                                .accessibilityLabel(c("删除横版封面 \(index + 1)", "Delete landscape cover \(index + 1)").text(lang))
                                .transition(.scale(scale: 0.8).combined(with: .opacity))
                            }
                            addTile(width: 160, height: 90) {
                                if usesLiveMedia {
                                    guard form.coversH.count < 9 else {
                                        report(c("横版封面最多 9 张", "Up to 9 landscape covers"))
                                        return
                                    }
                                    startLiveMedia(.topicGallery)
                                    return
                                }
                                form.coversH.append(Self.coverAt(form.coversH.count + 3))
                                markDirty()
                                report(c("已上传横版封面", "Landscape cover uploaded"))
                            }
                            .accessibilityLabel(c(form.coversH.isEmpty ? "上传横版封面" : "继续上传横版封面", form.coversH.isEmpty ? "Upload landscape cover" : "Upload another landscape cover").text(lang))
                        }
                        .animation(CheinMotion.pop, value: form.coversH)
                    }
                }
                // 主题配乐, 伏笔 and 可玩时段 are samples with no field the page sends: not offered in a live build.
                // 画面风格 is live (look) when the stored look is one the page can show.
                if livePublish, let look = liveLook {
                    group {
                        navRow(icon: "sparkles", title: c("画面风格", "Visual style"), value: liveLookValue(look), valueSet: true) { openSheet(.look) }
                    }
                    .padding(.bottom, CheinSpace.titleToContent - 2)
                }
                if !livePublish {
                group {
                    navRow(icon: "music.note", title: c("主题配乐", "Theme soundtrack"), value: show(form.audio.isEmpty ? "未上传" : form.audio), valueSet: !form.audio.isEmpty) { toggleAudio() }
                    L18TopicEdSeparator()
                    navRow(icon: "sparkles", title: c("画面风格", "Visual style"), value: styleName(form.lookStyle), valueSet: true) { openSheet(.look) }
                    L18TopicEdSeparator()
                    navRow(icon: "star", title: c("伏笔", "Foreshadowing"), value: show(form.foreshadow.isEmpty ? "添加" : form.foreshadow), valueSet: !form.foreshadow.isEmpty) { toggleForeshadow() }
                    L18TopicEdSeparator()
                    navRow(icon: "clock", title: c("可玩时段", "Play window"), value: Self.hours[form.hours].0) { menu = .hours }
                }
                .padding(.bottom, CheinSpace.titleToContent - 2)
                }
                // 剧情详情 has no field the page sends (no plain-text theme story): not offered in a live build.
                if !livePublish {
                labeled(c("剧情详情", "Story details")) {
                    areaField(c("写下这个主题的故事…", "Write the story of this theme…"), text: plotBinding)
                }
                labeled(c("通关条件", "Clear conditions")) {
                    segment([c("完成全部节点", "Complete all nodes"), c("完成大部分节点", "Complete most nodes")], selected: form.passRule == "all" ? 0 : 1) {
                        form.passRule = $0 == 0 ? "all" : "most"
                        markDirty()
                    }
                }
                } else if let rule = liveClearRule {
                    // Live 通关条件 (completeRuleJson): city routes, and only when the stored rule is one the page can show.
                    liveClearSection(rule)
                }
                group {
                    if !livePublish {
                        toggleRow("square.and.arrow.up", c("发布到创意广场", "Publish to Creative Plaza"), isOn: squareBinding)
                        L18TopicEdSeparator()
                    }
                    if liveSend == nil || L18ClubEntry.showsRow(liveCreation, owned: liveClubs, pass: passRoute) {
                        navRow(icon: "person.2", title: c("归属俱乐部", "Owning club"), value: liveSend != nil ? liveClubValue : show(form.club.isEmpty ? "未选择" : form.club), valueSet: !form.club.isEmpty) {
                            guard !stopsLockedEdit() else { return }
                            if liveSend != nil { liveTapClubRow() } else { menu = .clubs }
                        }
                    }
                    // 线索与物品 is a sample with no field the page sends: not offered in a live build.
                    if !livePublish {
                        L18TopicEdSeparator()
                        navRow(
                            icon: "gift",
                            title: c("线索与物品", "Clues and items"),
                            sub: form.saved.isEmpty ? c("保存为主题后，才能在这里添加线索与物品。", "Save as a theme to add clues and items here.") : nil
                        ) {
                            if form.saved.isEmpty { saveDraft() } else { report(c("线索与物品：已有 2 条线索", "Clues and items: 2 clues so far")) }
                        }
                    }
                }
                .padding(.bottom, CheinRadius.s)
                group {
                    navRow(icon: nil, title: c("清空本地草稿", "Clear local drafts"), danger: true, chevron: false) { askClear() }
                }
            }
        }
    }

    // MARK: live data (L18PublishData)

    private var catOrder: [String] {
        guard let liveCats else { return Self.catOrder }
        return liveCats.map { String($0.id) }
    }

    private func catZH(_ key: String) -> String {
        if let liveCats { return liveCats.first(where: { String($0.id) == key })?.name ?? key }
        return Self.catName[key] ?? key
    }

    private func catENName(_ key: String) -> String {
        if let liveCats { return liveCats.first(where: { String($0.id) == key })?.name ?? key }
        return Self.catEn[key] ?? key
    }

    /// Live publish entry: signed-out viewers get the prototype's signed-out state (deferred sign-in, as the
    /// old screen's gate); signed-in viewers get the server's topic categories (`api/category/list` type 1).
    private func loadLive() async {
        guard mode == .publish || editTopicID != nil, state == "normal", let data = CheinData.resolve(L18PublishData.self) else { return }
        guard data.l18SignedIn else {
            // Back to this state after signing in; the route is read then.
            if live != "signed-out" { signInResume = live }
            live = "signed-out"
            return
        }
        if liveSend == nil { liveSend = L18TopicLive(data: data, topicID: editTopicID) }
        // Only an answered list may drop a stored category; a failed read keeps the route's own.
        let answer: CheinLoad<[L18PublishOption]> = await data.l18Options(.topicCategories)
        if let rows: [L18PublishOption] = L18TopicCats.answered(answer) {
            liveCats = rows
            let keys: [String] = rows.map { String($0.id) }
            form.cats = form.cats.filter { keys.contains($0) }
        } else if liveCats == nil {
            liveCats = []
        }
        // Back from a pushed page: the route stays as edited; only clubs, registration and templates are read again.
        if L18TopicSend.routeLoaded(liveRouteKey, account: data.l18AccountKey, topicID: editTopicID) {
            if let sender = liveSend { liveIdentity = await sender.readIdentity() }
            await liveLoadClubs(data)
            await checkTemplates()
            return
        }
        await liveLoadRoute(data)
    }

    /// 发布主题 with live data: covers are real uploads (the sample cover sheet is the prototype only).
    private var usesLiveMedia: Bool {
        (mode == .publish || editTopicID != nil) && CheinData.resolve(L18PublishData.self) != nil
    }

    private func startLiveMedia(_ use: L18ImageUse) {
        guard !mediaUploading else {
            report(c("正在上传，请稍候", "Uploading. One moment"))
            return
        }
        mediaUse = use
        mediaPicking = true
    }

    /// Loads the picked photo and uploads it through `l18UploadImage` (3:4 cover / 16:9 gallery).
    private func uploadLiveMedia(_ item: PhotosPickerItem) async {
        guard let data = CheinData.resolve(L18PublishData.self), !mediaUploading else { return }
        let raw: Data? = try? await item.loadTransferable(type: Data.self)
        guard let raw, !raw.isEmpty else {
            buzz.play(.warning)
            report(c("这张照片读取失败，请换一张", "Couldn't read that photo. Try another one"))
            return
        }
        let use: L18ImageUse = mediaUse
        mediaUploading = true
        report(c("正在上传…", "Uploading…"))
        let result: L18CoverUploadResult = await data.l18UploadImage(raw, use: use)
        mediaUploading = false
        switch result {
        case .uploaded(let url):
            if use == .topicCover {
                withAnimation(CheinMotion.pop) { form.coverV = url }
                report(c("已上传竖版封面", "Portrait cover uploaded"))
            } else {
                withAnimation(CheinMotion.pop) { form.coversH.append(url) }
                report(c("已上传横版封面", "Landscape cover uploaded"))
            }
            markDirty()
            buzz.play(.selection)
        case .signedOut:
            signInResume = live
            live = "signed-out"
        case .unavailable:
            buzz.play(.warning)
            report(c("当前账号暂不能上传主题封面", "This account can't upload theme covers yet"))
        case .locked:
            buzz.play(.warning)
            report(c("上传结果未确认，请稍后再试", "The upload result isn't confirmed. Try again later"))
        case .failed(let message):
            buzz.play(.warning)
            report(L18Reason.words(message, else: c("封面上传失败，请重试", "Cover upload failed. Try again")))
        }
    }

    /// The form in the project editor's wire shape (`L18TopicDraft`).
    private func liveTopicDraft() -> L18TopicDraft {
        let catIDs: [Int] = form.cats.compactMap { Int($0) }
        let cover: String = form.coverV
        let coverURL: String? = L18TopicSend.isStoredPicture(cover) ? cover : nil
        // Stops, story blocks and tickets: L18TopicStoryWire.swift (the page lists what can't be sent before this runs).
        let free: Bool = form.playMode == 2
        let ids: [String] = form.chapters.map { $0.id }
        let chapters: [L18TopicChapter] = form.chapters.enumerated().map { L18TopicWire.chapter($0.element, index: $0.offset, freeExplore: free, chapterIDs: ids) }
        // A 通行证 route sends no tickets (typed ones stay in the draft).
        let pass: Bool = passRoute
        let tickets: [L18TopicTicket] = pass ? [] : form.tickets.map { L18TopicWire.ticket($0, freeExplore: free) }
        var draft = L18TopicDraft(
            name: form.name.trimmingCharacters(in: .whitespacesAndNewlines),
            about: form.desc.trimmingCharacters(in: .whitespacesAndNewlines),
            categoryIDs: catIDs,
            coverURL: coverURL,
            freeExplore: form.playMode == 2,
            start: form.startDate,
            end: form.endDate,
            recruitDeadline: pass ? "" : form.recruitDate,
            chapters: chapters,
            tickets: tickets,
            galleryURLs: form.coversH.filter { L18TopicSend.isStoredPicture($0) }
        )
        draft.pass = pass
        return draft
    }

    private func applyTopicSubmit(_ result: L18TopicSubmitResult) {
        switch result {
        case .review:
            form.saved = "saved"
            live = "review"
            buzz.play(.success)
            report(c("已提交审核", "Submitted for review"))
            return
        case .signedOut:
            signInResume = "step3"
            live = "signed-out"
            return
        case .invalid(let missing):
            let list: String = missing.isEmpty ? "主题信息" : missing.joined(separator: "、")
            liveFail = c("还需要补全：\(list)。已填写的内容会保留。", "Some fields still need work: \(list). What you've entered is kept.")
        case .blocked(let message):
            if let message, !message.isEmpty {
                liveFail = c(message, message)
            } else {
                liveFail = c("当前账号暂时不能发布主题。", "This account can't publish themes right now.")
            }
        case .failed(let message):
            if let message, !message.isEmpty {
                liveFail = c(message, message)
            } else {
                liveFail = c("主题没有提交成功，已填写的内容会保留。", "The theme wasn't submitted. What you've entered is kept.")
            }
        case .unknown:
            liveFail = c("提交结果暂未确认，请稍后在我的项目查看，不要重复提交。", "We couldn't confirm the result yet. Check My projects shortly; don't submit again.")
        }
        buzz.play(.warning)
        live = "failed"
    }

    private func catChip(_ key: String) -> some View {
        let on = form.cats.contains(key)
        return Button { toggleCat(key) } label: {
            HStack(spacing: 6) {
                if liveCats == nil {
                    CheinPicture("topic-template/cat/" + key + ".png", mode: .fit)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                }
                L18Label(copy: c(catZH(key), catENName(key)), style: .footnote, weight: on ? .semibold : .medium, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
            }
            .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.leading, 6)
            .padding(.trailing, CheinRadius.s)
            .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
            .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
            .animation(CheinMotion.pop, value: on)
        }
        .buttonStyle(L18TopicEdPress(scale: 0.94))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func addTile(width: CGFloat, height: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(width: width, height: height)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        }
        .buttonStyle(L18TopicEdPress(scale: 0.95))
    }

    private var coversSheet: some View {
        VStack(spacing: 0) {
            sheetHead(c("选择竖版封面", "Choose a portrait cover"), back: true, onLeading: { openSheet(.detail) }) {
                EmptyView()
            }
            sheetScroll {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                    ForEach(Array(Self.covers.enumerated()), id: \.offset) { index, path in
                        let on = form.coverV == path
                        Button { pickCover(path) } label: {
                            CheinPicture(path)
                                .frame(maxWidth: .infinity)
                                .frame(height: 150)
                                .background(CheinColor.secondaryFill)
                                .clipShape(CheinRadius.continuous(CheinRadius.s))
                                .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 3))
                                .contentShape(CheinRadius.continuous(CheinRadius.s))
                        }
                        .buttonStyle(L18TopicEdPress(scale: 0.95))
                        .accessibilityLabel(c("选用这张封面", "Use this cover").text(lang))
                        .accessibilityAddTraits(on ? .isSelected : [])
                        .l18TopicRise(index)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L18TopicEdPill(title: c("从相册选择", "Choose from Photos"), icon: "camera", kind: .secondary, grow: true) {
                    if mode == .publish {
                        openCoverPick()
                    } else {
                        let current = Self.covers.firstIndex(of: form.coverV) ?? -1
                        pickCover(Self.coverAt(current + 4))
                    }
                }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.m - 2)
            }
        }
    }

    // MARK: mode

    private var modeSheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            sheetHead(c("主题模式", "Theme mode"), onLeading: { closeSheet() }) { EmptyView() }
            L18Label(copy: c("这个主题怎么玩？", "How do you play this theme?"), style: .title2, weight: .bold, align: .center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.m - 2)
            modeOption(1, icon: "flag", c("城市定向", "City Orienteering"), c("按章节剧情一站站推进，适合重剧本路线", "Advances chapter by chapter, story stop by stop. Great for story-heavy routes"))
            modeOption(2, icon: "safari", c("自由探索", "Free Explore"), c("先摆点，玩家自由决定顺序，商家可承接", "Place the spots first; players choose the order and merchants can take them on"))
            if !form.chapters.isEmpty && modePick != form.playMode {
                L18Label(copy: c("切换模式会保留章节与节点，剧情与玩法设置按新模式重新检查。", "Switching modes keeps chapters and nodes. Story and gameplay settings are rechecked for the new mode."), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.titleToContent)
                    .padding(.bottom, CheinRadius.xs + 2)
                    .transition(.l18TopicInsert)
            }
            L18TopicEdPill(title: c("使用此模式", "Use this mode"), kind: .primary, grow: true) {
                let changed = form.playMode != modePick
                withAnimation(CheinMotion.pop) { form.playMode = modePick }
                closeSheet()
                if changed {
                    markDirty()
                    report(modePick == 2 ? c("已切换为自由探索", "Switched to Free Explore") : c("已切换为城市定向", "Switched to City Orienteering"))
                }
            }
            .accessibilityLabel(c("确认创作模式", "Confirm creation mode").text(lang))
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 6)
            .padding(.bottom, CheinSpace.sectionTop)
            Spacer(minLength: 0)
        }
        .animation(CheinMotion.pop, value: modePick)
    }

    private func modeOption(_ value: Int, icon: String, _ title: CheinCopy, _ detail: CheinCopy) -> some View {
        let on = modePick == value
        return Button {
            modePick = value
            buzz.play(.selection)
        } label: {
            HStack(alignment: .center, spacing: CheinRadius.s) {
                Image(systemName: icon)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                    .background(CheinColor.secondaryFill, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    L18Label(copy: title, style: .body, weight: .semibold)
                    L18Label(copy: detail, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "checkmark")
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .opacity(on ? 1 : 0)
                    .scaleEffect(on ? 1 : 0.6)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? CheinColor.secondaryFill : CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 1.5))
            .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L18TopicEdPress())
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.xs + 2)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: cast

    private var castSheet: some View {
        VStack(spacing: 0) {
            sheetHead(c("角色", "Role"), onLeading: { closeSheet() }) {
                confirmGlass { closeSheet() }
            }
            sheetScroll {
                group {
                    toggleRow("pencil", c("玩家起名", "Player names it"), sub: c("开局时玩家给自己起一个名字", "Players pick a name for themselves at round start"), isOn: castNamedBinding)
                }
                .padding(.bottom, CheinSpace.titleToContent - 2)
                labeled(c("玩家身份", "Player identity")) {
                    VStack(spacing: CheinRadius.s) {
                        ForEach(Array(form.idents.enumerated()), id: \.element.id) { index, ident in
                            identRow(index, ident)
                                .l18TopicSlot("ident", index: index, count: form.idents.count, id: ident.id, drag: $drag, frames: frames) { from, to, del in
                                    dropIdent(from: from, to: to, delete: del)
                                }
                                .transition(.l18TopicInsert)
                        }
                    }
                    .animation(CheinMotion.pop, value: form.idents.map(\.id))
                    L18TopicEdPill(title: c("添加身份", "Add identity"), icon: "plus", kind: .secondary, small: true, grow: true) {
                        withAnimation(CheinMotion.pop) { form.idents.append(Ident(id: nid("i"), name: "", note: "")) }
                        markDirty()
                    }
                    .padding(.top, 4)
                }
                labeled(c("角色", "Role"), trailing: c("\(form.cast.count) 位 · 长按拖动排序", "\(form.cast.count) \(form.cast.count == 1 ? "person" : "people") · Long-press to reorder")) {
                    VStack(spacing: 0) {
                        ForEach(Array(form.cast.enumerated()), id: \.element.id) { index, role in
                            VStack(spacing: 0) {
                                if index > 0 { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
                                roleRow(index, role)
                            }
                            .background(CheinColor.ground)
                            .l18TopicSlot("role", index: index, count: form.cast.count, id: role.id, drag: $drag, frames: frames) { from, to, del in
                                dropRole(from: from, to: to, delete: del)
                            }
                            .transition(.l18TopicInsert)
                        }
                    }
                    .animation(CheinMotion.pop, value: form.cast.map(\.id))
                    L18TopicEdPill(title: c("添加角色", "Add character"), icon: "plus", kind: .secondary, small: true, grow: true) { beginRole(-1) }
                        .padding(.top, CheinRadius.xs + 2)
                }
            }
        }
    }

    private func identRow(_ index: Int, _ ident: Ident) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
            Image(systemName: "line.3.horizontal")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(width: 22, height: CheinHit.minimum + 4)
                .accessibilityHidden(true)
            VStack(spacing: CheinRadius.xs) {
                formField(c("身份，如：记者", "Identity, e.g. Reporter"), text: identNameBinding(index))
                    .accessibilityLabel(c("第 \(index + 1) 个身份", "Identity \(index + 1)").text(lang))
                areaField(c("一句话：来做什么", "One line: what to come for"), text: identNoteBinding(index), lines: 1)
                    .accessibilityLabel(c("第 \(index + 1) 个身份的说明", "What identity \(index + 1) comes to do").text(lang))
            }
        }
        .background(CheinColor.ground)
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(c("第 \(index + 1) 个身份，长按拖动，拖到底部删除", "Identity \(index + 1), long-press to drag, drag to bottom to delete").text(lang))
    }

    private func roleRow(_ index: Int, _ role: Role) -> some View {
        HStack(spacing: CheinRadius.s) {
            face(role, size: CheinHit.minimum - 4, style: .subhead)
            Button {
                guard !holdAte else { return }
                beginRole(index)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    L18Label(copy: show(role.name.isEmpty ? "未命名角色" : role.name), style: .body, weight: .medium)
                    L18Label(copy: show(role.identity.isEmpty ? "还没有身份" : role.identity), style: .caption, color: CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L18TopicEdPress())
            .accessibilityLabel(c("编辑\(role.name)，长按拖动，拖到底部删除", "Edit \(Self.english[role.name] ?? role.name), long-press to drag, drag to bottom to delete").text(lang))
            Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
        }
        .padding(.vertical, CheinRadius.xs + 2)
    }

    private var roleSheet: some View {
        let role = roleEdit ?? Role(id: "r-new", name: "", identity: "", color: 0, low: "", mid: "", high: "")
        let named = !role.name.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(spacing: 0) {
            sheetHead(roleIndex < 0 ? c("添加角色", "Add character") : c("编辑角色", "Edit character"), onLeading: { openSheet(.cast) }) {
                confirmGlass(ready: named, missing: c("请填写名字", "Enter a name")) { saveRole() }
            }
            sheetScroll {
                Button {
                    if var edit = roleEdit {
                        edit.color = (edit.color + 1) % Self.face.count
                        withAnimation(CheinMotion.pop) { roleEdit = edit }
                        buzz.play(.selection)
                    }
                } label: {
                    face(role, size: 72, style: .title1)
                }
                .buttonStyle(L18TopicEdPress(scale: 0.92))
                .frame(maxWidth: .infinity)
                .padding(.bottom, CheinRadius.s)
                .accessibilityLabel(c("上传头像", "Upload avatar").text(lang))
                labeled(c("名字", "Name")) { formField(c("苏禾", "Su He"), text: roleNameBinding) }
                labeled(c("一句话身份", "One-line identity")) {
                    areaField(c("主唱，三年前先走的人", "Lead singer, the one who left three years ago"), text: roleIdentityBinding, lines: 1)
                }
                labeled(c("声音", "Sound")) {
                    HStack(spacing: CheinRadius.xs) {
                        L18TopicEdPill(title: c("试听", "Preview audio"), kind: .secondary, small: true) { report(c("正在试听：温柔女声", "Previewing: Gentle female voice")) }
                        L18TopicEdPill(title: c("用自己的声音录", "Record in your own voice"), kind: .secondary, small: true) { report(c("录音中，点一下停止", "Recording, tap to stop")) }
                    }
                }
                labeled(c("颜色", "Color")) {
                    HStack(spacing: CheinRadius.xs + 2) {
                        ForEach(Self.face.indices, id: \.self) { index in
                            Button {
                                withAnimation(CheinMotion.pop) { roleEdit?.color = index }
                                buzz.play(.selection)
                            } label: {
                                CheinRadius.continuous(CheinRadius.m)
                                    .fill(Self.face[index])
                                    .frame(width: 36, height: 36)
                                    .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(role.color == index ? CheinColor.textPrimary : Color.clear, lineWidth: 2))
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L18TopicEdPress(scale: 0.88))
                            .accessibilityLabel(c("颜色 \(index + 1)", "Color \(index + 1)").text(lang))
                            .accessibilityAddTraits(role.color == index ? .isSelected : [])
                        }
                    }
                }
                labeled(c("结局台词", "Ending lines")) {
                    VStack(spacing: CheinRadius.xs) {
                        areaField(c("你走吧，别回头。", "Go on, don't look back."), text: roleLine(\.low), lines: 1)
                            .accessibilityLabel(c("信任低时的结局台词", "Ending lines for low trust").text(lang))
                        areaField(c("下次再一起唱吧。", "Let's sing together next time."), text: roleLine(\.mid), lines: 1)
                            .accessibilityLabel(c("信任中等时的结局台词", "Ending lines for medium trust").text(lang))
                        areaField(c("谢谢你今晚来了。", "Thanks for coming tonight."), text: roleLine(\.high), lines: 1)
                            .accessibilityLabel(c("信任高时的结局台词", "Ending lines for high trust").text(lang))
                    }
                    L18Label(copy: c("依次为 信任低 / 信任中 / 信任高", "In order: low trust / medium trust / high trust"), style: .caption, color: CheinColor.textTertiary)
                        .padding(.top, 6)
                }
                if roleIndex >= 0 {
                    dangerButton(c("删除角色", "Delete role")) { askDeleteRole() }
                }
            }
        }
    }

    // MARK: look

    private var lookSheet: some View {
        VStack(spacing: 0) {
            sheetHead(c("画面风格", "Visual style"), onLeading: { dismissCover() }) {
                confirmGlass { closeSheet() }
            }
            sheetScroll {
                ZStack(alignment: .bottomLeading) {
                    styleBackground(form.lookStyle)
                    L18Label(copy: c("永嘉路改名之前叫什么？", "What was Yongjia Road called before it was renamed?"), style: .body, weight: .bold, color: styleInk(form.lookStyle))
                        .padding(.horizontal, CheinRadius.m - 2)
                        .padding(.bottom, CheinRadius.s)
                    Circle()
                        .fill(Self.paletteColor[form.lookPalette % Self.paletteColor.count])
                        .frame(width: 22, height: 22)
                        .padding(CheinRadius.m - 2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                .frame(height: 120)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent - 2)
                .animation(CheinMotion.glass, value: form.lookStyle)
                .animation(CheinMotion.glass, value: form.lookPalette)
                labeled(c("一键预设", "One-tap preset")) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3), spacing: CheinRadius.xs) {
                        ForEach(Self.presets, id: \.id) { preset in
                            presetTile(preset)
                        }
                    }
                }
                labeled(c("风格", "Style")) {
                    segment(Self.styleNames, selected: form.lookStyle, label: { c("选择\($0.zh)风格", "Choose the \($0.en) style") }) {
                        form.lookStyle = $0
                        form.lookPreset = ""
                        markDirty()
                    }
                }
                labeled(c("配色", "Colors")) {
                    HStack(spacing: CheinRadius.xs + 2) {
                        ForEach(Self.paletteNames.indices, id: \.self) { index in
                            Button {
                                form.lookPalette = index
                                form.lookPreset = ""
                                markDirty()
                                buzz.play(.selection)
                            } label: {
                                VStack(spacing: 4) {
                                    CheinRadius.continuous(CheinRadius.m)
                                        .fill(Self.paletteColor[index % Self.paletteColor.count])
                                        .frame(width: 36, height: 36)
                                        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(form.lookPalette == index ? CheinColor.textPrimary : Color.clear, lineWidth: 2))
                                    L18Label(copy: c(Self.paletteNames[index].0, Self.paletteNames[index].1), style: .caption, color: form.lookPalette == index ? CheinColor.textPrimary : CheinColor.textSecondary, align: .center)
                                }
                                .frame(minWidth: CheinHit.minimum)
                            }
                            .buttonStyle(L18TopicEdPress(scale: 0.9))
                            .accessibilityLabel(c("配色：\(Self.paletteNames[index].0)", "Colors: \(Self.paletteNames[index].1)").text(lang))
                            .accessibilityAddTraits(form.lookPalette == index ? .isSelected : [])
                        }
                    }
                    .animation(CheinMotion.pop, value: form.lookPalette)
                }
                group {
                    navRow(icon: "gearshape", title: c("高级", "Advanced"), sub: c("字体、文字动效、转场、天气与时段", "Fonts, text motion, transitions, weather and time of day")) {
                        report(c("高级外观设置：跟随风格", "Advanced appearance: follow style"))
                    }
                }
            }
        }
    }

    private func presetTile(_ preset: Preset) -> some View {
        let on = form.lookPreset == preset.id
        return Button {
            form.lookPreset = preset.id
            form.lookStyle = preset.style
            form.lookPalette = preset.palette
            markDirty()
            buzz.play(.selection)
            report(c("已套用「\(preset.name)」", "Applied “\(preset.en)”"))
        } label: {
            ZStack(alignment: .bottomLeading) {
                styleBackground(preset.style)
                HStack(spacing: 5) {
                    Circle().fill(Self.paletteColor[preset.palette % Self.paletteColor.count]).frame(width: 10, height: 10)
                    L18Label(copy: c(preset.name, preset.en), style: .footnote, weight: .semibold, color: styleInk(preset.style))
                }
                .padding(CheinRadius.xs)
            }
            .frame(height: 72)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 2))
            .animation(CheinMotion.pop, value: on)
        }
        .buttonStyle(L18TopicEdPress(scale: 0.95))
        .accessibilityLabel(c("套用预设\(preset.name)", "Apply preset \(preset.en)").text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: chapter

    private var chapterSheet: some View {
        let chapter = chapterEdit ?? Chapter.fresh(id: "ch-new", title: "")
        return VStack(spacing: 0) {
            sheetHead(
                chapterEditIndex < 0 ? (chapter.opening ? c("添加序章", "Add prologue") : c("添加章节", "Add chapter")) : c("编辑章节", "Edit chapter"),
                onLeading: { closeSheet() }
            ) {
                confirmGlass { saveChapter() }
            }
            sheetScroll {
                labeled(c("章节名称", "Chapter name")) { formField(c("章节名称", "Chapter name"), text: editTitle) }
                labeled(c("章节奖励", "Chapter rewards"), trailing: c("选填", "Optional")) {
                    areaField(c("选填", "Optional"), text: editReward, lines: 1)
                        .accessibilityLabel(c("章节奖励", "Chapter rewards").text(lang))
                }
                labeled(c("章节剧情", "Chapter story"), trailing: c("选填", "Optional")) {
                    areaField(c("这一章讲什么？（选填）", "What is this chapter about? (optional)"), text: editStory)
                }
                // 完成要求 and 由工作人员开幕 have no chapter field the page sends: not offered in a live build.
                if !livePublish {
                labeled(c("完成要求", "Completion requirements")) {
                    segment([c("全部完成", "All complete"), c("至少完成几站", "Minimum stops to complete")], selected: chapter.need == "all" ? 0 : 1) { pick in
                        withAnimation(CheinMotion.pop) { chapterEdit?.need = pick == 0 ? "all" : "min" }
                    }
                    if chapter.need == "min" {
                        HStack {
                            L18Label(copy: c("至少完成的站数", "Minimum stops completed"), style: .footnote, color: CheinColor.textSecondary)
                            Spacer(minLength: CheinSpace.side)
                            stepper(chapter.minStops, text: c("\(chapter.minStops) 站", "\(chapter.minStops) \(chapter.minStops == 1 ? "stop" : "stops")"), range: 1...max(1, chapter.nodes.isEmpty ? 9 : chapter.nodes.count)) { chapterEdit?.minStops = $0 }
                        }
                        .padding(.top, CheinRadius.xs + 2)
                        .transition(.l18TopicInsert)
                    }
                }
                }
                group {
                    if !livePublish {
                        toggleRow(
                            "person",
                            c("由工作人员开幕", "Opened by staff"),
                            sub: chapter.hostUnlock ? c("工作人员确认后，队伍才能开始本章", "The team can start this chapter once staff confirm") : c("本章开始即可进行", "Available from the start of this chapter"),
                            isOn: editFlag(\.hostUnlock)
                        )
                        L18TopicEdSeparator()
                    }
                    toggleRow("flag", c("设为结局", "Set as ending"), isOn: editFlag(\.ending))
                    // 章节音频 is a sample with no field the page sends: not offered in a live build (story-flow audio is real).
                    if !livePublish {
                        L18TopicEdSeparator()
                        navRow(icon: "music.note", title: c("章节音频", "Chapter audio"), value: chapter.audio ? c("章节音频 · 48″", "Chapter audio · 48″") : c("添加音频", "Add audio"), valueSet: chapter.audio) {
                            chapterEdit?.audio.toggle()
                            report((chapterEdit?.audio ?? false) ? c("已添加章节音频", "Chapter audio added") : c("已移除", "Removed"))
                        }
                    }
                }
                .padding(.bottom, CheinRadius.s)
                if chapterEditIndex >= 0 {
                    dangerButton(c("删除章节", "Delete chapter")) { askDeleteChapter() }
                }
            }
        }
    }

    // MARK: node

    private var nodeSheet: some View {
        let node = nodeEdit ?? Stop(id: "n-new", name: "", addr: "", game: "", desc: "", visit: 0, radius: 300, photos: 0)
        let named = !node.name.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(spacing: 0) {
            sheetHead(nodeIndex < 0 ? c("新建节点", "New node") : c("编辑节点", "Edit stop"), onLeading: { closeSheet() }) {
                confirmGlass(ready: named, missing: c("请填写节点名称", "Enter a node name")) { saveNode() }
            }
            sheetScroll {
                labeled(c("名称", "Name")) {
                    formField(c("给这个节点起个名字", "Name this stop"), text: nodeNameBinding)
                        .accessibilityLabel(c("名称", "Name").text(lang))
                }
                group {
                    navRow(icon: "mappin", title: c("地点", "Place"), value: show(node.addr.isEmpty ? "选择地点" : node.addr), valueSet: !node.addr.isEmpty) {
                        nodeDirect = false
                        locQuery = ""
                        openSheet(.loc)
                    }
                    L18TopicEdSeparator()
                    navRow(icon: "sparkles", title: c("玩法", "Games"), value: node.templateID.flatMap { templateChecks[$0] } == .missing ? c("模板不可用", "Template unavailable") : show(node.game.isEmpty ? "选择玩法模板" : node.game), valueSet: !node.game.isEmpty) {
                        gameQuery = ""
                        openSheet(.games)
                    }
                }
                .padding(.bottom, CheinRadius.s)
                if !livePublish, let game = Self.games.first(where: { $0.title == node.game }) {
                    Button { openSheet(.games) } label: {
                        gameLine(game, on: false, mark: nil)
                    }
                    .buttonStyle(L18TopicEdRowPress())
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
                    .transition(.l18TopicInsert)
                }
                if livePublish {
                    labeled(c("照片", "Photos"), trailing: c("\(node.photoURL == nil ? 0 : 1) / 1", "\(node.photoURL == nil ? 0 : 1) / 1")) {
                        liveStopPhoto(node)
                    }
                } else {
                labeled(c("照片", "Photos"), trailing: c("\(node.photos) / 9", "\(node.photos) / 9")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinRadius.xs + 2) {
                            ForEach(0..<node.photos, id: \.self) { index in
                                ZStack(alignment: .topTrailing) {
                                    CheinPicture(Self.coverAt(index + 2))
                                        .frame(width: 72, height: 72)
                                        .background(CheinColor.secondaryFill)
                                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                                    Button {
                                        withAnimation(CheinMotion.pop) { nodeEdit?.photos = max(0, (nodeEdit?.photos ?? 1) - 1) }
                                        buzz.play(.light)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.chein(.caption, weight: .bold))
                                            .foregroundStyle(CheinColor.textPrimary)
                                            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                                            .background(CheinColor.ground.opacity(0.6), in: Circle())
                                            .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                                            .padding(4)
                                    }
                                    .buttonStyle(L18TopicEdPress(scale: 0.88))
                                    .accessibilityLabel(c("删除节点照片 \(index + 1)", "Delete stop photo \(index + 1)").text(lang))
                                }
                                .transition(.scale(scale: 0.8).combined(with: .opacity))
                            }
                            addTile(width: 72, height: 72) {
                                guard var edit = nodeEdit else { return }
                                if edit.photos >= 9 {
                                    buzz.play(.warning)
                                    report(c("每个节点最多9张", "Up to 9 per node"))
                                    return
                                }
                                edit.photos += 1
                                withAnimation(CheinMotion.pop) { nodeEdit = edit }
                            }
                            .accessibilityLabel(c("添加节点照片", "Add stop photo").text(lang))
                        }
                    }
                }
                }
                labeled(c("文字说明", "Text description")) {
                    areaField(c("玩家到这里要观察、寻找或完成什么？", "What should players observe, find, or complete here?"), text: nodeDescBinding)
                }
                // 到访方式 and 范围 have no field the page sends: not offered in a live build.
                if form.playMode == 2, !livePublish {
                    labeled(c("到访方式", "Visit method")) {
                        segment([c("GPS（默认）", "GPS (default)"), c("扫码", "Scan"), c("仅线上", "Online only")], selected: node.visit, label: { c("到访方式选\($0.zh)", "Visit method: \($0.en)") }) { pick in
                            withAnimation(CheinMotion.pop) { nodeEdit?.visit = pick }
                        }
                        if node.visit == 0 {
                            HStack {
                                L18Label(copy: c("范围（米）", "Radius (m)"), style: .footnote, color: CheinColor.textSecondary)
                                Spacer(minLength: CheinSpace.side)
                                stepper(node.radius, text: c("\(node.radius) 米", "\(node.radius) m"), range: 300...500, step: 50) { nodeEdit?.radius = $0 }
                            }
                            .padding(.top, CheinRadius.xs + 2)
                            .transition(.l18TopicInsert)
                        }
                    }
                }
                // Live 到访方式 and 范围: a free-explore route's stored stop, through its own write (visit-config).
                if form.playMode == 2, liveSend != nil {
                    if let stopID = L18TopicVisits.serverID(node.id), let visit = liveVisits?[stopID] {
                        liveVisitSection(visit)
                    }
                    Color.clear.frame(height: 0)
                        .accessibilityHidden(true)
                        .task(id: node.id) { await liveReadVisits() }
                }
                // 到达与引导 and 下一站 have no field the page sends either: not offered in a live build.
                if !livePublish {
                    group {
                        navRow(icon: "location", title: c("到达与引导", "Arrival and guidance"), value: c("导航到地点", "Navigate to location")) {
                            report(c("到达后自动打开玩法", "Auto-open the game on arrival"))
                        }
                        L18TopicEdSeparator()
                        navRow(icon: "flag", title: c("下一站", "Next stop"), value: Self.nextStops[form.nextStop].0) { menu = .nextStop }
                    }
                    .padding(.bottom, CheinRadius.s)
                }
                if nodeIndex >= 0 {
                    dangerButton(c("删除节点", "Delete node")) { askDeleteNode() }
                }
            }
        }
    }

    private func gameLine(_ game: GameItem, on: Bool, mark: CheinCopy?) -> some View {
        HStack(spacing: CheinRadius.s) {
            L18LivePicture(path: game.cover)
                .frame(width: 64, height: 64)
                .background(CheinColor.secondaryFill)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: show(game.title), style: .body, weight: .medium)
                if !game.sub.isEmpty {
                    L18Label(copy: show(game.sub), style: .caption, color: CheinColor.textTertiary)
                }
                if mark != nil, game.cat.isEmpty, game.mins <= 0 {
                    // A live template without a length: its players only, never "0 分钟".
                    if !game.people.isEmpty {
                        L18Label(copy: c(game.people, game.people), style: .caption, color: CheinColor.textTertiary)
                    }
                } else if game.mins <= 0 {
                    EmptyView()
                } else if mark == nil {
                    L18Label(copy: c("\(game.mins) 分钟 · \(game.people) · \(game.diff)", "\(game.mins) min · \(Self.english[game.people] ?? game.people) · \(Self.english[game.diff] ?? game.diff)"), style: .caption, color: CheinColor.textTertiary)
                } else if game.cat.isEmpty {
                    // A live template: its own length, and players when the server has them.
                    L18Label(copy: c("\(game.mins) 分钟" + (game.people.isEmpty ? "" : " · \(game.people)"), "\(game.mins) min" + (game.people.isEmpty ? "" : " · \(game.people)")), style: .caption, color: CheinColor.textTertiary)
                } else {
                    L18Label(copy: c("\(game.cat) · \(game.mins) 分钟 · \(game.people)", "\(Self.english[game.cat] ?? game.cat) · \(game.mins) min · \(Self.english[game.people] ?? game.people)"), style: .caption, color: CheinColor.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let mark {
                L18TopicEdTag(copy: mark)
            } else {
                Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinRadius.xs + 2)
        .background(on ? CheinColor.secondaryFill : Color.clear)
        .contentShape(Rectangle())
    }

    private var gamesSheet: some View {
        let query = gameQuery.trimmingCharacters(in: .whitespaces)
        let list = Self.games.filter { game in
            (gameTab == 0 || game.uses < 600) && (query.isEmpty || game.title.contains(query) || game.cat.contains(query) || (Self.english[game.title] ?? "").localizedCaseInsensitiveContains(query))
        }
        return VStack(spacing: 0) {
            sheetHead(c("玩法模板", "Gameplay templates"), back: true, onLeading: { openSheet(.node) }) {
                L18TopicEdPill(title: c("创建玩法", "Create gameplay"), kind: .secondary, small: true) {
                    // The editor's last step returns here with the new template selected (`adoptCreatedTemplate`).
                    openPage("template-editor", params: ["from": "story"])
                }
            }
            if livePublish {
                // Live: the author's own templates only (no public list, no saved list on the server).
                searchField(c("搜索我的模板", "Search my templates"), text: $gameQuery)
                sheetScroll { liveTemplateRows(query: query) }
                    .task { await loadTemplates() }
                    // Pull to refresh: the rows already shown stay while the list is read again.
                    .refreshable { await loadTemplates(pulled: true) }
            } else {
                segment([c("公共模板", "Public templates"), c("我的模板", "My templates")], selected: gameTab) { pick in
                    withAnimation(CheinMotion.pop) { gameTab = pick }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinRadius.xs + 2)
                searchField(c("搜索公共模板", "Search public templates"), text: $gameQuery)
                sheetScroll {
                    if list.isEmpty {
                        L18TopicEdStateBox(icon: "magnifyingglass", title: c("暂无公共模板", "No public templates yet"), detail: c("换个关键词试试", "Try another keyword"))
                    } else {
                        ForEach(Array(list.enumerated()), id: \.element.id) { order, game in
                            Button {
                                nodeEdit?.game = game.title
                                buzz.play(.selection)
                                openSheet(.node)
                                report(c("已选用「\(game.title)」", "Using “\(Self.english[game.title] ?? game.title)”"))
                            } label: {
                                gameLine(game, on: nodeEdit?.game == game.title, mark: gameTab == 0 ? c("公共", "Public") : c("我的", "Mine"))
                            }
                            .buttonStyle(L18TopicEdRowPress())
                            .accessibilityLabel(c("选用\(game.title)", "Use \(Self.english[game.title] ?? game.title)").text(lang))
                            .l18TopicRise(order)
                        }
                    }
                }
                .animation(CheinMotion.pop, value: list.map(\.id))
            }
        }
    }

    /// Live 我的模板 rows: pick one, or 创建玩法 (sheet head). Nothing of the template is edited here.
    @ViewBuilder
    private func liveTemplateRows(query: String) -> some View {
        if let rows = liveTemplates {
            let shown = L18TopicTemplates.filter(rows, query: query)
            if shown.isEmpty {
                L18TopicEdStateBox(icon: "square.grid.2x2", title: rows.isEmpty ? c("暂无玩法模板", "No gameplay templates") : c("无匹配模板", "No matching templates"), detail: nil,
                                   button: rows.isEmpty ? c("创建玩法", "Create gameplay") : nil) {
                    openPage("template-editor", params: ["from": "story"])
                }
            } else {
                ForEach(Array(shown.enumerated()), id: \.element.templateID) { order, row in
                    Button { pickTemplate(row) } label: {
                        gameLine(L18TopicTemplates.line(row), on: nodeEdit?.templateID == row.templateID, mark: L18TopicTemplates.mark(row))
                    }
                    .buttonStyle(L18TopicEdRowPress())
                    .accessibilityLabel(c("选用\(row.title)", "Use \(row.title)").text(lang))
                    .l18TopicRise(order)
                }
            }
        } else if templatesFailed {
            L18TopicEdStateBox(icon: "exclamationmark.triangle", title: c("加载失败", "Couldn’t load"), detail: nil, button: L18Copy.retry) {
                Task { @MainActor in await loadTemplates(force: true) }
            }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum * 2)
        }
    }

    /// The author's own templates, every page (`Studio2TemplatesData.studio2Templates`, refused ones left out).
    /// Read again on each open of the sheet; the same answer checks the chosen ids.
    /// `pulled` (pull to refresh): a failed read keeps the rows shown and says so.
    private func loadTemplates(force: Bool = false, pulled: Bool = false) async {
        guard let source = CheinData.resolve(Studio2TemplatesData.self) else {
            if liveTemplates == nil { templatesFailed = true }
            return
        }
        if force { liveTemplates = nil }
        templatesFailed = false
        let answer: CheinLoad<[Studio2GameRef]> = await source.studio2Templates()
        guard !Task.isCancelled else { return }
        applyTemplateAnswer(answer)
        switch answer {
        case .loaded(let rows):
            liveTemplates = rows
        case .empty:
            liveTemplates = []
        case .failed, .loading:
            if liveTemplates == nil { templatesFailed = true } else if pulled, case .failed = answer { report(L18Refresh.failed) }
        }
    }

    /// Each chosen id against the whole list, by id. A pick made while the read ran stays ready.
    private func applyTemplateAnswer(_ answer: CheinLoad<[Studio2GameRef]>) {
        if case .loaded(let rows) = answer {
            // Titles of an opened route's templates: filled by the page, not an edit of the author's.
            let filled = L18TopicForm.templateTitles(form.chapters, rows: rows)
            if filled != form.chapters {
                form.chapters = filled
                baseline.chapters = L18TopicForm.templateTitles(baseline.chapters, rows: rows)
            }
        }
        let ids = L18TopicTemplates.chosenIDs(form.chapters)
        for (id, state) in L18TopicTemplates.verify(ids: ids, answer: answer, current: templateChecks) where templateChecks[id] != .ready || state == .missing {
            templateChecks[id] = state
        }
    }

    private func pickTemplate(_ row: Studio2GameRef) {
        nodeEdit?.templateID = row.templateID
        nodeEdit?.templateMinutes = row.minutes
        nodeEdit?.game = row.title
        templateChecks[row.templateID] = .ready
        buzz.play(.selection)
        openSheet(.node)
        report(c("已选用「\(row.title)」", "Using “\(row.title)”"))
    }

    /// The template editor's last step (`l18TemplateCreated`, an `L18CreatedTemplate` the server confirmed): the new
    /// template is selected on the stop being edited.
    private func adoptCreatedTemplate(templateID: Int, title: String) {
        guard templateID > 0 else { return }
        pushed = nil
        templateChecks[templateID] = .ready
        if var rows = liveTemplates, !rows.contains(where: { $0.templateID == templateID }) {
            rows.insert(Studio2GameRef(templateID: templateID, title: title, status: .draft), at: 0)
            liveTemplates = rows
        }
        guard nodeEdit != nil else { return }
        nodeEdit?.templateID = templateID
        nodeEdit?.templateMinutes = nil
        nodeEdit?.game = title
        openSheet(.node)
    }

    /// Confirms each chosen template id is still one of the author's own (an old draft may hold a deleted one).
    private func checkTemplates() async {
        guard livePublish, let source = CheinData.resolve(Studio2TemplatesData.self) else { return }
        guard !L18TopicTemplates.chosenIDs(form.chapters).isEmpty else { return }
        let answer: CheinLoad<[Studio2GameRef]> = await source.studio2Templates()
        guard !Task.isCancelled else { return }
        applyTemplateAnswer(answer)
    }

    private var livePublish: Bool { CheinData.resolve(L18PublishData.self) != nil }

    /// 通行证 route: a live route whose country (the picked places, else the player's market) is not CN. No tickets,
    /// no ¥; typed tickets stay in the draft and are not sent.
    private var passRoute: Bool {
        guard let data = CheinData.resolve(L18PublishData.self) else { return false }
        let country = L18TopicPass.country(placeCodes: L18TopicWire.placeCountries(form.chapters), storefront: data.l18StorefrontCountry)
        return L18TopicPass.isPassRoute(country: country)
    }

    /// Start today, end (and end of sale) one year later, when the dates are still empty.
    private func applyPassDefaults() {
        guard passRoute, form.startDate.isEmpty, form.endDate.isEmpty else { return }
        let dates = L18TopicPass.defaultDates(now: Date())
        form.startDate = dates.start
        form.endDate = dates.end
        markDirty()
    }

    // MARK: 分支任务 (MP fabu index.wxml 分支任务: one question, 2 or 3 options, each with where it leads)

    /// The card's rows: the author's options; the prototype keeps its two sample rows.
    private func forkRows(_ block: Block) -> [CheinCopy] {
        if block.options.isEmpty, !livePublish {
            return [c("往钟楼走", "Head toward the clock tower"), c("先去音乐厅", "Go to the concert hall first")]
        }
        return block.options.enumerated().map { index, fork in
            fork.text.isEmpty ? c("选项 \(index + 1)", "Option \(index + 1)") : c(fork.text, fork.text)
        }
    }

    private func beginFork(_ chapter: Int, _ id: String) {
        guard form.chapters.indices.contains(chapter), var block = form.chapters[chapter].blocks.first(where: { $0.id == id }) else { return }
        while block.options.count < 2 { block.options.append(Fork(text: "")) }
        forkChapter = chapter
        forkFromStory = sheet == .story
        forkEdit = block
        openSheet(.fork)
    }

    private func saveFork() {
        forkIsNew = false
        guard let edit = forkEdit, form.chapters.indices.contains(forkChapter),
              let bi = form.chapters[forkChapter].blocks.firstIndex(where: { $0.id == edit.id }) else { return }
        form.chapters[forkChapter].blocks[bi] = edit
        markDirty()
        buzz.play(.success)
        if forkFromStory { openSheet(.story) } else { closeSheet() }
    }

    private var forkSheet: some View {
        let fork = forkEdit ?? Block(id: "f-new", type: "branch", text: "", node: "", playing: false, img: 0)
        let others = Array(form.chapters.enumerated()).filter { $0.offset != forkChapter }
        return VStack(spacing: 0) {
            sheetHead(c("分支任务", "Branch quest"), back: forkFromStory, onLeading: {
                if forkFromStory { openSheet(.story) } else { closeSheet() }
            }) {
                confirmGlass(ready: L18TopicWire.forkComplete(fork), missing: c("请填写问题和选项", "Enter the question and options")) { saveFork() }
            }
            sheetScroll {
                labeled(c("问题", "Question")) { formField(c("问题", "Question"), text: forkQuestionBinding) }
                ForEach(fork.options.indices, id: \.self) { index in
                    labeled(c("选项 \(index + 1)", "Option \(index + 1)")) {
                        formField(c("选项", "Option"), text: forkOptionBinding(index))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: CheinRadius.xs) {
                                forkTargetPill(index, "continue", c("继续本章", "Continue chapter"), current: fork.options[index].target)
                                forkTargetPill(index, "end", c("结束本章", "End chapter"), current: fork.options[index].target)
                                ForEach(others, id: \.element.id) { item in
                                    forkTargetPill(index, item.element.id, chTitle(item.element, item.offset), current: fork.options[index].target)
                                }
                            }
                        }
                        .padding(.top, CheinRadius.xs + 2)
                        if fork.options.count > 2 {
                            L18TopicEdPill(title: c("删除选项", "Delete option"), kind: .secondary, small: true) {
                                guard forkEdit?.options.indices.contains(index) == true, (forkEdit?.options.count ?? 0) > 2 else { return }
                                _ = withAnimation(CheinMotion.pop) { forkEdit?.options.remove(at: index) }
                            }
                            .padding(.top, CheinRadius.xs + 2)
                        }
                    }
                }
                if fork.options.count < 3 {
                    L18TopicEdPill(title: c("添加选项", "Add option"), icon: "plus", kind: .secondary, small: true, grow: true) {
                        withAnimation(CheinMotion.pop) { forkEdit?.options.append(Fork(text: "")) }
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
            }
        }
    }

    private func forkTargetPill(_ index: Int, _ target: String, _ title: CheinCopy, current: String) -> some View {
        L18TopicEdPill(title: title, kind: current == target ? .primary : .secondary, small: true, haptic: .selection) {
            guard forkEdit?.options.indices.contains(index) == true else { return }
            forkEdit?.options[index].target = target
        }
    }

    private var forkQuestionBinding: Binding<String> {
        Binding(get: { forkEdit?.text ?? "" }, set: { forkEdit?.text = L18TopicWire.clipped($0, utf16: 200) })
    }

    private func forkOptionBinding(_ index: Int) -> Binding<String> {
        Binding(get: {
            guard let options = forkEdit?.options, options.indices.contains(index) else { return "" }
            return options[index].text
        }, set: { new in
            guard forkEdit?.options.indices.contains(index) == true else { return }
            forkEdit?.options[index].text = L18TopicWire.clipped(new, utf16: 40)
        })
    }

    /// A 故事流 picture: the uploaded URL, else the picked file while it uploads, else the prototype sample.
    @ViewBuilder
    private func storyPicture(_ block: Block) -> some View {
        if !block.url.isEmpty {
            L18LivePicture(path: block.url)
        } else if let raw = storyFiles[block.id], let picked = UIImage(data: raw) {
            Image(uiImage: picked)
                .resizable()
                .scaledToFill()
        } else if livePublish {
            // Live: never a sample photo. A plain stand-in; a tap picks the picture for this block.
            Button {
                guard !holdAte else { return }
                storyReplaceID = block.id
                storyPicking = true
            } label: {
                L18Label(copy: c("图片未上传", "Picture not uploaded"), style: .footnote, color: CheinColor.textTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L18TopicEdPress())
        } else {
            CheinPicture(Self.coverAt(block.img))
        }
    }

    /// A stop's thumb. Live: the stop's own photo, else a quiet dark tile (never a sample game's picture); the review
    /// host: the prototype game's cover.
    @ViewBuilder
    private func stopThumb(_ node: Stop?) -> some View {
        if livePublish {
            if let url = node?.photoURL, !url.isEmpty {
                L18LivePicture(path: url)
            } else {
                ZStack {
                    CheinColor.raised
                    CheinPin(style: .body)
                        .foregroundStyle(CheinColor.textSecondary)
                }
                .accessibilityHidden(true)
            }
        } else {
            CheinPicture(Self.gameCover(node?.game ?? ""))
        }
    }

    /// Live stop photo: one real picture (stored or uploaded), never a sample. Same tiles as the prototype row.
    @ViewBuilder
    private func liveStopPhoto(_ node: Stop) -> some View {
        HStack(spacing: CheinRadius.xs + 2) {
            if let url = node.photoURL {
                ZStack(alignment: .topTrailing) {
                    L18LivePicture(path: url)
                        .frame(width: 72, height: 72)
                        .background(CheinColor.secondaryFill)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    Button {
                        withAnimation(CheinMotion.pop) { nodeEdit?.photoURL = nil }
                        buzz.play(.light)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                            .background(CheinColor.ground.opacity(0.6), in: Circle())
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum, alignment: .topTrailing)
                            .padding(4)
                    }
                    .buttonStyle(L18TopicEdPress(scale: 0.88))
                    .accessibilityLabel(c("删除节点照片 1", "Delete stop photo 1").text(lang))
                }
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            } else if stopPhotoUploading == node.id {
                ProgressView()
                    .frame(width: 72, height: 72)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            } else {
                addTile(width: 72, height: 72) {
                    guard nodeEdit != nil, stopPhotoUploading == nil else { return }
                    stopPicking = true
                }
                .accessibilityLabel(c("添加节点照片", "Add stop photo").text(lang))
            }
            Spacer(minLength: 0)
        }
    }

    /// Uploads the picked stop photo (`l18UploadImage(.storyPicture)`, `api/common/uploadOSS`); the answer lands on the
    /// stop with that id, in the sheet and in the form.
    private func uploadStopPhoto(_ item: PhotosPickerItem) async {
        guard let stopID = nodeEdit?.id else { return }
        let raw: Data? = try? await item.loadTransferable(type: Data.self)
        guard let raw, !raw.isEmpty, let data = CheinData.resolve(L18PublishData.self) else {
            buzz.play(.warning)
            report(c("这张照片读取失败，请换一张", "Couldn't read that photo. Try another one"))
            return
        }
        stopPhotoUploading = stopID
        let result: L18CoverUploadResult = await data.l18UploadImage(raw, use: .storyPicture)
        stopPhotoUploading = nil
        switch result {
        case .uploaded(let url):
            if nodeEdit?.id == stopID { withAnimation(CheinMotion.pop) { nodeEdit?.photoURL = url } }
            for chapter in form.chapters.indices {
                for stop in form.chapters[chapter].nodes.indices where form.chapters[chapter].nodes[stop].id == stopID {
                    form.chapters[chapter].nodes[stop].photoURL = url
                    markDirty()
                }
            }
        case .signedOut:
            signInResume = live
            live = "signed-out"
        case .unavailable, .locked, .failed:
            buzz.play(.warning)
            report(c("未成功，请重试", "Didn't go through. Try again"))
        }
    }

    /// The picked photo goes into the flow at once, then uploads (`l18UploadImage(.storyPicture)`).
    private func addStoryPicture(_ item: PhotosPickerItem) async {
        let raw: Data? = try? await item.loadTransferable(type: Data.self)
        let replace: String? = storyReplaceID
        storyReplaceID = nil
        guard let raw, !raw.isEmpty, replace != nil || form.chapters.indices.contains(storyPickChapter) else {
            buzz.play(.warning)
            report(c("这张照片读取失败，请换一张", "Couldn't read that photo. Try another one"))
            return
        }
        if let replace {
            // The block keeps its place in the flow; only its file is new.
            storyFiles[replace] = raw
            await uploadStoryPicture(replace)
            return
        }
        let block = Block(id: nid("b"), type: "image", text: "", node: "", playing: false, img: 0, upload: "uploading")
        storyFiles[block.id] = raw
        withAnimation(CheinMotion.pop) { form.chapters[storyPickChapter].blocks.append(block) }
        markDirty()
        storyEndTick += 1
        await uploadStoryPicture(block.id)
    }

    /// Uploads (or retries) one picture block. The answer lands on the block with that id, wherever it moved.
    private func uploadStoryPicture(_ id: String) async {
        guard let data = CheinData.resolve(L18PublishData.self), let raw = storyFiles[id] else { return }
        setStoryBlock(id) { $0.upload = "uploading" }
        let result: L18CoverUploadResult = await data.l18UploadImage(raw, use: .storyPicture)
        switch result {
        case .uploaded(let url):
            setStoryBlock(id) { $0.url = url; $0.upload = "" }
            storyFiles[id] = nil
            markDirty()
        case .signedOut:
            setStoryBlock(id) { $0.upload = "failed" }
            signInResume = live
            live = "signed-out"
        case .unavailable, .locked, .failed:
            setStoryBlock(id) { $0.upload = "failed" }
            buzz.play(.warning)
        }
    }

    static let audioTypes: [UTType] = [UTType.mp3, UTType.mpeg4Audio, UTType("public.aac-audio")].compactMap { $0 }

    /// The picked audio file goes into the flow at once, then uploads (`l18UploadAudio`).
    private func addStoryAudio(_ url: URL) async {
        let replace: String? = storyReplaceID
        storyReplaceID = nil
        let name = url.lastPathComponent
        // The file is read off the main actor, inside its security scope.
        let size: Int = await Task.detached(priority: .userInitiated) { () -> Int in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }.value
        switch L18TopicAudio.refusal(fileName: name, byteCount: size) {
        case .kind?:
            buzz.play(.warning)
            report(c("仅支持 MP3、M4A、AAC", "MP3, M4A or AAC only"))
            return
        case .size?:
            buzz.play(.warning)
            report(c("音频须小于 10 MB", "Audio must be under 10 MB"))
            return
        case nil:
            break
        }
        let read: Data? = await Task.detached(priority: .userInitiated) { () -> Data? in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            return try? Data(contentsOf: url)
        }.value
        guard let raw = read, L18TopicAudio.refusal(fileName: name, byteCount: raw.count) == nil,
              replace != nil || form.chapters.indices.contains(audioPickChapter) else {
            buzz.play(.warning)
            report(c("文件读取失败，请重试", "Couldn't read the file. Try again"))
            return
        }
        if let replace {
            storyFiles[replace] = raw
            setStoryBlock(replace) { $0.text = name }
            await uploadStoryAudio(replace)
            return
        }
        let block = Block(id: nid("b"), type: "audio", text: name, node: "", playing: false, img: 0, upload: "uploading")
        storyFiles[block.id] = raw
        withAnimation(CheinMotion.pop) { form.chapters[audioPickChapter].blocks.append(block) }
        markDirty()
        storyEndTick += 1
        await uploadStoryAudio(block.id)
    }

    private func uploadStoryAudio(_ id: String) async {
        guard let data = CheinData.resolve(L18PublishData.self), let raw = storyFiles[id],
              let name = form.chapters.lazy.flatMap({ $0.blocks }).first(where: { $0.id == id })?.text else { return }
        setStoryBlock(id) { $0.upload = "uploading" }
        let result: L18CoverUploadResult = await data.l18UploadAudio(raw, fileName: name)
        switch result {
        case .uploaded(let url):
            setStoryBlock(id) { $0.url = url; $0.upload = "" }
            storyFiles[id] = nil
            markDirty()
        case .signedOut:
            setStoryBlock(id) { $0.upload = "failed" }
            signInResume = live
            live = "signed-out"
        case .unavailable, .locked, .failed:
            setStoryBlock(id) { $0.upload = "failed" }
            buzz.play(.warning)
        }
    }

    private func setStoryBlock(_ id: String, _ change: (inout Block) -> Void) {
        for ci in form.chapters.indices {
            if let bi = form.chapters[ci].blocks.firstIndex(where: { $0.id == id }) {
                change(&form.chapters[ci].blocks[bi])
                return
            }
        }
    }

    private var locSheet: some View {
        let query = locQuery.trimmingCharacters(in: .whitespaces)
        let live = livePublish
        let list: [Place] = live
            ? placeSearch.places.map { Place(name: $0.name, addr: $0.address, latitude: $0.latitude, longitude: $0.longitude, countryCode: $0.countryCode, timeZone: $0.timeZone) }
            : Self.places.filter { query.isEmpty || $0.name.contains(query) || $0.addr.contains(query) || (Self.english[$0.name] ?? "").localizedCaseInsensitiveContains(query) }
        return VStack(spacing: 0) {
            sheetHead(c("选择地点", "Choose a location"), back: true, onLeading: {
                if nodeDirect { closeSheet() } else { openSheet(.node) }
            }) {
                EmptyView()
            }
            searchField(c("搜索地点", "Search places"), text: $locQuery)
            sheetScroll {
                if live, placeSearch.phase == .searching {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum * 2)
                } else if live, case .failed(let network) = placeSearch.phase {
                    L18TopicEdStateBox(icon: network ? "wifi.slash" : "exclamationmark.triangle",
                                       title: network ? c("网络异常", "Network error") : c("未成功，请重试", "Not completed. Try again."),
                                       detail: nil, button: L18Copy.retry) {
                        placeSearch.retry(search: livePlaceSearch)
                    }
                } else if live, placeSearch.phase == .idle {
                    EmptyView()
                } else if list.isEmpty {
                    L18TopicEdStateBox(icon: "mappin.slash", title: c("没有找到这个地点", "Couldn't find this place"), detail: c("换个关键词试试", "Try another keyword"))
                } else {
                    ForEach(Array(list.enumerated()), id: \.element.key) { order, place in
                        Button { pickPlace(place) } label: {
                            HStack(spacing: CheinRadius.s) {
                                CheinPin(style: .body)
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                                    .background(CheinColor.secondaryFill, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    L18Label(copy: show(place.name), style: .body, weight: .medium)
                                    L18Label(copy: show(place.addr), style: .caption, color: CheinColor.textTertiary)
                                }
                                Spacer(minLength: 0)
                                if nodeEdit?.addr == place.addr {
                                    Image(systemName: "checkmark").font(.chein(.subhead, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                                }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.vertical, CheinRadius.xs + 2)
                            .background(nodeEdit?.addr == place.addr ? CheinColor.secondaryFill : Color.clear)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L18TopicEdRowPress())
                        .l18TopicRise(order)
                    }
                }
            }
            .animation(CheinMotion.pop, value: list.map(\.key))
        }
        .onChange(of: locQuery) { _, text in
            if live { placeSearch.update(text, search: livePlaceSearch) }
        }
        .onDisappear { placeSearch.cancel() }
    }

    /// `l18SearchPlaces` (Apple Maps local search in the app); nil data never reaches here (samples instead).
    private var livePlaceSearch: L18TopicPlaceSearch.Search {
        { query in
            guard let data = CheinData.resolve(L18PublishData.self) else { return .failed(message: "") }
            return await data.l18SearchPlaces(query)
        }
    }

    // MARK: ticket

    private var ticketSheet: some View {
        let ticket = ticketEdit ?? Ticket(id: "k-new", name: "", price: 39, stock: 50, child: false, saleStart: "", saleEnd: "", note: "")
        return VStack(spacing: 0) {
            sheetHead(ticketIndex >= 0 ? c("编辑票种", "Edit ticket type") : c("添加票种", "Add ticket type"), onLeading: { closeSheet() }) {
                EmptyView()
            }
            sheetScroll {
                labeled(c("票种名称", "Ticket type name")) { formField(c("例如：早鸟票、团体票", "e.g. Early-bird tickets, group tickets"), text: ticketNameBinding) }
                if form.playMode == 1 {
                    labeled(c("集合地点", "Meeting point")) { formField(c("集合地点", "Meeting point"), text: ticketMeetingBinding) }
                }
                labeled(c("票单价格 (¥)", "Ticket price (¥)")) {
                    HStack(spacing: CheinRadius.xs) {
                        stepper(ticket.price, text: money(ticket.price), range: 0...9999) { ticketEdit?.price = $0 }
                        Spacer(minLength: CheinRadius.xs)
                        ForEach([0, 19, 39, 59], id: \.self) { value in
                            L18TopicEdPill(title: value == 0 ? c("免费", "Free") : c("\(value)", "\(value)"), kind: ticket.price == value ? .primary : .secondary, small: true, haptic: .selection) {
                                ticketEdit?.price = value
                            }
                        }
                    }
                }
                labeled(c("发行数量 (张)", "Quantity issued")) {
                    HStack {
                        stepper(ticket.stock, text: c("\(ticket.stock) 张", "\(ticket.stock)"), range: 1...9999, step: 10) { ticketEdit?.stock = $0 }
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: c("每次 ±10", "±10 each time"), style: .footnote, color: CheinColor.textTertiary)
                    }
                    HStack {
                        L18Label(copy: c("满售预计收入", "Projected revenue at sell-out"), style: .footnote, color: CheinColor.textSecondary)
                        Spacer(minLength: CheinSpace.side)
                        Text("¥" + (ticket.price * ticket.stock).formatted(.number.grouping(.automatic)))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .contentTransition(.numericText())
                            .animation(CheinMotion.pop, value: ticket.price * ticket.stock)
                    }
                    .padding(.top, CheinRadius.xs + 2)
                }
                group {
                    navRow(icon: "calendar", title: c("售票开始", "Sales start"), value: fmtDate(ticket.saleStart), valueSet: !ticket.saleStart.isEmpty) {
                        if mode == .publish { openWheelDate("saleStart") } else { openDate("saleStart", current: ticket.saleStart, backTicket: true) }
                    }
                    L18TopicEdSeparator()
                    navRow(icon: "calendar", title: c("售票结束", "Sales end"), value: fmtDate(ticket.saleEnd), valueSet: !ticket.saleEnd.isEmpty) {
                        if mode == .publish { openWheelDate("saleEnd") } else { openDate("saleEnd", current: ticket.saleEnd, backTicket: true) }
                    }
                    L18TopicEdSeparator()
                    navRow(icon: "clock", title: form.playMode == 1 ? c("集合时间", "Meetup time") : c("探索有效期", "Exploration validity"), value: form.startDate.isEmpty ? c("与主题日期保持一致", "Matches the theme dates") : fmtDate(form.startDate), valueSet: !form.startDate.isEmpty) {
                        if isLocked { askLock() } else { openDate("start", current: form.startDate, backTicket: true) }
                    }
                }
                .padding(.bottom, CheinSpace.titleToContent - 2)
                if ticket.child {
                    labeled(c("儿童年龄 (岁)", "Child's age (years)")) {
                        HStack {
                            L18Label(copy: c("最小 / 最大", "Min / Max"), style: .footnote, color: CheinColor.textSecondary)
                            Spacer(minLength: CheinSpace.side)
                            L18Label(copy: c("3 – 12 岁", "Ages 3–12"), style: .footnote)
                        }
                    }
                }
                labeled(c("退款规则", "Refund rules")) {
                    L18Label(copy: form.playMode == 2
                        ? c("有效期开始前可全额退款；开始后或已核销不退", "Full refund before the validity period starts. No refund after it starts or once redeemed")
                        : c("集合时间前可全额退款；错过集合或已核销不退", "Full refund before meetup time; no refund for no-shows or redeemed tickets"), style: .footnote, color: CheinColor.textSecondary)
                }
                labeled(c("特别提示", "Important notice")) {
                    areaField(c("例如：建议穿着运动鞋，自备饮用水…", "e.g. Wear sneakers and bring your own water…"), text: ticketNoteBinding)
                }
                VStack(spacing: CheinRadius.xs + 2) {
                    L18TopicEdPill(title: c("保存票种", "Save ticket type"), kind: .primary, grow: true, haptic: .success) { saveTicket() }
                    if ticketIndex >= 0 {
                        L18TopicEdPill(title: c("删除这个票种", "Delete this ticket type"), kind: .danger, grow: true) { askDeleteTicket() }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    // MARK: date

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
        let weeks = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
        return VStack(spacing: 0) {
            sheetHead(title, onLeading: {
                if dateEdit.backTicket { openSheet(.ticket) } else { closeSheet() }
            }) {
                confirmGlass(ready: ready, missing: c("请选择日期", "Choose a date")) { confirmDate() }
            }
            sheetScroll {
                VStack(spacing: CheinRadius.xs) {
                    HStack {
                        L18TopicEdIcon(system: "chevron.left", label: c("上个月", "Last month")) { shiftMonth(-1) }
                        Spacer(minLength: CheinSpace.side)
                        L18Label(copy: c("\(dateEdit.year)年\(dateEdit.month)月", "\(Self.monthEn[dateEdit.month] ?? "") \(dateEdit.year)"), style: .body, weight: .bold)
                            .contentTransition(.numericText())
                        Spacer(minLength: CheinSpace.side)
                        L18TopicEdIcon(system: "chevron.right", label: c("下个月", "Next month")) { shiftMonth(1) }
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                        ForEach(weeks.indices, id: \.self) { index in
                            Text(weeks[index]).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary).padding(.vertical, 4)
                        }
                        ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(height: CheinHit.minimum - 6) }
                        ForEach(1...daysInMonth, id: \.self) { day in
                            dayCell(day)
                        }
                    }
                    .id("\(dateEdit.year)-\(dateEdit.month)")
                    .transition(.opacity)
                }
                .padding(CheinRadius.m - 2)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent - 2)
                .animation(CheinMotion.push, value: dateEdit.month)
                if dateEdit.target != "recruit" {
                    labeled(c("时间", "Time"), trailing: c(String(format: "%02d:%02d", dateEdit.hour, dateEdit.minute), String(format: "%02d:%02d", dateEdit.hour, dateEdit.minute))) {
                        ScrollViewReader { proxy in
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: CheinRadius.xs) {
                                    ForEach(7...22, id: \.self) { hour in
                                        wheelChip(lang == .en ? String(format: "%02d", hour) : String(format: "%02d时", hour), on: dateEdit.hour == hour) {
                                            dateEdit.hour = hour
                                        }
                                        .id(hour)
                                    }
                                }
                            }
                            .onAppear { proxy.scrollTo(dateEdit.hour, anchor: .center) }
                        }
                        HStack(spacing: CheinRadius.xs) {
                            ForEach([0, 15, 30, 45], id: \.self) { minute in
                                wheelChip(lang == .en ? String(format: "%02d", minute) : String(format: "%02d分", minute), on: dateEdit.minute == minute) {
                                    dateEdit.minute = minute
                                }
                            }
                        }
                        .padding(.top, CheinRadius.xs)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: Int) -> some View {
        let disabled = isPast(day)
        let on = dateEdit.day == day && dateEdit.pickedMonth == dateEdit.month && dateEdit.pickedYear == dateEdit.year
        let now = calendarToday
        let today: Bool = dateEdit.year == now.y && dateEdit.month == now.m && day == now.d
        return Button {
            guard !disabled else { return }
            withAnimation(CheinMotion.pop) {
                dateEdit.day = day
                dateEdit.pickedYear = dateEdit.year
                dateEdit.pickedMonth = dateEdit.month
            }
            buzz.play(.selection)
        } label: {
            Text("\(day)")
                .font(.chein(.body, weight: on ? .bold : .medium))
                .foregroundStyle(disabled ? CheinColor.textTertiary : on ? CheinColor.primaryText : CheinColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum - 6)
                .background {
                    if on {
                        CheinRadius.continuous(CheinRadius.m).fill(CheinColor.primaryFill)
                    }
                }
                .overlay(alignment: .bottom) {
                    if today && !on {
                        Circle().fill(CheinColor.accent).frame(width: 4, height: 4).padding(.bottom, 3)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdPress(scale: 0.9))
        .disabled(disabled)
        .accessibilityLabel(c("\(dateEdit.month)月\(day)日\(today ? "，今天" : "")\(disabled ? "，已过去" : "")", "\(Self.monthEn[dateEdit.month] ?? "") \(day)\(today ? ", today" : "")\(disabled ? ", past" : "")").text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func wheelChip(_ text: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            buzz.play(.selection)
        } label: {
            Text(text)
                .font(.chein(.footnote, weight: .medium).monospacedDigit())
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinRadius.s + 1)
                .frame(minHeight: CheinHit.minimum - CheinRadius.xs)
                .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .animation(CheinMotion.pop, value: on)
                .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L18TopicEdPress(scale: 0.92))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: preview

    private var previewSheet: some View {
        let list = issues
        return VStack(spacing: 0) {
            HStack {
                L18TopicEdGlass(confirm: false, label: c("退出预览，回到配置", "Exit preview and return to setup")) { closeSheet() }
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: c("玩家看到的样子", "What players see"), style: .footnote, color: CheinColor.textTertiary)
                Spacer(minLength: CheinSpace.side)
                L18TopicEdPill(title: editsSentTheme ? c("保存修改", "Save changes") : c("发布", "Publish"), kind: .primary, small: true, dim: !list.isEmpty, haptic: list.isEmpty ? .medium : .warning) {
                    attemptPublish()
                }
                .accessibilityHint(list.isEmpty ? Text("") : Text(c("还有 \(list.count) 项未填", "\(list.count) items not filled in").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.xs + 2)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .bottom) {
                        Group {
                            if !form.coverV.isEmpty {
                                L18LivePicture(path: form.coverV)
                            } else {
                                CheinColor.secondaryFill
                                    .overlay(Image(systemName: "photo").font(.chein(.largeTitle)).foregroundStyle(CheinColor.textTertiary))
                            }
                        }
                        LinearGradient(stops: [.init(color: .clear, location: 0.35), .init(color: CheinColor.ground.opacity(0.88), location: 1)], startPoint: .top, endPoint: .bottom)
                        VStack(spacing: CheinRadius.xs) {
                            L18Label(copy: show(form.name.isEmpty ? "未命名主题" : form.name), style: .title2, weight: .heavy, align: .center)
                            L18Flow(spacing: 6) {
                                L18TopicEdTag(copy: modeName(form.playMode))
                                ForEach(form.cats, id: \.self) { key in
                                    L18TopicEdTag(copy: c(catZH(key), catENName(key)))
                                }
                                if !form.chapters.isEmpty {
                                    let count = form.chapters.reduce(0) { $0 + $1.nodes.count }
                                    L18TopicEdTag(copy: c("\(count) 个节点", "\(count) \(count == 1 ? "stop" : "stops")"))
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.side + 2)
                    }
                    .frame(height: 300)
                    .clipped()
                    .padding(.bottom, CheinRadius.m - 2)
                    if !list.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { order, issue in
                                if order > 0 { Rectangle().fill(CheinColor.destructive.opacity(0.18)).frame(height: 0.5) }
                                Button { goIssue(issue.key) } label: {
                                    HStack(spacing: CheinRadius.xs) {
                                        Text("*").font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.destructive)
                                        VStack(alignment: .leading, spacing: 1) {
                                            L18Label(copy: issue.label, style: .footnote)
                                            L18Label(copy: issue.whereText, style: .caption, color: CheinColor.textTertiary)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        L18Label(copy: c("去修改", "Edit"), style: .footnote, color: CheinColor.destructive)
                                        Image(systemName: "chevron.right").font(.chein(.caption, weight: .semibold)).foregroundStyle(CheinColor.destructive)
                                    }
                                    .padding(.horizontal, CheinRadius.m - 2)
                                    .padding(.vertical, CheinRadius.s)
                                    .frame(minHeight: CheinHit.minimum)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(L18TopicEdRowPress())
                                .accessibilityLabel(c("\(issue.label.zh)，去修改", "\(issue.label.en), edit").text(lang))
                            }
                        }
                        .background(CheinColor.destructive.opacity(0.1), in: CheinRadius.continuous(CheinRadius.m))
                        .clipShape(CheinRadius.continuous(CheinRadius.m))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.m - 2)
                        .l18TopicRise(1)
                    }
                    if !form.desc.isEmpty {
                        L18Label(copy: show(form.desc), style: .body, color: CheinColor.textSecondary)
                            .lineSpacing(4)
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.bottom, 6)
                    }
                    if !form.tickets.isEmpty, !passRoute {
                        previewHead(c("票务", "Tickets"))
                        group {
                            ForEach(Array(form.tickets.enumerated()), id: \.element.id) { order, ticket in
                                if order > 0 { L18TopicEdSeparator(inset: CheinSpace.side) }
                                navRow(icon: nil, title: show(ticket.name.isEmpty ? "未命名票种" : ticket.name), value: c("\(money(ticket.price).zh) · \(ticket.stock) 张", "\(money(ticket.price).en) · \(ticket.stock)")) { goIssue("tickets") }
                            }
                            L18TopicEdSeparator(inset: CheinSpace.side)
                            navRow(icon: nil, title: c("档期", "Schedule"), value: form.startDate.isEmpty ? c("未设置", "Not set") : c("\(fmtDate(form.startDate).zh) – \(fmtDate(form.endDate).zh)", "\(fmtDate(form.startDate).en) – \(fmtDate(form.endDate).en)")) { goIssue("dates") }
                        }
                        .l18TopicRise(2)
                    }
                    previewHead(c("主题设置", "Theme settings"))
                    group {
                        navRow(icon: "doc.text", title: c("主题详情", "Theme details"), value: detailGaps.isEmpty ? c("已填完", "All filled in") : c("还有 \(detailGaps.count) 项未填", "\(detailGaps.count) \(detailGaps.count == 1 ? "item" : "items") not filled in")) { openSheet(.detail) }
                        L18TopicEdSeparator()
                        navRow(icon: form.playMode == 2 ? "safari" : "flag", title: c("模式", "Mode"), value: modeName(form.playMode)) {
                            modePick = form.playMode
                            openSheet(.mode)
                        }
                        if form.playMode == 1, !livePublish {
                            L18TopicEdSeparator()
                            navRow(icon: "person", title: c("角色", "Role"), value: form.castOn ? c("\(form.cast.count) 位", "\(form.cast.count) \(form.cast.count == 1 ? "person" : "people")") : c("已隐藏", "Hidden")) { openSheet(.cast) }
                        }
                    }
                    .l18TopicRise(3)
                    previewHead(c("发布后的合作", "Collaboration after publishing"))
                    group {
                        if !livePublish {
                            toggleRow("storefront", c("开放给商家承接", "Open to merchants"), isOn: merchantBinding)
                            L18TopicEdSeparator()
                            toggleRow("person.2", c("邀请俱乐部带队", "Invite a club to lead"), isOn: clubInviteBinding)
                            L18TopicEdSeparator()
                        }
                        staticRow(icon: "lock", title: c("内容安全检查", "Content safety check"), sub: c("发布时自动进行", "Done automatically on publish")) {
                            L18Label(copy: c("必须", "Required"), style: .footnote, color: CheinColor.textTertiary)
                        }
                    }
                    .l18TopicRise(4)
                    if !livePublish {
                    previewHead(c("画面风格", "Visual style"))
                    Button { openSheet(.look) } label: {
                        ZStack(alignment: .bottomLeading) {
                            styleBackground(form.lookStyle)
                            L18Label(copy: c("\(styleName(form.lookStyle).zh) · \(Self.paletteNames[form.lookPalette].0)", "\(styleName(form.lookStyle).en) · \(Self.paletteNames[form.lookPalette].1)"), style: .body, weight: .bold, color: styleInk(form.lookStyle))
                                .padding(.horizontal, CheinRadius.m - 2)
                                .padding(.bottom, CheinRadius.s)
                            Circle()
                                .fill(Self.paletteColor[form.lookPalette % Self.paletteColor.count])
                                .frame(width: 22, height: 22)
                                .padding(CheinRadius.m - 2)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        }
                        .frame(height: 84)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                    .buttonStyle(L18TopicEdPress())
                    .padding(.horizontal, CheinSpace.side)
                    .accessibilityLabel(c("画面风格，去修改", "Visual style, edit").text(lang))
                    .l18TopicRise(5)
                    }
                    if !form.chapters.isEmpty {
                        previewHead(c("剧情", "Story"))
                        group {
                            ForEach(Array(form.chapters.enumerated()), id: \.element.id) { index, chapter in
                                if index > 0 { L18TopicEdSeparator(inset: CheinSpace.side) }
                                navRow(icon: nil, title: c("\(index + 1)   \(chTitle(chapter, index).zh)", "\(index + 1)   \(chTitle(chapter, index).en)"), value: c("\(chapter.nodes.count) 站", "\(chapter.nodes.count) \(chapter.nodes.count == 1 ? "stop" : "stops")")) {
                                    readIndex = index
                                    openSheet(.read)
                                }
                            }
                            L18TopicEdPill(title: c("阅读剧情", "Read story"), kind: .secondary, small: true, grow: true) {
                                readIndex = 0
                                openSheet(.read)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .padding(.vertical, CheinRadius.xs + 2)
                        }
                        .l18TopicRise(6)
                    }
                    previewHead(c("通关勋章", "Clear badge"))
                    group {
                        navRow(
                            icon: "medal",
                            title: c("\(form.name.isEmpty ? "未命名主题" : form.name) · 通关", "\(Self.english[form.name] ?? (form.name.isEmpty ? "Untitled theme" : form.name)) · Cleared"),
                            sub: livePublish ? liveClearLine : (form.passRule == "all" ? c("完成全部节点即通关", "Complete all nodes to clear") : c("完成大部分节点即通关", "Complete most nodes to clear"))
                        ) { openSheet(.detail) }
                    }
                    .l18TopicRise(7)
                }
                .padding(.bottom, CheinSpace.cta + CheinSpace.sectionTop)
            }
            .scrollDisabled(drag != nil)
            .scrollClipDisabled(drag != nil)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: CheinRadius.s) {
                    let minPrice = form.tickets.map(\.price).min() ?? 0
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        L18Label(copy: money(minPrice), style: .title3, weight: .heavy)
                        if form.tickets.count > 1 {
                            L18Label(copy: c("起", "and up"), style: .caption, weight: .medium, color: CheinColor.textTertiary)
                        }
                    }
                    L18TopicEdPill(title: c("立即报名", "Sign up now"), kind: .primary, grow: true) {
                        report(c("预览中，玩家在这里报名购票", "Preview mode. Players sign up and buy tickets here"))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinSpace.side)
                .background(.ultraThinMaterial)
                .overlay(alignment: .top) { Rectangle().fill(CheinColor.secondaryFill).frame(height: 0.5) }
            }
        }
    }

    private func previewHead(_ title: CheinCopy) -> some View {
        L18Label(copy: title, style: .body, weight: .bold)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent - 2)
            .padding(.bottom, CheinRadius.xs)
    }

    // MARK: image picker

    private var imageSheet: some View {
        VStack(spacing: 0) {
            sheetHead(c("选择图片", "Choose a photo"), onLeading: { dismissCover() }) {
                confirmGlass(ready: pickSel != nil, missing: c("先选一张图片", "Pick a photo first")) { insertImage() }
                    .accessibilityLabel(c("插入", "Insert").text(lang))
            }
            segment([c("相册", "Photo library"), c("拍照", "Take photo"), c("图库", "Library")], selected: pickSrc) { next in
                pickSrc = next
                if next == 1 {
                    report(c("相机已打开（原型）", "Camera opened (prototype)"))
                    if pickSel == nil { withAnimation(CheinMotion.pop) { pickSel = 0 } }
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinRadius.m - 2)
            sheetScroll {
                if let selected = pickSel {
                    ZStack(alignment: .bottomLeading) {
                        CheinPicture(Self.coverAt(selected))
                            .background(CheinColor.secondaryFill)
                        L18Label(copy: c("已选 1 张 · 点 ✓ 插入", "1 selected · tap ✓ to insert"), style: .caption, weight: .semibold)
                            .padding(.horizontal, CheinRadius.xs + 2)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.xs))
                            .padding(CheinRadius.xs + 2)
                    }
                    .frame(height: 180)
                    .clipShape(CheinRadius.continuous(CheinRadius.m))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.m - 2)
                    .id(selected)
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
                } else {
                    L18Label(copy: c("选一张图片，插入到故事流末尾", "Pick a photo to add to the end of the story"), style: .footnote, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                    ForEach(0..<12, id: \.self) { index in
                        let on = pickSel == index
                        Button {
                            withAnimation(CheinMotion.pop) { pickSel = on ? nil : index }
                            buzz.play(.selection)
                        } label: {
                            CheinPicture(Self.coverAt(index))
                                .aspectRatio(1, contentMode: .fit)
                                .background(CheinColor.secondaryFill)
                                .overlay(alignment: .topTrailing) {
                                    ZStack {
                                        Circle().fill(on ? CheinColor.accent : CheinColor.ground.opacity(0.25))
                                        Circle().strokeBorder(on ? CheinColor.accent : CheinColor.textPrimary, lineWidth: 1.5)
                                        if on {
                                            Image(systemName: "checkmark").font(.chein(.caption, weight: .bold)).foregroundStyle(CheinColor.primaryText)
                                        }
                                    }
                                    .frame(width: 22, height: 22)
                                    .padding(6)
                                }
                                .overlay(Rectangle().strokeBorder(on ? CheinColor.accent : Color.clear, lineWidth: 3))
                                .clipShape(CheinRadius.continuous(4))
                        }
                        .buttonStyle(L18TopicEdPress(scale: 0.95))
                        .accessibilityLabel(c("图片 \(index + 1)", "Image \(index + 1)").text(lang))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    // MARK: read

    private var readSheet: some View {
        let index = min(readIndex, max(0, form.chapters.count - 1))
        return VStack(spacing: 0) {
            sheetHead(c("剧情", "Story"), back: true, onLeading: { openSheet(.preview) }) {
                L18TopicEdPill(title: c("去修改", "Edit"), kind: .secondary, small: true) {
                    storyIndex = index
                    openSheet(.story)
                }
            }
            sheetScroll {
                if form.chapters.indices.contains(index) {
                    let chapter = form.chapters[index]
                    VStack(alignment: .leading, spacing: CheinRadius.s) {
                        L18Label(copy: chTitle(chapter, index), style: .body, weight: .bold)
                            .padding(.top, CheinSpace.side)
                        L18Label(copy: show(chapter.story.isEmpty ? "（这一章还没有开场白）" : chapter.story), style: .body)
                            .lineSpacing(6)
                        ForEach(chapter.blocks.filter { $0.type == "text" && !$0.text.isEmpty && $0.text != chapter.story }) { block in
                            L18Label(copy: show(block.text), style: .body)
                                .lineSpacing(6)
                        }
                        ForEach(Array(chapter.nodes.enumerated()), id: \.element.id) { ni, node in
                            L18Label(copy: c("第 \(ni + 1) 站 · \(node.name) · \(node.game)", "Stop \(ni + 1) · \(Self.english[node.name] ?? node.name) · \(Self.english[node.game] ?? node.game)"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        if !chapter.outro.isEmpty { L18Label(copy: show(chapter.outro), style: .body) }
                        HStack(spacing: CheinRadius.xs + 2) {
                            if index > 0 {
                                L18TopicEdPill(title: c("上一章", "Previous chapter"), kind: .secondary, grow: true) {
                                    withAnimation(CheinMotion.push) { readIndex = index - 1 }
                                }
                            }
                            if index < form.chapters.count - 1 {
                                L18TopicEdPill(title: c("下一章", "Next chapter"), kind: .primary, grow: true) {
                                    withAnimation(CheinMotion.push) { readIndex = index + 1 }
                                }
                            } else {
                                L18TopicEdPill(title: c("读完了", "All caught up"), kind: .primary, grow: true) { openSheet(.preview) }
                            }
                        }
                        .padding(.top, CheinRadius.xs + 2)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .id(chapter.id)
                    .transition(.opacity.combined(with: .offset(x: CheinSpace.side)))
                }
            }
        }
    }

    // MARK: action sheets

    @ViewBuilder
    private func menuSheet(_ kind: MenuKind) -> some View {
        switch kind {
        case .more:
            let items: [L18MenuItem] = mode == .edit
                ? [
                    editsSentTheme ? L18MenuItem(id: "save-edit", title: c("保存修改", "Save changes"))
                        : L18MenuItem(id: "draft", title: c("保存草稿", "Save draft")),
                    L18MenuItem(id: "preview", title: c("预览玩家视角", "Preview player view")),
                    L18MenuItem(id: "share", title: L18Copy.share),
                    L18MenuItem(id: "detail", title: c("查看项目详情", "View project details")),
                    L18MenuItem(id: "cancel", title: c("取消发布", "Unpublish"), destructive: true),
                    L18MenuItem(id: "off", title: c("下架", "Unlist"), destructive: true)
                ].filter { liveSend == nil || !["cancel", "off", "detail", "share"].contains($0.id) }
                : [
                    L18MenuItem(id: "preview", title: c("预览", "Preview")),
                    L18MenuItem(id: "draft", title: c("保存草稿", "Save draft")),
                    L18MenuItem(id: "template", title: c("从模板开始", "Start from a template")),
                    L18MenuItem(id: "clear", title: c("清空本地草稿", "Clear local drafts"), destructive: true)
                ]
            L18TopicEdActionSheet(title: mode == .edit ? show(form.name.isEmpty ? "城市线索路线" : form.name) : nil, items: items, onPick: { item in
                menu = nil
                pickMore(item.id)
            }, onCancel: { menu = nil })
        case .withdraw:
            L18TopicEdActionSheet(title: c("撤回后可以继续修改", "You can keep editing after withdrawing"), items: [
                L18MenuItem(id: "withdraw", title: c("撤回审核", "Withdraw from review"), destructive: true)
            ], onPick: { _ in
                menu = nil
                askWithdraw(backTo: "normal")
            }, onCancel: { menu = nil })
        case .hours:
            L18TopicEdActionSheet(title: c("可玩时段", "Play window"), items: Self.hours.indices.map { L18MenuItem(id: "\($0)", title: Self.hours[$0].0) }, onPick: { item in
                menu = nil
                let index = Int(item.id) ?? 0
                form.hours = index
                markDirty()
                report(Self.hours[index].1)
            }, onCancel: { menu = nil })
        case .clubs:
            L18TopicEdActionSheet(title: c("归属俱乐部", "Owning club"), items: clubMenuItems, onPick: { item in
                menu = nil
                if item.id == "create" {
                    openPage("club-create")
                } else if liveSend != nil {
                    form.club = item.id
                    markDirty()
                    let name: String = liveClubs?.first(where: { String($0.id) == item.id })?.name ?? ""
                    report(c("已选择 \(name)", "Selected \(name)"))
                } else {
                    form.club = item.id
                    markDirty()
                    report(c("已选择 \(item.id)", "Selected \(Self.english[item.id] ?? item.id)"))
                }
            }, onCancel: { menu = nil })
        case .nextStop:
            L18TopicEdActionSheet(title: c("下一站", "Next stop"), items: Self.nextStops.indices.map { L18MenuItem(id: "\($0)", title: Self.nextStops[$0].0) }, onPick: { item in
                menu = nil
                let index = Int(item.id) ?? 0
                form.nextStop = index
                report(Self.nextStops[index].1)
            }, onCancel: { menu = nil })
        }
    }

    private func pickMore(_ id: String) {
        switch id {
        case "preview":
            openSheet(.preview)
        case "share":
            share = show(form.name.isEmpty ? "未命名主题" : form.name)
        case "detail":
            openPage("project-detail", params: ["id": projectID])
        case "draft":
            saveDraft()
        case "save-edit":
            askSave()
        case "template":
            openPage("template")
        case "cancel":
            ask = L18Ask(title: c("取消发布？", "Unpublish?"), message: c("主题会撤回为草稿，已提交的审核一并撤回。", "The theme reverts to a draft and any submitted review is withdrawn."), confirm: c("取消发布", "Unpublish"), cancel: c("再想想", "Not now"), danger: true, action: .cancelPublish)
        case "off":
            ask = L18Ask(title: c("确认下架？", "Unlist this?"), message: c("下架后玩家将无法购买，已售出的票需要先处理退款。", "Once unlisted, players can't buy it. Tickets already sold must be refunded first."), confirm: c("下架", "Unlist"), cancel: L18Copy.cancel, danger: true, action: .unlist)
        default:
            askClear()
        }
    }

    private func dialog(_ box: L18Ask<Ask>) -> some View {
        L18TopicEdDialog(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
            ask = nil
            confirmAsk(box.action)
        }, onCancel: { ask = nil })
    }

    private func confirmAsk(_ action: Ask) {
        switch action {
        case .discard:
            liveDropCopy()
            leave()
        case .withdraw(let back):
            guard liveSend == nil else { return }
            go(back)
            buzz.play(.success)
            report(c("已撤回，回到草稿", "Withdrawn, back to drafts"))
        case .unlist:
            guard liveSend == nil else { return }
            go("off-shelf")
            soldLocked = false
            buzz.play(.success)
            report(c("已下架", "Unlisted"))
        case .cancelPublish:
            guard liveSend == nil else { return }
            go("draft")
            buzz.play(.success)
            report(c("已取消发布", "Unpublished"))
        case .clearDraft:
            cancelDraftSave()
            closeSheet()
            if liveSend != nil { return liveClearDraft() }
            withAnimation(CheinMotion.push) { form = mode == .edit ? Draft.project() : Draft() }
            scrollTarget = "fabu-name"
            buzz.play(.success)
            report(c("已清空本地草稿", "Local drafts cleared"))
        case .deleteChapter(let id):
            rememberUndo(c("已删除章节", "Chapter deleted"))
            withAnimation(CheinMotion.pop) { form.chapters.removeAll { $0.id == id } }
            markDirty()
            buzz.play(.light)
        case .deleteNode(let id, let chapter):
            rememberUndo(c("已删除节点", "Node deleted"))
            if form.chapters.indices.contains(chapter) {
                let name = form.chapters[chapter].nodes.first { $0.id == id }?.name ?? ""
                withAnimation(CheinMotion.pop) {
                    form.chapters[chapter].nodes.removeAll { $0.id == id }
                    form.chapters[chapter].blocks.removeAll { $0.type == "game" && $0.node == name }
                }
            }
            markDirty()
            buzz.play(.light)
        case .deleteRole(let index):
            if form.cast.indices.contains(index) {
                _ = withAnimation(CheinMotion.pop) { form.cast.remove(at: index) }
            }
            markDirty()
            report(c("已删除角色", "Character deleted"))
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 340_000_000)
                openSheet(.cast)
            }
        case .deleteTicket(let index):
            if form.tickets.indices.contains(index) {
                _ = withAnimation(CheinMotion.pop) { form.tickets.remove(at: index) }
            }
            markDirty()
            report(c("已删除票种", "Ticket type deleted"))
        case .saveEdit:
            go("submitting")
        case .realName:
            // With live data the support page opens; nothing is claimed.
            if liveSend != nil { return openPage("complaint") }
            report(c("已为你接入客服", "Connected you to support"))
        case .restoreDraft:
            liveRestoreOffer()
        case .missing(let key):
            goIssue(key)
        case .lock:
            break
        }
    }

    private var detailGaps: [String] {
        var gaps: [String] = []
        if form.desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { gaps.append("主题描述") }
        if form.coverV.isEmpty { gaps.append("竖版封面") }
        if form.cats.isEmpty { gaps.append("主题类别") }
        return gaps
    }

    private var detailMissingText: CheinCopy {
        let text = detailGaps.map { Self.english[$0] ?? $0 }.joined(separator: ", ")
        return c(detailGaps.joined(separator: "、"), text.isEmpty ? "Fill in the theme details" : text)
    }

    private var dateGaps: Int {
        // With live data the dates are filled for the server when the page has none (today, one year).
        if liveSend != nil { return 0 }
        return (form.startDate.isEmpty ? 1 : 0) + (form.endDate.isEmpty ? 1 : 0) + (form.merchantOpen && form.recruitDate.isEmpty ? 1 : 0)
    }

    private var identityGaps: Int {
        if liveSend != nil { return liveIdentityGaps }
        return (form.realName.isEmpty ? 1 : 0) + (form.idNo.isEmpty ? 1 : 0)
    }

    private var ticketGapTotal: Int {
        // r2 publish-topic (zzz-r2-1219f-b.js `ticketMissing`): no ticket type is one open item, not four.
        // A pass route sells no ticket types, as in `issues`.
        dateGaps + (form.tickets.isEmpty && !passRoute ? 1 : 0) + identityGaps
    }

    private var issues: [Issue] {
        var list: [Issue] = []
        if form.name.trimmingCharacters(in: .whitespaces).isEmpty {
            list.append(Issue(key: "name", label: c("主题名称", "Theme name"), whereText: c("创作 · 顶部标题", "Create · Top title")))
        }
        for gap in detailGaps {
            list.append(Issue(key: "detail", label: show(gap), whereText: c("主题详情", "Theme details")))
        }
        if form.chapters.isEmpty {
            list.append(Issue(key: "chapters", label: c("至少创建一个章节", "Create at least one chapter"), whereText: c("创作 · 章节", "Create · Chapter")))
        }
        for (index, chapter) in form.chapters.enumerated() where chapter.nodes.isEmpty {
            let title = chTitle(chapter, index)
            list.append(Issue(key: "chapters", label: c("\(title.zh) 还没有节点", "\(title.en) has no stops yet"), whereText: c("创作 · 章节", "Create · Chapter")))
        }
        if liveSend == nil, form.startDate.isEmpty { list.append(Issue(key: "dates", label: c("开始日期", "Start date"), whereText: c("票务设置 · 档期", "Ticketing settings · Schedule"))) }
        if liveSend == nil, form.endDate.isEmpty { list.append(Issue(key: "dates", label: c("结束日期", "End date"), whereText: c("票务设置 · 档期", "Ticketing settings · Schedule"))) }
        let pass = passRoute
        if liveSend == nil, form.merchantOpen && form.recruitDate.isEmpty && !pass {
            list.append(Issue(key: "dates", label: c("招商截止日期", "Recruitment deadline"), whereText: c("票务设置 · 档期", "Ticketing settings · Schedule")))
        }
        if form.tickets.isEmpty, !pass {
            list.append(Issue(key: "tickets", label: c("至少添加一个票种", "Add at least one ticket type"), whereText: c("票务设置 · 票务", "Ticketing settings · Tickets")))
        }
        if liveSend != nil, pass, form.club.isEmpty {
            list.append(Issue(key: "club", label: c("请选择归属俱乐部", "Choose the owning club"), whereText: c("主题详情 · 归属俱乐部", "Theme details · Owning club")))
        }
        if identityGaps > 0 {
            list.append(Issue(key: "identity", label: c("发布者实名", "Publisher's real name"), whereText: c("票务设置 · 发布者实名", "Ticketing settings · Publisher real name")))
        }
        if livePublish {
            let gaps = L18TopicWire.gaps(chapters: form.chapters, tickets: form.tickets, freeExplore: form.playMode == 2, templates: templateChecks,
                                         pass: pass, end: form.endDate)
            for gap in gaps {
                let label = gap.label { form.chapters.indices.contains($0) ? chTitle(form.chapters[$0], $0) : c("章节", "Chapter") }
                let place: CheinCopy
                switch gap.key {
                case "tickets": place = c("票务设置 · 票务", "Ticketing settings · Tickets")
                case "dates": place = c("票务设置 · 档期", "Ticketing settings · Schedule")
                case "detail": place = c("主题详情", "Theme details")
                default: place = c("创作 · 章节", "Create · Chapter")
                }
                if !list.contains(where: { $0.label == label }) { list.append(Issue(key: gap.key, label: label, whereText: place)) }
            }
        }
        return list
    }

    private var nameBinding: Binding<String> {
        Binding(get: { form.name }, set: { new in
            // the title is one paragraph: Return ends editing instead of adding a line
            if new.contains("\n") { titleFocus = false }
            let next = String(new.replacingOccurrences(of: "\n", with: "").prefix(30))
            // Focus alone writes the same text back: not a change (QA-514).
            guard next != form.name else { return }
            form.name = next
            markDirty()
        })
    }
    private var descBinding: Binding<String> { Binding(get: { form.desc }, set: { new in
        let next = String(new.prefix(200))
        guard next != form.desc else { return }
        form.desc = next
        markDirty()
    }) }
    private var plotBinding: Binding<String> { Binding(get: { form.plot }, set: { new in
        guard new != form.plot else { return }
        form.plot = new
        markDirty()
    }) }
    private var realNameBinding: Binding<String> { Binding(get: { form.realName }, set: { liveCheckAccount(); form.realName = $0; markDirty() }) }
    private var idBinding: Binding<String> { Binding(get: { form.idNo }, set: { liveCheckAccount(); form.idNo = String($0.prefix(18)); markDirty() }) }
    private var merchantBinding: Binding<Bool> { Binding(get: { form.merchantOpen }, set: { form.merchantOpen = $0; markDirty() }) }
    private var clubInviteBinding: Binding<Bool> { Binding(get: { form.clubInvite }, set: { form.clubInvite = $0; markDirty() }) }
    private var teamBinding: Binding<Bool> { Binding(get: { form.teamOn }, set: { form.teamOn = $0; markDirty() }) }
    private var squareBinding: Binding<Bool> { Binding(get: { form.square }, set: { form.square = $0; markDirty() }) }
    private var castNamedBinding: Binding<Bool> { Binding(get: { form.castNamed }, set: { form.castNamed = $0; markDirty() }) }
    private var castOnBinding: Binding<Bool> {
        Binding(get: { form.castOn }, set: { new in
            form.castOn = new
            markDirty()
            report(new ? c("角色已露面", "Role revealed") : c("角色已隐藏，角色都留着", "Role hidden, all roles kept"))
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
            markDirty()
        })
    }

    private func identNameBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.idents.indices.contains(index) ? form.idents[index].name : "" }, set: { new in
            guard form.idents.indices.contains(index) else { return }
            form.idents[index].name = new
            markDirty()
        })
    }

    private func identNoteBinding(_ index: Int) -> Binding<String> {
        Binding(get: { form.idents.indices.contains(index) ? form.idents[index].note : "" }, set: { new in
            guard form.idents.indices.contains(index) else { return }
            form.idents[index].note = new
            markDirty()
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
    private var ticketMeetingBinding: Binding<String> { Binding(get: { ticketEdit?.meetingPoint ?? "" }, set: { ticketEdit?.meetingPoint = String($0.prefix(64)) }) }
    /// 集合地点 starts as the route's first stop.
    private var firstStopName: String { form.chapters.lazy.flatMap(\.nodes).first?.name ?? "" }

    private func markDirty() { if form.saved != "saved" { form.saved = "local" } }
    private func nid(_ prefix: String) -> String { seq += 1; return "\(prefix)-\(seq)" }
    private func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }
    private func show(_ text: String) -> CheinCopy { c(text, Self.english[text] ?? text) }
    private func report(_ copy: CheinCopy) {
        withAnimation(CheinMotion.pop) { toast = copy }
        toastToken += 1
    }

    private func missCount(_ n: Int) -> CheinCopy {
        c("* 还有 \(n) 项未填", n == 1 ? "* 1 item to fill in" : "* \(n) items to fill in")
    }

    private func modeName(_ mode: Int) -> CheinCopy {
        mode == 2 ? c("自由探索", "Free Explore") : c("城市定向", "City Orienteering")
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
        guard let parts = L18TopicDates.parts(value) else { return c("未设置", "Not set") }
        let time: String = parts.time.map { " \($0)" } ?? ""
        return c("\(parts.month)月\(parts.day)日\(time)", "\(Self.monthEn[parts.month] ?? "") \(parts.day)\(time)")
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
        case "dialogue", "line": c("对白", "Dialogue")
        default: c("玩法节点", "Game stop")
        }
    }

    // MARK: live theme settings (L18TopicTheme.swift)

    /// What the page can show of the stored route's theme values: read with the route, or a new route's defaults.
    private var liveStored: L18TopicStoredTheme { liveStoredRead ?? (editTopicID == nil ? .newRoute : .unknown) }

    private var liveStopCount: Int { form.chapters.reduce(0) { (sum: Int, chapter: Chapter) -> Int in sum + chapter.nodes.count } }

    /// 通关条件 to show: nil hides it (a free-explore route, or a stored rule the page can't show).
    private var liveClearRule: L18TopicClearRule? {
        guard liveSend != nil, form.playMode == 1 else { return nil }
        return L18TopicThemeRules.clearRule(form.theme, stored: liveStored)
    }

    private var liveClearLine: CheinCopy? {
        guard let rule = liveClearRule else { return nil }
        if rule.all { return c("完成全部节点即通关", "Complete all nodes to clear") }
        return c("完成 \(rule.count) 个节点即通关", "Complete \(cheinCount(rule.count, "stop", "stops")) to clear")
    }

    private var liveLook: L18TopicLook? {
        guard liveSend != nil else { return nil }
        return L18TopicThemeRules.look(form.theme, stored: liveStored, chapterIDs: form.chapters.map(\.id))
    }

    private func liveStyleIndex(_ look: L18TopicLook) -> Int { L18TopicLook.styles.firstIndex(of: look.style) ?? 0 }

    private func livePaletteIndex(_ look: L18TopicLook) -> Int? { L18TopicLook.palettes.firstIndex(of: look.palette) }

    private func liveLookValue(_ look: L18TopicLook) -> CheinCopy {
        let style: CheinCopy = styleName(liveStyleIndex(look))
        guard let palette = livePaletteIndex(look) else { return style }
        return c("\(style.zh) · \(Self.paletteNames[palette].0)", "\(style.en) · \(Self.paletteNames[palette].1)")
    }

    private static let weatherNames: [CheinCopy] = [
        CheinCopy(zh: "晴", en: "Clear"), CheinCopy(zh: "雨", en: "Rain"), CheinCopy(zh: "暴风", en: "Storm"), CheinCopy(zh: "沙暴", en: "Sandstorm")
    ]
    private static let timeNames: [CheinCopy] = [
        CheinCopy(zh: "清晨", en: "Dawn"), CheinCopy(zh: "正午", en: "Noon"), CheinCopy(zh: "黄昏", en: "Dusk"), CheinCopy(zh: "夜晚", en: "Night")
    ]

    private func liveTimeName(_ time: String) -> CheinCopy {
        guard let index = L18TopicLook.times.firstIndex(of: time) else { return c("未设置", "Not set") }
        return Self.timeNames[index]
    }

    private func liveSetLook(_ change: (inout L18TopicLookEdits) -> Void) {
        lockOr {
            var edits: L18TopicThemeEdits = form.theme ?? L18TopicThemeEdits()
            var look: L18TopicLookEdits = edits.look ?? L18TopicLookEdits()
            change(&look)
            edits.look = look
            withAnimation(CheinMotion.pop) { form.theme = edits }
            markDirty()
        }
    }

    private func liveMenuRow<Items: View>(icon: String?, title: CheinCopy, value: CheinCopy, @ViewBuilder items: () -> Items) -> some View {
        let content: Items = items()
        return Menu {
            content
        } label: {
            staticRow(icon: icon, title: title) {
                L18Label(copy: value, style: .body, color: CheinColor.textPrimary, align: .trailing)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .contentShape(Rectangle())
        }
        .menuIndicator(.hidden)
        .tint(CheinColor.textPrimary)
        .accessibilityLabel(c("\(title.zh)：\(value.zh)", "\(title.en): \(value.en)").text(lang))
    }

    /// Live 画面风格: style and palette; for 末世 its weather and each chapter's time of day.
    private var liveLookSheet: some View {
        let look: L18TopicLook = liveLook ?? .newRoute
        let style: Int = liveStyleIndex(look)
        let palette: Int? = livePaletteIndex(look)
        return VStack(spacing: 0) {
            sheetHead(c("画面风格", "Visual style"), onLeading: { dismissCover() }) {
                confirmGlass { closeSheet() }
            }
            sheetScroll {
                ZStack(alignment: .bottomLeading) {
                    styleBackground(style)
                    if let palette {
                        Circle()
                            .fill(Self.paletteColor[palette % Self.paletteColor.count])
                            .frame(width: 22, height: 22)
                            .padding(CheinRadius.m - 2)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    }
                }
                .frame(height: 120)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent - 2)
                .animation(CheinMotion.glass, value: style)
                .accessibilityHidden(true)
                labeled(c("风格", "Style")) {
                    segment(Self.styleNames, selected: style, label: { c("选择\($0.zh)风格", "Choose the \($0.en) style") }) { pick in
                        liveSetLook { $0.style = L18TopicLook.styles[pick] }
                    }
                }
                labeled(c("配色", "Colors")) {
                    HStack(spacing: CheinRadius.xs + 2) {
                        ForEach(Self.paletteNames.indices, id: \.self) { index in
                            Button {
                                liveSetLook { $0.palette = L18TopicLook.palettes[index] }
                            } label: {
                                VStack(spacing: 4) {
                                    CheinRadius.continuous(CheinRadius.m)
                                        .fill(Self.paletteColor[index % Self.paletteColor.count])
                                        .frame(width: 36, height: 36)
                                        .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(palette == index ? CheinColor.textPrimary : Color.clear, lineWidth: 2))
                                    L18Label(copy: c(Self.paletteNames[index].0, Self.paletteNames[index].1), style: .caption, color: palette == index ? CheinColor.textPrimary : CheinColor.textSecondary, align: .center)
                                }
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                            }
                            .buttonStyle(L18TopicEdPress(scale: 0.9))
                            .accessibilityLabel(c("配色：\(Self.paletteNames[index].0)", "Colors: \(Self.paletteNames[index].1)").text(lang))
                            .accessibilityAddTraits(palette == index ? .isSelected : [])
                        }
                    }
                    .animation(CheinMotion.pop, value: palette)
                    .cheinHaptic(.selection, trigger: palette)
                }
                if look.style == L18TopicLook.survival, look.weather != nil || look.times != nil {
                    group {
                        if let weather = look.weather {
                            let index: Int = L18TopicLook.weathers.firstIndex(of: weather) ?? 0
                            liveMenuRow(icon: "cloud.rain", title: c("天气", "Weather"), value: Self.weatherNames[index]) {
                                ForEach(L18TopicLook.weathers.indices, id: \.self) { option in
                                    Button(Self.weatherNames[option].text(lang)) {
                                        liveSetLook { $0.weather = L18TopicLook.weathers[option] }
                                    }
                                }
                            }
                        }
                        if let times = look.times {
                            ForEach(Array(form.chapters.enumerated()), id: \.element.id) { index, chapter in
                                if look.weather != nil || index > 0 { L18TopicEdSeparator() }
                                liveMenuRow(icon: "clock", title: chTitle(chapter, index), value: liveTimeName(index < times.count ? times[index] : "")) {
                                    ForEach(L18TopicLook.times.indices, id: \.self) { option in
                                        Button(Self.timeNames[option].text(lang)) {
                                            liveSetLook { $0.times = ($0.times ?? [:]).merging([chapter.id: L18TopicLook.times[option]]) { _, new in new } }
                                        }
                                    }
                                    Button(c("未设置", "Not set").text(lang)) {
                                        liveSetLook { $0.times = ($0.times ?? [:]).merging([chapter.id: ""]) { _, new in new } }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.bottom, CheinRadius.s)
                }
            }
        }
    }

    private var liveMerchantPool: Bool? {
        guard liveSend != nil, let was = liveStored.merchantPool else { return nil }
        return form.theme?.merchantPool ?? was
    }

    /// 邀请俱乐部带队: city routes with no owning club chosen on the page.
    private var liveClubLead: Bool? {
        guard liveSend != nil, form.playMode == 1, form.club.isEmpty, let was = liveStored.clubLead else { return nil }
        return form.theme?.clubLead ?? was
    }

    private func liveFlagBinding(_ shown: Bool, _ key: WritableKeyPath<L18TopicThemeEdits, Bool?>) -> Binding<Bool> {
        Binding(get: { shown }, set: { on in
            lockOr {
                var edits: L18TopicThemeEdits = form.theme ?? L18TopicThemeEdits()
                edits[keyPath: key] = on
                withAnimation(CheinMotion.pop) { form.theme = edits }
                markDirty()
            }
        })
    }

    private func liveVisitData() -> (any L18TopicVisitData)? {
        CheinData.resolve(L18PublishData.self) as? any L18TopicVisitData
    }

    private func liveReadVisits() async {
        guard form.playMode == 2, let topicID = liveSend?.topicID, let data = liveVisitData() else {
            liveVisits = nil
            return
        }
        let rows: [L18StopVisit]? = await data.l18StopVisits(topicID: topicID)
        guard !Task.isCancelled else { return }
        liveVisits = rows.map { L18TopicVisits.byStop($0) }
    }

    private static let visitMethods: [L18StopVisit.Method] = [.gps, .scan, .online]

    private func liveVisitSection(_ visit: L18StopVisit) -> some View {
        let radius: Int = visit.radius ?? L18StopVisit.radii[0]
        let selected: Int = Self.visitMethods.firstIndex(of: visit.method) ?? 0
        return labeled(c("到访方式", "Visit method")) {
            segment([c("GPS（默认）", "GPS (default)"), c("扫码", "Scan"), c("仅线上", "Online only")], selected: selected, label: { c("到访方式选\($0.zh)", "Visit method: \($0.en)") }) { pick in
                liveSaveVisit(visit, method: Self.visitMethods[pick], radius: radius)
            }
            .disabled(liveVisitBusy)
            if visit.method == .gps {
                HStack {
                    L18Label(copy: c("范围（米）", "Radius (m)"), style: .footnote, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    if liveVisitBusy { ProgressView().accessibilityLabel(c("正在保存", "Saving").text(lang)) }
                    stepper(radius, text: c("\(radius) 米", "\(radius) m"), range: L18StopVisit.radii[0]...L18StopVisit.radii[L18StopVisit.radii.count - 1], step: 100) { value in
                        liveSaveVisit(visit, method: .gps, radius: value)
                    }
                    .disabled(liveVisitBusy)
                }
                .padding(.top, CheinRadius.xs + 2)
                .transition(.l18TopicInsert)
            }
        }
    }

    /// One request per tap; the page shows the new value only after the server took it.
    private func liveSaveVisit(_ visit: L18StopVisit, method: L18StopVisit.Method, radius: Int) {
        guard !liveVisitBusy, let topicID = liveSend?.topicID, let data = liveVisitData() else { return }
        lockOr {
            liveVisitBusy = true
            Task { @MainActor in
                let result: L18StopVisitSave = await data.l18SaveStopVisit(topicID: topicID, stopID: visit.stopID, method: method,
                                                                           radius: method == .gps ? radius : nil)
                liveVisitBusy = false
                switch result {
                case .saved(let rows):
                    if rows.contains(where: { $0.stopID == visit.stopID }) {
                        liveVisits = L18TopicVisits.byStop(rows)
                    } else {
                        liveVisits?[visit.stopID] = L18StopVisit(stopID: visit.stopID, method: method, radius: method == .gps ? radius : nil, hasPlace: visit.hasPlace)
                    }
                    report(c("到访方式已保存", "Visit method saved"))
                case .refused(let message):
                    let line: String = String((message ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
                    report(c(line.isEmpty ? "未能保存到访方式" : line, "Visit method not saved"))
                case .needsPlace:
                    report(c("该节点没有坐标，不能使用 GPS", "This stop has no location for GPS"))
                case .unconfirmed(let rows):
                    if let rows { liveVisits = L18TopicVisits.byStop(rows) }
                    report(c("未确认是否已保存，请查看后再试", "Not confirmed. Check, then try again"))
                case .failed:
                    report(c("未能保存到访方式", "Visit method not saved"))
                }
            }
        }
    }

    /// 玩家组队 to show: nil hides it (a free-explore route, or stored values the page can't show).
    private var liveTeam: L18TopicTeam? {
        guard liveSend != nil, form.playMode == 1 else { return nil }
        return L18TopicThemeRules.team(form.theme, stored: liveStored)
    }

    private var liveTeamOnBinding: Binding<Bool> {
        Binding(get: { (liveTeam?.mode ?? 0) != 0 }, set: { on in
            guard let team = liveTeam else { return }
            liveSetTeam(L18TopicTeam(mode: on ? (team.mode == 0 ? 1 : team.mode) : 0, maximum: team.maximum))
        })
    }

    private func liveSetTeam(_ team: L18TopicTeam) {
        lockOr {
            var edits: L18TopicThemeEdits = form.theme ?? L18TopicThemeEdits()
            edits.team = team
            withAnimation(CheinMotion.pop) { form.theme = edits }
            markDirty()
        }
    }

    private func liveSetClear(_ rule: L18TopicClearRule) {
        var edits: L18TopicThemeEdits = form.theme ?? L18TopicThemeEdits()
        edits.clearRule = rule
        withAnimation(CheinMotion.pop) { form.theme = edits }
        markDirty()
    }

    private func liveClearSection(_ rule: L18TopicClearRule) -> some View {
        let range: ClosedRange<Int> = L18TopicThemeRules.countRange(totalStops: liveStopCount)
        let count: Int = min(rule.count, range.upperBound)
        return labeled(c("通关条件", "Clear conditions")) {
            segment([c("完成全部节点", "Complete all nodes"), c("完成大部分节点", "Complete most nodes")], selected: rule.all ? 0 : 1) { pick in
                lockOr {
                    let next: L18TopicClearRule = pick == 0 ? .everyStop
                        : L18TopicClearRule(all: false, count: L18TopicThemeRules.firstCount(totalStops: liveStopCount))
                    liveSetClear(next)
                }
            }
            if !rule.all {
                HStack {
                    L18Label(copy: c("至少完成的节点数", "Stops to complete"), style: .footnote, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    stepper(count, text: c("\(count) 个节点", cheinCount(count, "stop", "stops")), range: range) { value in
                        lockOr { liveSetClear(L18TopicClearRule(all: false, count: value)) }
                    }
                }
                .padding(.top, CheinRadius.xs + 2)
                .transition(.l18TopicInsert)
            }
        }
    }

    /// Live: what the server refuses to change is not opened for typing. A route that is only to be read (its sale has
    /// started, or parts of it can't be shown here) says so; an approved one keeps its dates, stops and tickets (QA-481).
    private func stopsLockedEdit() -> Bool {
        guard liveReadOnly || liveLimited else { return false }
        buzz.play(.warning)
        askLock()
        return true
    }

    private func lockOr(_ run: () -> Void) {
        guard !stopsLockedEdit() else { return }
        if isLocked {
            buzz.play(.warning)
            askLock()
        } else {
            run()
        }
    }

    private func askLock() {
        if liveReadOnly || liveLimited {
            ask = L18Ask(
                title: liveReadOnly ? c("仅可查看", "View only") : c("该项不可修改", "This can't be changed"),
                message: liveReadOnly ? c("该主题目前不可修改。", "This theme can't be changed right now.")
                    : c("主题已通过审核，日期、章节、节点、票种和价格不能再修改。", "The theme is approved. Its dates, chapters, stops, ticket types and prices can no longer be changed."),
                confirm: L18Copy.gotIt,
                cancel: nil,
                danger: false,
                action: .lock
            )
            return
        }
        ask = L18Ask(
            title: c("这些改动存不下来", "These changes can't be saved"),
            message: c("主题已过审开卖，开始/结束日期、章节节点结构、票种与价格都不能再改了。要改这些只能先下架 → 退款 → 重发。其余文案与图片的修改可以正常保存。", "This theme is approved and on sale. Start/end dates, chapter and node structure, ticket types and prices can no longer be changed. To change them, unpublish → refund → republish. Other text and image edits can still be saved."),
            confirm: L18Copy.gotIt,
            cancel: nil,
            danger: false,
            action: .lock
        )
    }

    private func askSave() {
        // An approved theme has no second version waiting for a review: an allowed change is public at once, and the
        // theme is hidden while its text or pictures are being checked.
        if liveLimited {
            ask = L18Ask(
                title: c("保存修改？", "Save changes?"),
                message: c("修改立即对玩家公开。内容检查完成前，主题可能暂不展示。", "Players see the changes right away. The theme may be hidden until the content check is done."),
                confirm: c("保存", "Save"),
                cancel: L18Copy.cancel,
                danger: false,
                action: .saveEdit
            )
            return
        }
        ask = L18Ask(
            title: c("保存修改后需重新审核", "Changes must be reviewed again after saving"),
            message: c("主题与引用的玩法将一起审核。", "The theme and its referenced games are reviewed together."),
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
            title: c("清空本地草稿？", "Clear local drafts?"),
            message: c("本机保存的内容会被清空，云端草稿不受影响。", "Content saved on this device will be cleared. Cloud drafts are not affected."),
            confirm: c("清空", "Clear"),
            cancel: L18Copy.cancel,
            danger: true,
            action: .clearDraft
        )
    }

    private func askRealName() {
        ask = L18Ask(
            title: c("修改实名", "Change real name"),
            message: c("修改实名请联系客服，工作日 10:00–19:00 在线。", "To change your real name, contact support, online weekdays 10:00–19:00."),
            confirm: c("联系客服", "Contact support"),
            cancel: L18Copy.cancel,
            danger: false,
            action: .realName
        )
    }

    private func cancelDraftSave() {
        draftTask?.cancel()
        draftTask = nil
        if busy == "draft" { busy = nil }
    }

    private func saveDraft(thenLeave: Bool = false) {
        guard busy == nil else { return }
        if sheet != nil || menu != nil {
            closeSheet()
        }
        let snapshot = form
        withAnimation(CheinMotion.glass) { busy = "draft" }
        if liveSend != nil {
            // Not kept in `draftTask`: leaving the state must not cancel a save that is being written.
            Task { @MainActor [origin = live] in await liveSaveDraft(snapshot, origin: origin, thenLeave: thenLeave) }
            return
        }
        draftTask = Task { @MainActor [origin = live] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled else { return }
            draftTask = nil
            withAnimation(CheinMotion.glass) { busy = nil }
            guard live == origin, form == snapshot else { return }
            buzz.play(.success)
            form.saved = "saved"
            baseline = form
            if thenLeave { return leave() }
            // 主题信息 (kit) stays on its form; the editor shows its draft banner.
            if !origin.hasPrefix("f-") { go("draft") }
            report(c("已保存草稿", "Draft saved"))
        }
    }

    /// A button that shows a spinner for a moment (`data-busy`), then lands with a success haptic.
    private func runBusy(_ key: String, nanos: UInt64, then: @escaping () -> Void) {
        guard busy == nil else { return }
        withAnimation(CheinMotion.glass) { busy = key }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: nanos)
            withAnimation(CheinMotion.glass) { busy = nil }
            buzz.play(.success)
            then()
        }
    }

    private func retryPublish() {
        runBusy("retry", nanos: 600_000_000) {
            go("submitting")
        }
    }

    private func go(_ next: String) {
        guard next != live else { return }
        if next == "submitting" { liveProblem = nil }
        withAnimation(CheinMotion.push) { live = next }
    }

    /// The sheets that change what an approved theme keeps. Reading (预览, 剧情) stays open.
    private static let lockedSheets: Set<Sheet> = [.mode, .chapter, .node, .games, .loc, .ticket, .date, .story, .fork]

    private func openSheet(_ kind: Sheet) {
        // The one door of every editor, from the page and from the preview.
        if Self.lockedSheets.contains(kind) || (kind == .detail && liveReadOnly), stopsLockedEdit() { return }
        withAnimation(CheinMotion.sheet) { sheet = kind }
    }

    private func closeSheet() {
        focusBlock = nil
        guard sheet != nil || share != nil else { return }
        withAnimation(CheinMotion.sheet) {
            sheet = nil
            sheetBehind = nil
            share = nil
        }
        buzz.play(.light)
    }

    private func attemptPublish() {
        let list = issues
        let hadSheet = sheet != nil
        closeSheet()
        let delay: UInt64 = hadSheet ? 320_000_000 : 0
        if !list.isEmpty {
            let shown = list.prefix(5).map { $0.label.zh }.joined(separator: "、")
            let shownEn = list.prefix(5).map { $0.label.en }.joined(separator: ", ")
            let more = list.count > 5
            buzz.play(.warning)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: delay)
                ask = L18Ask(
                    title: c("还有 \(list.count) 项未填", list.count == 1 ? "1 item not filled in" : "\(list.count) items not filled in"),
                    message: c("\(shown)\(more ? " 等" : "")。填完后才能发布。", "\(shownEn)\(more ? ", and more" : ""). You can publish once everything is filled in."),
                    confirm: L18Copy.fillIn,
                    cancel: nil,
                    danger: false,
                    action: .missing(list[0].key)
                )
            }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: delay)
            if editsSentTheme {
                askSave()
            } else {
                go("submitting")
            }
        }
    }

    private func goIssue(_ key: String) {
        closeSheet()
        switch key {
        case "detail", "club":
            go("normal")
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 340_000_000)
                openSheet(.detail)
            }
        case "name", "chapters":
            go("normal")
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000)
                scrollTarget = key == "name" ? "fabu-name" : "fabu-chapters"
                if key == "name" { titleFocus = true }
            }
        default:
            let target = key == "dates" ? "fabu-dates" : key == "tickets" ? "fabu-tickets" : "fabu-identity"
            // `P.nav.setState('step3')`: from `failed` too, so the banner gives way to the section
            go("step3")
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 380_000_000)
                scrollTarget = target
            }
        }
    }

    private func beginChapter(opening: Bool) {
        chapterEditIndex = -1
        chapterEdit = Chapter.fresh(id: nid("ch"), title: opening ? "序章" : "", opening: opening)
        openSheet(.chapter)
    }

    private func beginChapterEdit(_ index: Int) {
        guard !stopsLockedEdit() else { return }
        guard form.chapters.indices.contains(index) else { return }
        chapterEditIndex = index
        chapterEdit = form.chapters[index]
        openSheet(.chapter)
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
        closeSheet()
        if chapterEditIndex < 0 {
            withAnimation(CheinMotion.pop) {
                if chapter.opening { form.chapters.insert(chapter, at: 0) } else { form.chapters.append(chapter) }
            }
            report(chapter.opening ? c("已添加序章", "Prologue added") : c("已添加章节", "Chapter added"))
            let target = chapter.id
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 60_000_000)
                scrollTarget = target
            }
        } else if form.chapters.indices.contains(chapterEditIndex) {
            withAnimation(CheinMotion.pop) { form.chapters[chapterEditIndex] = chapter }
            report(c("章节已保存", "Chapter saved"))
        }
        markDirty()
    }

    private func askDeleteChapter() {
        guard let chapter = chapterEdit else { return }
        let title = chTitle(chapter, max(0, chapterEditIndex))
        closeSheet()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            ask = L18Ask(
                title: c("确认删除章节", "Confirm delete chapter"),
                message: c("「\(title.zh)」及其 \(chapter.nodes.count) 个节点会被删除。删除后 5 秒内可以撤销。", "“\(title.en)” and its \(chapter.nodes.count) \(chapter.nodes.count == 1 ? "stop" : "stops") will be deleted. You can undo for a few seconds."),
                confirm: L18Copy.delete,
                cancel: L18Copy.cancel,
                danger: true,
                action: .deleteChapter(chapter.id)
            )
        }
    }

    private func beginNode(_ index: Int, skipStoryCheck: Bool = false) {
        guard form.chapters.indices.contains(index) else { return }
        let chapter = form.chapters[index]
        if !skipStoryCheck, form.playMode == 1, !Self.storyWritten(chapter) {
            closeSheet()
            buzz.play(.warning)
            report(c("先写这一章的剧情，再创建节点", "Write this chapter's story first, then create nodes"))
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 360_000_000)
                openStory(index)
            }
            return
        }
        nodeChapter = index
        nodeIndex = -1
        nodeDirect = false
        nodeEdit = Stop(id: nid("n"), name: "", addr: "", game: "", desc: "", visit: 0, radius: 300, photos: 0)
        gameQuery = ""
        locQuery = ""
        openSheet(.node)
    }

    private func beginNodeEdit(_ chapter: Int, _ index: Int) {
        guard !stopsLockedEdit() else { return }
        guard form.chapters.indices.contains(chapter), form.chapters[chapter].nodes.indices.contains(index) else { return }
        nodeChapter = chapter
        nodeIndex = index
        nodeDirect = false
        nodeEdit = form.chapters[chapter].nodes[index]
        gameQuery = ""
        locQuery = ""
        openSheet(.node)
    }

    /// Tapping a stop's place line opens the place list straight away (`loc-direct`).
    private func beginPlaceDirect(_ chapter: Int, _ index: Int) {
        guard !stopsLockedEdit() else { return }
        guard form.chapters.indices.contains(chapter), form.chapters[chapter].nodes.indices.contains(index) else { return }
        nodeChapter = chapter
        nodeIndex = index
        nodeDirect = true
        nodeEdit = form.chapters[chapter].nodes[index]
        locQuery = ""
        openSheet(.loc)
    }

    private func saveNode() {
        guard var node = nodeEdit else { return }
        if node.name.trimmingCharacters(in: .whitespaces).isEmpty {
            report(c("请填写节点名称", "Enter a node name"))
            return
        }
        if node.game.isEmpty, !livePublish { node.game = Self.games[0].title }
        guard form.chapters.indices.contains(nodeChapter) else { return }
        closeSheet()
        if nodeIndex < 0 {
            withAnimation(CheinMotion.pop) {
                form.chapters[nodeChapter].nodes.append(node)
                form.chapters[nodeChapter].blocks.append(Block(id: nid("b"), type: "game", text: "", node: node.name, playing: false, img: 0))
            }
            report(c("已添加节点", "Node added"))
        } else if form.chapters[nodeChapter].nodes.indices.contains(nodeIndex) {
            let old = form.chapters[nodeChapter].nodes[nodeIndex].name
            form.chapters[nodeChapter].nodes[nodeIndex] = node
            for bi in form.chapters[nodeChapter].blocks.indices where form.chapters[nodeChapter].blocks[bi].type == "game" && form.chapters[nodeChapter].blocks[bi].node == old {
                form.chapters[nodeChapter].blocks[bi].node = node.name
            }
            report(c("节点已保存", "Stop saved"))
        }
        markDirty()
    }

    private func askDeleteNode() {
        guard let node = nodeEdit else { return }
        let chapter = nodeChapter
        closeSheet()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            ask = L18Ask(
                title: c("确认删除节点", "Confirm delete stop"),
                message: c("删除「\(node.name)」。删除后 5 秒内可以撤销，过后不可恢复。", "Delete “\(Self.english[node.name] ?? node.name)”. You can undo for a few seconds; after that it can't be restored."),
                confirm: L18Copy.delete,
                cancel: L18Copy.cancel,
                danger: true,
                action: .deleteNode(node.id, chapter)
            )
        }
    }

    private func pickPlace(_ place: Place) {
        buzz.play(.selection)
        if nodeDirect {
            guard form.chapters.indices.contains(nodeChapter), form.chapters[nodeChapter].nodes.indices.contains(nodeIndex) else { return }
            let old = form.chapters[nodeChapter].nodes[nodeIndex].name
            form.chapters[nodeChapter].nodes[nodeIndex].name = place.name
            form.chapters[nodeChapter].nodes[nodeIndex].addr = place.addr
            form.chapters[nodeChapter].nodes[nodeIndex].latitude = place.latitude
            form.chapters[nodeChapter].nodes[nodeIndex].longitude = place.longitude
            form.chapters[nodeChapter].nodes[nodeIndex].countryCode = place.countryCode
            form.chapters[nodeChapter].nodes[nodeIndex].timeZone = place.timeZone
            for bi in form.chapters[nodeChapter].blocks.indices where form.chapters[nodeChapter].blocks[bi].type == "game" && form.chapters[nodeChapter].blocks[bi].node == old {
                form.chapters[nodeChapter].blocks[bi].node = place.name
            }
            markDirty()
            closeSheet()
            nodeDirect = false
            report(c("地点已更新", "Place updated"))
            return
        }
        if nodeEdit?.name.isEmpty != false { nodeEdit?.name = place.name }
        nodeEdit?.addr = place.addr
        // Only a picked place carries a position (the samples have none).
        nodeEdit?.latitude = place.latitude
        nodeEdit?.longitude = place.longitude
        nodeEdit?.countryCode = place.countryCode
        nodeEdit?.timeZone = place.timeZone
        openSheet(.node)
    }

    private func beginTicket(child: Bool) {
        ticketIndex = -1
        ticketEdit = Ticket(id: nid("k"), name: child ? "亲子票" : "", price: child ? 59 : 39, stock: 50, child: child, saleStart: "", saleEnd: "", note: "",
                            meetingPoint: form.playMode == 1 ? firstStopName : "")
        openSheet(.ticket)
    }

    private func beginTicketEdit(_ index: Int) {
        guard !stopsLockedEdit() else { return }
        guard form.tickets.indices.contains(index) else { return }
        ticketIndex = index
        ticketEdit = form.tickets[index]
        if form.playMode == 1, ticketEdit?.meetingPoint.isEmpty == true { ticketEdit?.meetingPoint = firstStopName }
        openSheet(.ticket)
    }

    private func saveTicket() {
        guard var ticket = ticketEdit else { return }
        if ticket.name.trimmingCharacters(in: .whitespaces).isEmpty { ticket.name = ticket.child ? "亲子票" : "标准票" }
        closeSheet()
        if ticketIndex < 0 {
            withAnimation(CheinMotion.pop) { form.tickets.append(ticket) }
            report(c("已添加票种", "Ticket type added"))
        } else if form.tickets.indices.contains(ticketIndex) {
            form.tickets[ticketIndex] = ticket
            report(c("票种已保存", "Ticket type saved"))
        }
        markDirty()
    }

    private func askDeleteTicket() {
        guard ticketIndex >= 0 else { return }
        let index = ticketIndex
        closeSheet()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            ask = L18Ask(
                title: c("删除这个票种？", "Delete this ticket type?"),
                message: c("删除后玩家将看不到这个票种。", "Once deleted, players can no longer see this ticket type."),
                confirm: L18Copy.delete,
                cancel: L18Copy.cancel,
                danger: true,
                action: .deleteTicket(index)
            )
        }
    }

    private func beginRole(_ index: Int) {
        roleIndex = index
        if index < 0 {
            roleEdit = Role(id: nid("r"), name: "", identity: "", color: Int.random(in: 0..<Self.face.count), low: "", mid: "", high: "")
        } else if form.cast.indices.contains(index) {
            roleEdit = form.cast[index]
        }
        openSheet(.role)
    }

    private func saveRole() {
        guard let role = roleEdit else { return }
        if role.name.trimmingCharacters(in: .whitespaces).isEmpty {
            report(c("请填写名字", "Enter a name"))
            return
        }
        if roleIndex < 0 {
            withAnimation(CheinMotion.pop) { form.cast.append(role) }
            report(c("已添加角色", "Character added"))
        } else if form.cast.indices.contains(roleIndex) {
            form.cast[roleIndex] = role
            report(c("角色已保存", "Character saved"))
        }
        markDirty()
        openSheet(.cast)
    }

    private func askDeleteRole() {
        let index = roleIndex
        closeSheet()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            ask = L18Ask(
                title: c("删除这个角色？", "Delete this role?"),
                message: c("故事流里这个角色的对白会改为旁白。", "This character's dialogue in the story flow will become narration."),
                confirm: c("删除角色", "Delete role"),
                cancel: L18Copy.cancel,
                danger: true,
                action: .deleteRole(index)
            )
        }
    }

    private func openStory(_ index: Int) {
        guard !stopsLockedEdit() else { return }
        storyIndex = index
        if sheet != nil {
            closeSheet()
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 320_000_000)
                openSheet(.story)
            }
        } else {
            openSheet(.story)
        }
    }

    private func addBlock(_ index: Int, _ type: String) {
        guard form.chapters.indices.contains(index) else { return }
        if type == "game", form.chapters[index].nodes.isEmpty {
            beginNode(index, skipStoryCheck: true)
            return
        }
        var block = Block(id: nid("b"), type: type, text: "", node: "", playing: false, img: 0)
        if type == "branch" {
            if livePublish {
                block.options = [Fork(text: ""), Fork(text: "")]
            } else {
                block.text = "往哪边走？"
            }
        }
        if type == "audio" { block.text = "钟声采样.m4a" }
        if type == "game" { block.node = form.chapters[index].nodes[0].name }
        if type == "image" { block.img = form.chapters[index].blocks.count }
        withAnimation(CheinMotion.pop) { form.chapters[index].blocks.append(block) }
        buzz.play(.light)
        markDirty()
        storyEndTick += 1
        if type == "branch", livePublish {
            beginFork(index, block.id)
            forkIsNew = true
            return
        }
        if type == "text" {
            let id = block.id
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000)
                focusBlock = id
            }
        }
    }

    private func cycleCover(_ index: Int) {
        guard form.chapters.indices.contains(index) else { return }
        let current = form.chapters[index].cover ?? -1
        form.chapters[index].cover = current + 1
        buzz.play(.selection)
        markDirty()
        report(current < 0 ? c("已添加封面", "Cover added") : c("已更换封面", "Cover changed"))
    }

    private func insertImage() {
        guard let pickSel else {
            report(c("先选一张图片", "Pick a photo first"))
            return
        }
        guard form.chapters.indices.contains(pickChapter) else { return }
        let block = Block(id: nid("b"), type: "image", text: "", node: "", playing: false, img: pickSel)
        let chapter = pickChapter
        if live == "step2" {
            closeSheet()
        } else {
            openSheet(.story)
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(CheinMotion.pop) { form.chapters[chapter].blocks.append(block) }
            markDirty()
            storyEndTick += 1
            report(c("已插入图片", "Image inserted"))
        }
    }

    private func pickCover(_ path: String) {
        form.coverV = path
        markDirty()
        buzz.play(.selection)
        openSheet(.detail)
        report(c("已上传竖版封面", "Portrait cover uploaded"))
    }

    private func toggleCat(_ key: String) {
        if let index = form.cats.firstIndex(of: key) {
            form.cats.remove(at: index)
        } else if form.cats.count >= 3 {
            buzz.play(.warning)
            report(c("最多选择 3 个类别", "Choose up to 3 categories"))
            return
        } else {
            form.cats.append(key)
        }
        buzz.play(.selection)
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
            report(c("已埋下伏笔「钟楼的第十三声」", "Foreshadowing planted: “The Thirteenth Chime of the Clock Tower”"))
        } else {
            form.foreshadow = ""
            report(c("已移除伏笔", "Foreshadowing removed"))
        }
        markDirty()
    }

    private func openDate(_ target: String, current: String, backTicket: Bool) {
        var edit = DateEdit()
        let today = calendarToday
        edit.year = today.y
        edit.month = today.m
        edit.pickedYear = today.y
        edit.pickedMonth = today.m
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
        openSheet(.date)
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
                report(c("结束时间必须晚于开始时间", "End time must be after the start time"))
                return
            }
            if dateEdit.target == "saleStart" { ticketEdit?.saleStart = value }
            if dateEdit.target == "saleEnd" { ticketEdit?.saleEnd = value }
            openSheet(.ticket)
        } else if dateEdit.target == "start" && dateEdit.backTicket {
            // `date-ok` with `e.back`: only the sale window is checked; the meetup time is written as is
            form.startDate = value
            openSheet(.ticket)
        } else {
            if dateEdit.target == "end", !form.startDate.isEmpty, value <= form.startDate {
                report(c("结束时间必须晚于开始时间", "End time must be after the start time"))
                return
            }
            if dateEdit.target == "start", !form.endDate.isEmpty, value >= form.endDate {
                report(c("结束时间必须晚于开始时间", "End time must be after the start time"))
                return
            }
            if dateEdit.target == "recruit", !form.startDate.isEmpty, value > String(form.startDate.prefix(10)) {
                report(c("招商截止要早于开始日期", "Recruitment deadline must be before the start date"))
                return
            }
            if dateEdit.target == "start" { form.startDate = value }
            if dateEdit.target == "end" { form.endDate = value }
            if dateEdit.target == "recruit" { form.recruitDate = value }
            markDirty()
            closeSheet()
        }
        markDirty()
    }

    private func shiftMonth(_ delta: Int) {
        var month = dateEdit.month + delta
        var year = dateEdit.year
        if month < 1 { month = 12; year -= 1 }
        if month > 12 { month = 1; year += 1 }
        let today = calendarToday
        // Back only: a theme dated months ago opens on its own month and can still page forward to today.
        if delta < 0, year < today.y || (year == today.y && month < today.m) {
            buzz.play(.warning)
            report(c("不能早于本月", "Can't be earlier than this month"))
            return
        }
        withAnimation(CheinMotion.push) {
            dateEdit.year = year
            dateEdit.month = month
        }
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

    /// The date sheet's today: the real day in China time on the live page; the prototype's own day on the sample page.
    private var calendarToday: (y: Int, m: Int, d: Int) { liveSend == nil ? (2026, 12, 11) : L18TopicPass.today() }

    private func isPast(_ day: Int) -> Bool {
        let today = calendarToday
        return (dateEdit.year, dateEdit.month, day) < (today.y, today.m, today.d)
    }

    // MARK: undo

    /// Deletes keep a snapshot for `CheinUndo.window` seconds. Confirmed deletes show the in-page bar;
    /// drag-to-trash deletes show the floating pill.
    private func rememberUndo(_ label: CheinCopy, idents: [Ident]? = nil, roles: [Role]? = nil, floating: Bool = false) {
        undoSnap = form.chapters
        undoIdents = idents
        undoRoles = roles
        undoFloating = floating
        withAnimation(CheinMotion.pop) { undo = label }
        undoToken += 1
    }

    private func performUndo() {
        withAnimation(CheinMotion.pop) {
            if let undoIdents {
                form.idents = undoIdents
            } else if let undoRoles {
                form.cast = undoRoles
            } else {
                form.chapters = undoSnap
            }
            undo = nil
        }
        undoIdents = nil
        undoRoles = nil
        undoFloating = false
        undoToken += 1
        report(c("已撤销", "Undone"))
    }

    // MARK: drag to reorder / delete (dnd.js handlers)

    private func dropChapter(from: Int, to: Int, delete: Bool) {
        guard form.chapters.indices.contains(from) else { return }
        if delete {
            rememberUndo(c("已删除", "Deleted"), floating: true)
            form.chapters.remove(at: from)
            buzz.play(.light)
        } else {
            guard form.chapters.indices.contains(to) else { return }
            let item = form.chapters.remove(at: from)
            form.chapters.insert(item, at: to)
            report(c("已调整章节顺序", "Chapter order updated"))
        }
        markDirty()
    }

    private func dropNode(chapter: Int, from: Int, to: Int, delete: Bool) {
        guard form.chapters.indices.contains(chapter), form.chapters[chapter].nodes.indices.contains(from) else { return }
        if delete {
            rememberUndo(c("已删除", "Deleted"), floating: true)
            form.chapters[chapter].nodes.remove(at: from)
            buzz.play(.light)
        } else {
            guard form.chapters[chapter].nodes.indices.contains(to) else { return }
            let item = form.chapters[chapter].nodes.remove(at: from)
            form.chapters[chapter].nodes.insert(item, at: to)
            report(c("已调整节点顺序", "Stop order updated"))
        }
        markDirty()
    }

    private func dropBlock(chapter: Int, from: Int, to: Int, delete: Bool) {
        guard form.chapters.indices.contains(chapter), form.chapters[chapter].blocks.indices.contains(from) else { return }
        if delete {
            rememberUndo(c("已删除", "Deleted"), floating: true)
            form.chapters[chapter].blocks.remove(at: from)
            buzz.play(.light)
        } else {
            guard form.chapters[chapter].blocks.indices.contains(to) else { return }
            let item = form.chapters[chapter].blocks.remove(at: from)
            form.chapters[chapter].blocks.insert(item, at: to)
        }
        markDirty()
    }

    private func dropRole(from: Int, to: Int, delete: Bool) {
        guard form.cast.indices.contains(from) else { return }
        if delete {
            let snap = form.cast
            form.cast.remove(at: from)
            rememberUndo(c("已删除", "Deleted"), roles: snap, floating: true)
            buzz.play(.light)
        } else {
            guard form.cast.indices.contains(to) else { return }
            let item = form.cast.remove(at: from)
            form.cast.insert(item, at: to)
        }
        markDirty()
    }

    private func dropIdent(from: Int, to: Int, delete: Bool) {
        guard form.idents.indices.contains(from) else { return }
        if delete {
            let snap = form.idents
            form.idents.remove(at: from)
            rememberUndo(c("已删除", "Deleted"), idents: snap, floating: true)
            buzz.play(.light)
        } else {
            guard form.idents.indices.contains(to) else { return }
            let item = form.idents.remove(at: from)
            form.idents.insert(item, at: to)
        }
        markDirty()
    }

    /// An empty paragraph disappears when you leave it, as long as another paragraph remains.
    private func dropEmptyParagraph(_ id: String?) {
        guard let id else { return }
        for ci in form.chapters.indices {
            guard let bi = form.chapters[ci].blocks.firstIndex(where: { $0.id == id }) else { continue }
            let block = form.chapters[ci].blocks[bi]
            let texts = form.chapters[ci].blocks.filter { $0.type == "text" }.count
            guard block.type == "text", texts >= 2, block.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000)
                guard focusBlock != id, form.chapters.indices.contains(ci), let at = form.chapters[ci].blocks.firstIndex(where: { $0.id == id }) else { return }
                _ = withAnimation(CheinMotion.pop) { form.chapters[ci].blocks.remove(at: at) }
            }
            return
        }
    }

    // MARK: sheet layering

    /// True for the last open layer (the one a new menu, dialog or picker must be presented from).
    private func isTopLayer(_ layer: (sheet: Sheet?, share: CheinCopy?)) -> Bool {
        guard let top = coverLayers.last else { return false }
        return top.sheet == layer.sheet && top.share == layer.share
    }

    /// The menus, dialogs, the toast and the pickers, on one layer only: the page when no sheet is open, otherwise the
    /// last sheet layer (`CheinSheetHost` is a system sheet, which presents only from inside itself).
    private func topLayer(active: Bool, toastBottom: CGFloat) -> some ViewModifier {
        L18TopLayer(
            active: active,
            toastToken: toastToken,
            mediaPicking: $mediaPicking, mediaItem: $mediaItem,
            stopPicking: $stopPicking, stopPickItem: $stopPickItem,
            storyPicking: $storyPicking, storyPickItem: $storyPickItem,
            audioPicking: $audioPicking, audioTypes: Self.audioTypes,
            onAudio: { url in Task { @MainActor in await addStoryAudio(url) } }
        ) {
            ZStack {
                if let menu {
                    menuSheet(menu)
                        .id(menu)
                        .zIndex(4)
                }
                if let ask {
                    dialog(ask)
                        .id(ask.title.zh + ask.message.zh)
                        .zIndex(5)
                }
            }
        } toast: {
            if let toast {
                L18Toast(copy: toast)
                    .padding(.bottom, toastBottom)
                    .transition(.l18TopicFloat)
                    .id(toastToken)
                    .allowsHitTesting(false)
                    .zIndex(7)
            }
        }
    }

    private var coverLayers: [(sheet: Sheet?, share: CheinCopy?)] {
        var layers: [(sheet: Sheet?, share: CheinCopy?)] = []
        if share == nil, let sheetBehind, sheet != nil { layers.append((sheetBehind, nil)) }
        if let sheet { layers.append((sheet, nil)) }
        if let share { layers.append((nil, share)) }
        return layers
    }

    private func dismissCover() {
        buzz.play(.light)
        focusBlock = nil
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

    // MARK: small builders

    private func dateRow(_ key: String, _ title: CheinCopy, icon: String) -> some View {
        let value: String = key == "start" ? form.startDate : key == "end" ? form.endDate : form.recruitDate
        return navRow(icon: icon, title: title, value: fmtDate(value), valueSet: !value.isEmpty, required: true) {
            lockOr { openDate(key, current: value, backTicket: false) }
        }
    }

    /// `.topic-template-fabu-sh`: bold section title; a red "* N items to fill in" scrolls to the section.
    private func sectionHead(_ title: CheinCopy, missing: Int, target: String) -> some View {
        HStack {
            L18Label(copy: title, style: .body, weight: .bold)
            Spacer(minLength: CheinSpace.side)
            if missing > 0 {
                Button {
                    buzz.play(.selection)
                    scrollTarget = target
                } label: {
                    L18Label(copy: missCount(missing), style: .footnote, color: CheinColor.destructive)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18TopicEdPress())
                .accessibilityLabel(c("还有 \(missing) 项未填，去填写", "\(missing) \(missing == 1 ? "item" : "items") not filled in, fill in").text(lang))
                .transition(.opacity)
            }
        }
        .frame(minHeight: CheinHit.minimum)
        // The missing-fields action already contributes a 44 pt hit area.
        .padding(.top, 10)
        .padding(.horizontal, CheinSpace.side)
        .animation(CheinMotion.pop, value: missing)
    }

    /// `.topic-template-fabu-sbox`: grey 13 pt label inset 16 pt, then the control, 22 pt below.
    private func labeled<Content: View>(_ title: CheinCopy, trailing: CheinCopy? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                L18Label(copy: title, style: .footnote, color: CheinColor.textTertiary)
                Spacer(minLength: CheinSpace.side)
                if let trailing {
                    L18Label(copy: trailing, style: .caption, color: CheinColor.textTertiary, align: .trailing)
                        .contentTransition(.opacity)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinSpace.titleToContent - 2)
    }

    /// iOS segmented control (`.topic-template-fabu-segx`) with a sliding thumb.
    private func segment(_ items: [CheinCopy], selected: Int, label: ((CheinCopy) -> CheinCopy)? = nil, pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                Button {
                    guard index != selected else { return }
                    pick(index)
                } label: {
                    L18Label(copy: items[index], style: .footnote, weight: selected == index ? .semibold : .medium, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum - CheinSpace.side + 2)
                        .padding(.horizontal, 4)
                        .background {
                            if selected == index {
                                CheinRadius.continuous(CheinRadius.xs - 1)
                                    .fill(CheinColor.secondaryFill)
                                    .shadow(color: CheinColor.ground.opacity(0.12), radius: 4, x: 0, y: 3)
                                    .matchedGeometryEffect(id: "thumb-" + items.map(\.zh).joined(), in: segmentSpace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel((label?(items[index]) ?? items[index]).text(lang))
                .accessibilityAddTraits(selected == index ? .isSelected : [])
            }
        }
        .padding(2)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        .animation(CheinMotion.pop, value: selected)
        .cheinHaptic(.selection, trigger: selected)
    }

    private func stepper(_ value: Int, text: CheinCopy, range: ClosedRange<Int>, step: Int = 1, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 0) {
            Button { set(max(range.lowerBound, value - step)) } label: {
                Text("−").font(.chein(.title3)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEdPress(scale: 0.88))
            .disabled(value <= range.lowerBound)
            .opacity(value <= range.lowerBound ? 0.3 : 1)
            .accessibilityLabel(Text(lang == .en ? "Decrease" : "减少"))
            Text(text.text(lang))
                .font(.chein(.subhead, weight: .semibold).monospacedDigit())
                .foregroundStyle(CheinColor.textPrimary)
                .contentTransition(.numericText())
                .frame(minWidth: 58)
                .animation(CheinMotion.pop, value: value)
            Button { set(min(range.upperBound, value + step)) } label: {
                Text("+").font(.chein(.title3)).frame(width: CheinHit.minimum, height: CheinHit.minimum)
            }
            .buttonStyle(L18TopicEdPress(scale: 0.88))
            .disabled(value >= range.upperBound)
            .opacity(value >= range.upperBound ? 0.3 : 1)
            .accessibilityLabel(Text(lang == .en ? "Increase" : "增加"))
        }
        .foregroundStyle(CheinColor.textPrimary)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.xs))
        .cheinHaptic(.selection, trigger: value)
    }

    private func storyAdd(_ title: CheinCopy, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.chein(.title3)).frame(height: CheinSpace.titleToContent)
                L18Label(copy: title, style: .caption, align: .center)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum + CheinRadius.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdRowPress())
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityLabel(c("添加\(title.zh)", "Add \(title.en.lowercased())").text(lang))
    }

    private func coverThumb(_ path: String, wide: Bool, on: Bool, delete: @escaping () -> Void) -> some View {
        Button(action: delete) {
            L18LivePicture(path: path)
                .frame(width: wide ? 160 : 90, height: wide ? 90 : 120)
                .background(CheinColor.secondaryFill)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
                .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(on ? CheinColor.textPrimary : Color.clear, lineWidth: 3))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "xmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(width: CheinSpace.titleToContent, height: CheinSpace.titleToContent)
                        .background(CheinColor.ground.opacity(0.6), in: Circle())
                        .padding(4)
                }
        }
        .buttonStyle(L18TopicEdPress(scale: 0.95))
    }
}

extension TopicEditorScreen {
    struct Draft: Equatable, Codable {
        /// Live: the id of a new route's form, made when it starts and kept in the saved page (optional, so older
        /// saved pages still open). A lost create is continued only by the page with the same id.
        var routeID: String? = nil
        /// Live: theme values the author set (nil or empty = none; stored values the page did not change stay as they are).
        var theme: L18TopicThemeEdits? = nil
        var name = ""
        var color = ""
        var desc = ""
        var plot = ""
        var cats: [String] = []
        /// `S.coverV` — a picture path relative to `assets/`, empty when not uploaded.
        var coverV = ""
        /// `S.coversH` — landscape cover paths.
        var coversH: [String] = []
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
        var hours = 0
        var nextStop = 0
        var chapters: [Chapter] = []
        var mapSelection = 0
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
            draft.coverV = TopicEditorScreen.projectCover
            draft.coversH = [TopicEditorScreen.projectCover]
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

    struct Chapter: Identifiable, Equatable, Codable {
        var id: String
        var title: String
        /// The 开场白. It is also the story flow's first paragraph: while the two hold the same text, a change of one is
        /// a change of the other, so a route never sends an older copy of it. An opening of its own stays as it is.
        var story: String {
            didSet {
                guard let first = blocks.first, first.type == "text", Self.same(first.text, oldValue), first.text != story else { return }
                blocks[0].text = story
            }
        }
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
        var blocks: [Block] {
            didSet {
                let after: String = Self.firstParagraph(blocks)
                guard Self.same(Self.firstParagraph(oldValue), story), story != after else { return }
                story = after
            }
        }

        private static func firstParagraph(_ blocks: [Block]) -> String {
            guard let first = blocks.first, first.type == "text" else { return "" }
            return first.text
        }

        private static func same(_ a: String, _ b: String) -> Bool {
            a.trimmingCharacters(in: .whitespacesAndNewlines) == b.trimmingCharacters(in: .whitespacesAndNewlines)
        }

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

    struct Stop: Identifiable, Equatable, Codable {
        var id: String
        var name: String
        var addr: String
        var game: String
        var desc: String
        var visit: Int
        var radius: Int
        var photos: Int
        var mapPoint: CGPoint? = nil
        /// The picked place's position and country (live search); nil until a place is picked for this stop.
        var latitude: Double? = nil
        var longitude: Double? = nil
        var countryCode: String? = nil
        /// The chosen gameplay template (live list); `game` keeps its title.
        var templateID: Int? = nil
        /// The chosen template's own length in minutes (live list), nil when the server has none.
        var templateMinutes: Int? = nil
        /// Live: the stop's one photo (`imgUrl`), uploaded or stored; nil when none.
        var photoURL: String? = nil
        /// The picked place's IANA zone (live search); nil when unknown.
        var timeZone: String? = nil
    }

    struct Block: Identifiable, Equatable, Codable {
        var id: String
        var type: String
        var text: String
        var node: String
        var playing: Bool
        var img: Int
        /// Image / audio: the uploaded URL; empty while the block holds a sample.
        var url: String = ""
        /// Branch options (分支任务: 2–3, each with where it leads); dialogue speaker.
        var options: [Fork] = []
        var speaker: String = ""
        /// Live picture / audio upload: "" (none or done), "uploading", "failed".
        var upload: String = ""
        /// A stop block loaded from a stored route: the stop's id (the page names stops by name; two stops can share one).
        var stopID: String? = nil
    }

    /// One 分支任务 option. `target` is `continue` (继续本章), `end` (结束本章) or another chapter's id.
    struct Fork: Equatable, Codable {
        var text: String
        var target: String = "continue"
    }

    struct Ticket: Identifiable, Equatable, Codable {
        var id: String
        var name: String
        var price: Int
        var stock: Int
        var child: Bool
        var saleStart: String
        var saleEnd: String
        var note: String
        /// 集合地点 (city routes).
        var meetingPoint: String = ""
    }

    struct Role: Identifiable, Equatable, Codable {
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

    struct Ident: Identifiable, Equatable, Codable {
        var id: String
        var name: String
        var note: String
    }

    struct Place: Equatable {
        var name: String
        var addr: String
        var latitude: Double? = nil
        var longitude: Double? = nil
        var countryCode: String? = nil
        var timeZone: String? = nil
        var key: String { name + "|" + addr + "|" + (latitude.map { String($0) } ?? "") + "|" + (longitude.map { String($0) } ?? "") }
    }
    struct GameItem: Identifiable { var id: String; var title: String; var sub: String; var cat: String; var mins: Int; var people: String; var diff: String; var uses: Int; var cover: String }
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
        case detail, covers, mode, cast, role, look, chapter, node, games, loc, ticket, date, preview, story, image, read, fork
        /// zz-opt.js registers `tto-cover` and `tto-date` on publish-topic only.
        case coverPick, wheelDate
        var id: String { rawValue }
    }

    /// Revolut action sheets (`asheet`) that sit above whatever sheet is open.
    enum MenuKind: String, Identifiable {
        case more, withdraw, hours, clubs, nextStop
        var id: String { rawValue }
    }

    enum Ask: Equatable {
        case lock, unlist, cancelPublish, clearDraft, saveEdit, realName, discard
        /// publish-topic with live data: continue the saved draft offered on opening.
        case restoreDraft
        case withdraw(String)
        case deleteChapter(String)
        case deleteNode(String, Int)
        case deleteRole(Int)
        case deleteTicket(Int)
        case missing(String)
    }

    /// `tt.cover(n)` → `assets/topic-template/covers/<n>.jpg`, relative to `assets/` for `CheinPicture`.
    static func ttCover(_ name: String) -> String { "topic-template/covers/" + name + ".jpg" }
    /// `COVERS` in publish-topic.js: image blocks (`b.img`), chapter covers (`c.cover`), portrait cover choices,
    /// landscape cover adds and node photos all index into this list.
    static let covers: [String] = ["topic-old-movie", "topic-flavor-tour", "topic-shanghai-slice", "topic-fe-night", "topic-midlife-day", "topic-anomaly-coordinate", "topic-fe-coffee", "topic-treasure-hunter", "topic-time-pollution"].map { TopicEditorScreen.ttCover($0) }
    static func coverAt(_ index: Int) -> String { covers[((index % covers.count) + covers.count) % covers.count] }
    /// `pj1.cover` (`D.projects[0]`, the project `project-edit` opens by default).
    static let projectCover = "topic-template/route_city_cover.jpg"
    /// `D.findGame(n.gameId).cover`; an empty / unknown game falls back to `D.games[0]` like the prototype.
    /// 剧情已写: the 开场白, or any written paragraph of the chapter's story flow.
    static func storyWritten(_ chapter: Chapter) -> Bool {
        if !chapter.story.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return chapter.blocks.contains { $0.type == "text" && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    static func gameCover(_ title: String) -> String {
        (games.first { $0.title == title } ?? games[0]).cover
    }

    /// Letter circles of the roles: the fixed letter-circle colours of #903 (L06Lists.groupColors).
    static let face: [Color] = [
        CheinLetterColor.brown,
        CheinLetterColor.blue,
        CheinLetterColor.green,
        CheinLetterColor.pink,
        CheinLetterColor.wine,
        CheinLetterColor.grey
    ]
    static let paletteColor: [Color] = [CheinColor.swipePin, CheinColor.warning, CheinColor.accent, CheinColor.textSecondary, CheinPaper.seal]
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
    static let hours: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "全天", en: "All day"), CheinCopy(zh: "可玩时段：全天", en: "Play window: all day")),
        (CheinCopy(zh: "仅白天 08:00–18:00", en: "Daytime only 08:00–18:00"), CheinCopy(zh: "可玩时段：仅白天", en: "Play window: daytime only")),
        (CheinCopy(zh: "仅夜间 18:00–24:00", en: "Night only 18:00–24:00"), CheinCopy(zh: "可玩时段：仅夜间", en: "Play window: night only"))
    ]
    static let nextStops: [(CheinCopy, CheinCopy)] = [
        (CheinCopy(zh: "按顺序", en: "In order"), CheinCopy(zh: "下一站：按顺序", en: "Next stop: in order")),
        (CheinCopy(zh: "玩家自选", en: "Player’s choice"), CheinCopy(zh: "下一站：玩家自选", en: "Next stop: player’s choice"))
    ]
    static let catIcon = ["city": "building.2", "food": "fork.knife", "coffee": "cup.and.saucer", "culture": "building.columns", "art": "paintpalette", "photo": "camera", "family": "figure.2.and.child.holdinghands", "sport": "figure.run", "stage": "theatermasks", "pet": "pawprint", "cloth": "tshirt", "other": "ellipsis.circle"]
    static let gameIcon = ["城市探索": "binoculars", "解谜": "puzzlepiece", "互动": "bubble.left.and.bubble.right", "拍照": "camera", "美食": "fork.knife", "团队": "person.3", "剧情": "book"]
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
        GameItem(id: "g1", title: "细节观察", sub: "在建筑上找到指定细节并拍照", cat: "城市探索", mins: 20, people: "1-4 人", diff: "简单", uses: 1280, cover: "topic-template/covers/game-detail-observation.jpg"),
        GameItem(id: "g2", title: "秘密问答", sub: "回答与地点有关的问题解锁下一站", cat: "解谜", mins: 15, people: "1-6 人", diff: "中等", uses: 960, cover: "topic-template/covers/game-secret-question.jpg"),
        GameItem(id: "g3", title: "暗号接头", sub: "向店员说出暗号，换取线索卡", cat: "互动", mins: 10, people: "2-6 人", diff: "简单", uses: 742, cover: "topic-template/covers/game-secret-code.jpg"),
        GameItem(id: "g4", title: "街头拼图", sub: "收集碎片，拼出完整的街区地图", cat: "解谜", mins: 30, people: "1-4 人", diff: "困难", uses: 503, cover: "topic-template/covers/game-street-puzzle.jpg"),
        GameItem(id: "g5", title: "拍照时刻", sub: "在指定机位复刻一张老照片", cat: "拍照", mins: 15, people: "1-8 人", diff: "简单", uses: 1650, cover: "topic-template/covers/game-photo-moment.jpg"),
        GameItem(id: "g6", title: "盲品挑战", sub: "蒙眼品尝，猜出三种味道", cat: "美食", mins: 20, people: "2-6 人", diff: "中等", uses: 388, cover: "topic-template/covers/game-blind-taste.jpg"),
        GameItem(id: "g7", title: "城市接力", sub: "小队分段接力完成路线", cat: "团队", mins: 40, people: "4-12 人", diff: "中等", uses: 214, cover: "topic-template/covers/game-relay.jpg"),
        GameItem(id: "g8", title: "分支剧情", sub: "每个选择通往不同的结局", cat: "剧情", mins: 35, people: "1-4 人", diff: "困难", uses: 177, cover: "topic-template/covers/game-branch-story.jpg")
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
        "未命名主题": "Untitled theme", "主题描述会显示在这里": "The theme description will show here",
        "城市线索路线": "City clue routes",
        "沿着城市年轮，找到建筑细节与街区故事。4 小时 · 6 个节点，跟着线索走完整条路线。": "Follow the city's rings and find the details and the street stories. 4 hours · 6 stops, following the clues the whole way.",
        "钟楼在 1937 年停摆，年份藏在老城厢的门牌里。": "The clock tower stopped in 1937, and the year is hidden in the old town's door plates.",
        "第一章 · 门牌上的年份": "Chapter 1 · The year on the house number",
        "第二章 · 消失的钟楼": "Chapter 2 · The vanished clock tower",
        "第三章 · 年轮的终点": "Chapter 3 · End of the growth rings",
        "序章": "Prologue", "第一章": "Chapter 1",
        "老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。": "House numbers in the old city quarter hide the year each building was completed. Find them and piece together the first clue.",
        "钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。": "The clock tower stopped in 1937. Follow the streets the bell once reached and find the traces it left.",
        "最后一组数字指向外滩。把所有年份相加，就是答案。": "The last set of digits points to the Bund. Add up all the years to get the answer.",
        "（这一章还没有开场白）": "(This chapter has no opening yet)",
        "思南公馆": "Sinan Mansions", "复兴中路 505 号": "505 Middle Fuxing Road",
        "周公馆": "Zhou Residence", "思南路 73 号": "73 Sinan Road",
        "上海音乐厅": "Shanghai Concert Hall", "延安东路 523 号": "523 Yan'an East Road",
        "大世界": "The Great World", "西藏南路 1 号": "1 Xizang South Road",
        "和平饭店": "Peace Hotel", "南京东路 20 号": "20 East Nanjing Road",
        "外滩信号塔": "Bund Signal Tower", "中山东二路 1 号": "1 Zhongshan East 2nd Road",
        "武康大楼": "Wukang Mansion", "淮海中路 1842 号": "1842 Huaihai Middle Road",
        "永康路": "Yongkang Road", "永康路 1 号": "1 Yongkang Road",
        "新天地": "Xintiandi", "太仓路 181 号": "181 Taicang Road",
        "豫园": "Yu Garden", "安仁街 218 号": "218 Anren Street",
        "田子坊": "Tianzifang", "泰康路 210 弄": "Lane 210, Taikang Road",
        "苏州河步道": "Suzhou Creek walkway", "光复路 1 号": "1 Guangfu Road",
        "选择地点": "Choose a location", "添加地点": "Add place", "选择玩法模板": "Choose a game mode template",
        "细节观察": "Detail spotting", "在建筑上找到指定细节并拍照": "Find the specified detail on the building and photograph it",
        "秘密问答": "Secret Q&A", "回答与地点有关的问题解锁下一站": "Answer a question about the place to unlock the next stop",
        "暗号接头": "Secret code meetup", "向店员说出暗号，换取线索卡": "Say the password to staff to get a clue card",
        "街头拼图": "Street puzzle", "收集碎片，拼出完整的街区地图": "Collect fragments to piece together the full neighborhood map",
        "拍照时刻": "Photo moment", "在指定机位复刻一张老照片": "Recreate an old photo from the marked spot",
        "盲品挑战": "Blind tasting challenge", "蒙眼品尝，猜出三种味道": "Blindfolded tasting; guess three flavors",
        "城市接力": "City relay", "小队分段接力完成路线": "Squad completes the route in relay segments",
        "分支剧情": "Branching story", "每个选择通往不同的结局": "Each choice leads to a different ending",
        "城市探索": "City exploration", "解谜": "Puzzle", "互动": "Social", "拍照": "Take photo", "美食": "Food", "团队": "Team", "剧情": "Story",
        "简单": "Easy", "中等": "Medium", "困难": "Hard",
        "1-4 人": "1–4 people", "1-6 人": "1–6 people", "2-6 人": "2–6 people", "1-8 人": "1–8 people", "4-12 人": "4–12 people",
        "记者": "Reporter", "来调查钟楼停摆的真相": "Come investigate what really stopped the clock tower",
        "苏禾": "Su He", "老周": "Lao Zhou", "未命名角色": "Untitled role", "还没有身份": "No identities yet",
        "主唱，三年前先走的人": "Lead singer, the one who left three years ago", "钟表铺老板": "Clock shop owner",
        "你走吧，别回头。": "Go on, don't look back.", "下次再一起唱吧。": "Let's sing together next time.", "谢谢你今晚来了。": "Thanks for coming tonight.",
        "早鸟票": "Early bird ticket", "标准票": "Standard ticket", "亲子票": "Family ticket", "未命名票种": "Untitled ticket type",
        "建议穿着运动鞋，自备饮用水": "We recommend wearing sneakers and bringing your own water",
        "未上传": "Not uploaded", "老城厢钟声.mp3": "Old Town Bells.mp3", "钟楼的第十三声": "The clock tower's thirteenth chime",
        "添加": "Add", "未选择": "Not selected", "往哪边走？": "Which way?", "钟声采样.m4a": "Bell sample.m4a",
        "音频片段": "Audio clip", "写一个问题": "Write a question", "未命名": "Untitled",
        "主题描述": "Theme description", "竖版封面": "Vertical cover", "主题类别": "Theme category",
        "外滩夜行俱乐部": "Bund Night Walk Club", "苏州河摄影社": "Suzhou Creek Photo Club", "寻味城市小队": "Taste the City squad"
    ]
}

// MARK: - zz-opt.js sheets on publish-topic: tto-cover (相册 / 拍照 / 图库 → grid → 3:4 crop) and tto-date (calendar + wheels)

extension TopicEditorScreen {
    struct WheelDate: Equatable {
        var key = "saleStart"
        var y = 2026
        var m = 12
        var d = 20
        var h = 9
        var mi = 0
        var vy = 2026
        var vm = 12
    }

    /// zz-opt.js `PHOTOS`: 相册 shows the first nine, 图库 everything from the fourth on.
    static let pickPhotos: [String] = ["topic-old-movie", "topic-flavor-tour", "topic-shanghai-slice", "topic-fe-night", "topic-fe-coffee", "topic-anomaly-coordinate", "topic-time-pollution", "topic-life-backup", "topic-heat-escape", "topic-fe-tea", "topic-fe-craft", "topic-treasure-hunter"].map { TopicEditorScreen.ttCover($0) }

    static func wheelFirstWeekday(_ year: Int, _ month: Int) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let date = cal.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
        return cal.component(.weekday, from: date) - 1
    }

    static func wheelMonthDays(_ year: Int, _ month: Int) -> Int {
        let cal = Calendar(identifier: .gregorian)
        let date = cal.date(from: DateComponents(year: year, month: month)) ?? Date()
        return cal.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    // MARK: tto-cover

    private func openCoverPick() {
        buzz.play(.selection)
        openSheet(.coverPick)
    }

    @ViewBuilder
    private var coverPickSheet: some View {
        if coverCrop, let path = coverSel {
            coverCropStep(path)
                .transition(.opacity)
        } else {
            coverGridStep
                .transition(.opacity)
        }
    }

    private var coverGridStep: some View {
        let photos: [String] = coverSrc == 0 ? Array(Self.pickPhotos.prefix(9)) : Array(Self.pickPhotos.dropFirst(3))
        let note: CheinCopy
        if coverSrc == 2 {
            note = c("城瘾图库里的图片可以免费用于你的主题", "Images in the Chein Gallery are free to use in your themes")
        } else if coverSrc == 1 {
            note = c("横着拿手机拍，之后可以裁成竖图", "Hold your phone sideways to shoot. You can crop to portrait later.")
        } else {
            note = c("选一张，下一步可以调整裁切", "Pick one. You can adjust the crop next.")
        }
        return VStack(spacing: 0) {
            sheetHead(c("选择封面", "Choose a cover"), onLeading: { dismissCover() }) {
                confirmGlass(ready: coverSel != nil, missing: c("先选一张图片", "Pick a photo first")) {
                    withAnimation(CheinMotion.push) { coverCrop = true }
                }
            }
            coverSourceTabs
            sheetScroll {
                Group {
                    if coverSrc == 1 {
                        coverCamera
                    } else {
                        coverGrid(photos)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .id(coverSrc)
                .transition(.opacity)
                L18Label(copy: note, style: .footnote, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs + 2)
                    .contentTransition(.opacity)
            }
            .animation(CheinMotion.glass, value: coverSrc)
        }
    }

    private var coverSourceTabs: some View {
        let tabs: [(icon: String, title: CheinCopy)] = [
            ("photo", c("相册", "Photo library")),
            ("camera", c("拍照", "Take photo")),
            ("sparkles", c("图库", "Library"))
        ]
        return HStack(spacing: CheinRadius.xs) {
            ForEach(tabs.indices, id: \.self) { index in
                let on = coverSrc == index
                Button {
                    guard !on else { return }
                    withAnimation(CheinMotion.pop) { coverSrc = index }
                    buzz.play(.selection)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tabs[index].icon)
                            .font(.chein(.footnote, weight: .semibold))
                        L18Label(copy: tabs[index].title, style: .subhead, weight: .semibold, color: on ? CheinColor.primaryText : CheinColor.textPrimary)
                    }
                    .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum - 4)
                    .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(L18TopicEdPress(scale: 0.95))
                .accessibilityLabel(tabs[index].title.text(lang))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.bottom, CheinRadius.s)
    }

    private func coverGrid(_ photos: [String]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
            ForEach(Array(photos.enumerated()), id: \.offset) { index, path in
                let on = coverSel == path
                Button {
                    withAnimation(CheinMotion.pop) { coverSel = path }
                    buzz.play(.selection)
                } label: {
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(CheinPicture(path))
                        .background(CheinColor.secondaryFill)
                        .clipped()
                        .overlay(Rectangle().strokeBorder(on ? CheinColor.accent : Color.clear, lineWidth: 3))
                        .overlay(alignment: .topTrailing) {
                            if on {
                                Text("1")
                                    .font(.chein(.caption, weight: .bold))
                                    .foregroundStyle(CheinColor.primaryText)
                                    .frame(width: 22, height: 22)
                                    .background(CheinColor.accent, in: Circle())
                                    .padding(6)
                                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18TopicEdPress(scale: 0.95))
                .accessibilityLabel(c((coverSrc == 0 ? "照片 " : "图库图片 ") + "\(index + 1)", (coverSrc == 0 ? "Photo " : "Gallery image ") + "\(index + 1)").text(lang))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.s))
    }

    private var coverCamera: some View {
        ZStack(alignment: .bottom) {
            CheinColor.ground
            Image(systemName: "camera")
                .font(.chein(.title1))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
            Button {
                buzz.play(.medium)
                coverSel = Self.pickPhotos[1]
                withAnimation(CheinMotion.push) { coverCrop = true }
            } label: {
                Circle()
                    .fill(CheinColor.textPrimary.opacity(0.25))
                    .overlay(Circle().strokeBorder(CheinColor.textPrimary, lineWidth: 4))
                    .frame(width: 66, height: 66)
                    .contentShape(Circle())
            }
            .buttonStyle(L18TopicEdPress(scale: 0.9))
            .padding(.bottom, 18)
            .accessibilityLabel(c("拍照", "Take photo").text(lang))
        }
        .frame(height: 300)
        .clipShape(CheinRadius.continuous(CheinRadius.m))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(c("相机取景框", "Camera frame").text(lang))
    }

    private func coverCropStep(_ path: String) -> some View {
        VStack(spacing: 0) {
            sheetHead(c("调整封面", "Adjust cover"), onLeading: { dismissCover() }) {
                confirmGlass { confirmCoverPick(path) }
            }
            sheetScroll {
                ZStack {
                    CheinColor.surface
                    CheinPicture(path)
                        .scaleEffect(coverZoom)
                        .animation(CheinMotion.glass, value: coverZoom)
                }
                .frame(width: 220, height: CGFloat(220) * 4 / 3)
                .clipShape(CheinRadius.continuous(CheinRadius.m))
                .overlay {
                    GeometryReader { geo in
                        Path { line in
                            for part in [CGFloat(1) / 3, CGFloat(2) / 3] {
                                line.move(to: CGPoint(x: geo.size.width * part, y: 0))
                                line.addLine(to: CGPoint(x: geo.size.width * part, y: geo.size.height))
                                line.move(to: CGPoint(x: 0, y: geo.size.height * part))
                                line.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height * part))
                            }
                        }
                        .stroke(CheinColor.textPrimary.opacity(0.25), lineWidth: 1)
                    }
                    .allowsHitTesting(false)
                }
                .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textPrimary.opacity(0.6), lineWidth: 1))
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel(c("封面预览", "Cover preview").text(lang))
                HStack(spacing: CheinRadius.xs + 2) {
                    Image(systemName: "photo")
                        .font(.chein(.footnote))
                    Slider(value: $coverZoom, in: 1...2, step: 0.05)
                        .tint(CheinColor.accent)
                        .accessibilityLabel(c("缩放", "Zoom").text(lang))
                    Image(systemName: "photo")
                        .font(.chein(.title3))
                }
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinSpace.side)
                .cheinHaptic(.selection, trigger: coverZoom)
                L18Label(
                    copy: c("3:4 竖图会用在主题卡和详情页顶部。拖动滑块放大，主体放在中间偏下更好看。", "The 3:4 portrait picture is used on the theme card and at the top of the details page. Drag the slider to zoom in; the subject looks best just below the center."),
                    style: .footnote,
                    color: CheinColor.textTertiary,
                    align: .center
                )
                .frame(maxWidth: .infinity)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs + 2)
                L18TopicEdPill(title: c("重新选择", "Choose again"), kind: .secondary, grow: true) {
                    withAnimation(CheinMotion.push) { coverCrop = false }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
            }
        }
    }

    /// `cover-ok`: writes the portrait cover, closes every layer, then toasts.
    private func confirmCoverPick(_ path: String) {
        form.coverV = path
        markDirty()
        closeSheet()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 280_000_000)
            report(c("封面已更新", "Cover updated"))
        }
    }

    // MARK: tto-date

    private func wheelRead(_ key: String) -> String {
        switch key {
        case "saleStart": return ticketEdit?.saleStart ?? ""
        case "saleEnd": return ticketEdit?.saleEnd ?? ""
        case "end": return form.endDate
        default: return form.startDate
        }
    }

    /// zz-opt.js `openDate(key)`: the field's own value, else (for an end) the start, else today (China time; 12月20日 on the sample page); an empty end lands a week later at 21:00.
    private func openWheelDate(_ key: String) {
        let isEnd = key.hasSuffix("End") || key.hasSuffix("end")
        let own = wheelRead(key)
        let partner = key == "saleEnd" ? "saleStart" : (key == "end" ? "start" : key)
        var next = WheelDate()
        if liveSend != nil {
            let today = wheelToday
            next.y = today.y; next.m = today.m; next.d = today.d
        }
        next.key = key
        next.h = isEnd ? 21 : 9
        if let parsed = Self.parseDate(own) {
            next.y = parsed.y; next.m = parsed.m; next.d = parsed.d; next.h = parsed.hh; next.mi = parsed.mm
        } else if isEnd, let parsed = Self.parseDate(wheelRead(partner)) {
            next.y = parsed.y; next.m = parsed.m; next.d = parsed.d; next.h = parsed.hh; next.mi = parsed.mm
        }
        if isEnd && own.isEmpty {
            let later = L18TopicPass.day(next.y, next.m, next.d, plus: 7)
            next.y = later.y; next.m = later.m; next.d = later.d
            next.h = 21
        }
        next.mi -= next.mi % 5
        next.vy = next.y
        next.vm = next.m
        wheel = next
        buzz.play(.selection)
        openSheet(.wheelDate)
    }

    private var wheelValue: String {
        String(format: "%04d-%02d-%02d %02d:%02d", wheel.y, wheel.m, wheel.d, wheel.h, wheel.mi)
    }

    private var wheelDateSheet: some View {
        let isEnd = wheel.key.hasSuffix("End") || wheel.key.hasSuffix("end")
        let minutes: [Int] = Array(stride(from: 0, to: 60, by: 5))
        return VStack(spacing: 0) {
            sheetHead(isEnd ? c("结束时间", "End time") : c("开始时间", "Start time"), onLeading: { dismissCover() }) {
                confirmGlass { confirmWheelDate() }
            }
            sheetScroll {
                wheelCalendar
                    .padding(.horizontal, CheinSpace.side)
                HStack(spacing: 4) {
                    Picker(c("小时", "Hour").text(lang), selection: $wheel.h) {
                        ForEach(0..<24, id: \.self) { hour in
                            Text(String(format: "%02d", hour))
                                .font(.chein(.title2, weight: .medium).monospacedDigit())
                                .tag(hour)
                        }
                    }
                    #if os(iOS)
                    .pickerStyle(.wheel)
                    #endif
                    .frame(width: 84, height: 150)
                    .clipped()
                    Text(":")
                        .font(.chein(.title2, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .accessibilityHidden(true)
                    Picker(c("分钟", "Minute").text(lang), selection: $wheel.mi) {
                        ForEach(minutes, id: \.self) { minute in
                            Text(String(format: "%02d", minute))
                                .font(.chein(.title2, weight: .medium).monospacedDigit())
                                .tag(minute)
                        }
                    }
                    #if os(iOS)
                    .pickerStyle(.wheel)
                    #endif
                    .frame(width: 84, height: 150)
                    .clipped()
                }
                .frame(maxWidth: .infinity)
                .padding(.top, CheinRadius.m - 2)
                .cheinHaptic(.selection, trigger: wheel.h * 100 + wheel.mi)
                Text(wheelValue)
                    .font(.chein(.body, weight: .semibold).monospacedDigit())
                    .foregroundStyle(CheinColor.accent)
                    .contentTransition(.numericText())
                    .animation(CheinMotion.pop, value: wheelValue)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }

    private var wheelCalendar: some View {
        let weeks: [String] = lang == .en ? ["S", "M", "T", "W", "T", "F", "S"] : ["日", "一", "二", "三", "四", "五", "六"]
        let blanks = Self.wheelFirstWeekday(wheel.vy, wheel.vm)
        let days = Self.wheelMonthDays(wheel.vy, wheel.vm)
        return VStack(spacing: 0) {
            HStack {
                L18Label(copy: c("\(wheel.vy) 年 \(wheel.vm) 月", "\(Self.monthEn[wheel.vm] ?? "") \(wheel.vy)"), style: .body, weight: .semibold)
                    .contentTransition(.numericText())
                Spacer(minLength: CheinSpace.side)
                HStack(spacing: 6) {
                    L18TopicEdIcon(system: "chevron.left", label: c("上个月", "Last month"), tint: CheinColor.accent) { shiftWheelMonth(-1) }
                    L18TopicEdIcon(system: "chevron.right", label: c("下个月", "Next month"), tint: CheinColor.accent) { shiftWheelMonth(1) }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, CheinRadius.xs)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 2) {
                ForEach(weeks.indices, id: \.self) { index in
                    Text(weeks[index])
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .padding(.vertical, 6)
                }
                ForEach(0..<blanks, id: \.self) { _ in
                    Color.clear.frame(height: 42)
                }
                ForEach(1...days, id: \.self) { day in
                    wheelDay(day)
                }
            }
            .id("w\(wheel.vy)-\(wheel.vm)")
            .transition(.opacity)
        }
        .animation(CheinMotion.push, value: wheel.vm)
    }

    private func wheelDay(_ day: Int) -> some View {
        let on = wheel.y == wheel.vy && wheel.m == wheel.vm && wheel.d == day
        let now = wheelToday
        let today: Bool = wheel.vy == now.y && wheel.vm == now.m && day == now.d
        let past: Bool = (wheel.vy, wheel.vm, day) < (now.y, now.m, now.d)
        let ink: Color = on ? CheinColor.primaryText : (today ? CheinColor.accent : CheinColor.textPrimary)
        return Button {
            withAnimation(CheinMotion.pop) {
                wheel.y = wheel.vy
                wheel.m = wheel.vm
                wheel.d = day
            }
            buzz.play(.selection)
        } label: {
            Text("\(day)")
                .font(.chein(.title3, weight: on || today ? .bold : .medium).monospacedDigit())
                .foregroundStyle(ink)
                .opacity(past && !on ? 0.45 : 1)
                .frame(maxWidth: .infinity, minHeight: 42)
                .background {
                    if on {
                        Circle().fill(CheinColor.accent).frame(width: 42, height: 42)
                    } else if today {
                        Circle().strokeBorder(CheinColor.textSecondary, lineWidth: 1).frame(width: 42, height: 42)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdPress(scale: 0.9))
        .accessibilityLabel(c("\(wheel.vm)月\(day)日\(today ? "，今天" : "")\(past ? "，已过去" : "")", "\(Self.monthEn[wheel.vm] ?? "") \(day)\(today ? ", today" : "")\(past ? ", past" : "")").text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func shiftWheelMonth(_ delta: Int) {
        var month = wheel.vm + delta
        var year = wheel.vy
        if month < 1 { month = 12; year -= 1 }
        if month > 12 { month = 1; year += 1 }
        withAnimation(CheinMotion.push) {
            wheel.vy = year
            wheel.vm = month
        }
    }

    /// The wheel sheet's today: the real day in China time on the live page; the prototype's own day on the sample page.
    private var wheelToday: (y: Int, m: Int, d: Int) { liveSend == nil ? (2026, 12, 12) : L18TopicPass.today() }

    /// `date-ok` in zz-opt.js: writes the picked value as is (no range check). A sale-window edit returns to the open ticket sheet.
    private func confirmWheelDate() {
        let value = wheelValue
        switch wheel.key {
        case "saleStart": ticketEdit?.saleStart = value
        case "saleEnd": ticketEdit?.saleEnd = value
        case "end": form.endDate = value
        default: form.startDate = value
        }
        markDirty()
        if wheel.key == "saleStart" || wheel.key == "saleEnd" {
            openSheet(.ticket)
        } else {
            closeSheet()
        }
    }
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

/// Hosts the page's menus, dialogs, toast and pickers on one layer: active only on the top one, so nothing is
/// presented from a view that already presents a sheet.
struct L18TopLayer<Popups: View, Toast: View>: ViewModifier {
    var active: Bool
    var toastToken: Int
    @Binding var mediaPicking: Bool
    @Binding var mediaItem: PhotosPickerItem?
    @Binding var stopPicking: Bool
    @Binding var stopPickItem: PhotosPickerItem?
    @Binding var storyPicking: Bool
    @Binding var storyPickItem: PhotosPickerItem?
    @Binding var audioPicking: Bool
    var audioTypes: [UTType]
    var onAudio: (URL) -> Void
    @ViewBuilder var popups: () -> Popups
    @ViewBuilder var toast: () -> Toast

    func body(content: Content) -> some View {
        content
            .overlay {
                if active { popups() }
            }
            .overlay(alignment: .bottom) {
                if active { toast() }
            }
            .animation(CheinMotion.pop, value: toastToken)
            .photosPicker(isPresented: active ? $mediaPicking : .constant(false), selection: $mediaItem, matching: .images)
            .photosPicker(isPresented: active ? $stopPicking : .constant(false), selection: $stopPickItem, matching: .images)
            .photosPicker(isPresented: active ? $storyPicking : .constant(false), selection: $storyPickItem, matching: .images)
            .fileImporter(isPresented: active ? $audioPicking : .constant(false), allowedContentTypes: audioTypes) { result in
                guard case .success(let url) = result else { return }
                onAudio(url)
            }
    }
}

/// Native sheets (D, or C for `kind`), each presented from inside the one below.
struct L18MotionSheet<Layer, Front: View>: View {
    let layers: [Layer]
    var depth = 0
    let id: (Layer) -> String
    let kind: (Layer) -> CheinPresentationKind
    var onDismiss: () -> Void
    @ViewBuilder var front: (Layer) -> Front

    var body: some View {
        if depth < layers.count {
            let layer = layers[depth]
            CheinSheetHost(kind: kind(layer), onClose: { if depth == layers.count - 1 { onDismiss() } }) {
                front(layer)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(CheinColor.ground.ignoresSafeArea())
                    .overlay {
                        L18MotionSheet(layers: layers, depth: depth + 1, id: id, kind: kind, onDismiss: onDismiss, front: front)
                    }
            }
            .id(id(layer))
        }
    }
}

// MARK: - publish-topic with live data (ui2 1222)

/// How the page saves and sends with a live provider: the calls go through `L18TopicLive` (L18TopicSend.swift); this
/// extension only moves their answers into the page's own state. The prototype paths above stay for previews.
extension TopicEditorScreen {
    /// The page's wire draft with each chapter, stop and ticket carrying its own row id (the stored key for a loaded
    /// route), so the provider matches rows by id and never by position. `liveTopicDraft` builds the rows in form order.
    private func liveDraftWithIDs() -> L18TopicDraft {
        var draft: L18TopicDraft = liveTopicDraft()
        draft.clubID = Int(form.club)
        for (index, chapter) in form.chapters.enumerated() where index < draft.chapters.count {
            draft.chapters[index].id = chapter.id
            for (stopIndex, stop) in chapter.nodes.enumerated() where stopIndex < draft.chapters[index].stops.count {
                draft.chapters[index].stops[stopIndex].id = stop.id
            }
        }
        for (index, ticket) in form.tickets.enumerated() where index < draft.tickets.count {
            draft.tickets[index].id = ticket.id
        }
        return draft
    }

    /// A 分支任务 just added and closed without 完成 and without any text is taken out again.
    private func dropUnfinishedFork() {
        guard forkIsNew, let edit = forkEdit else { return }
        forkIsNew = false
        guard form.chapters.indices.contains(forkChapter),
              let bi = form.chapters[forkChapter].blocks.firstIndex(where: { $0.id == edit.id }) else { return }
        let stored = form.chapters[forkChapter].blocks[bi]
        let empty: Bool = stored.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && stored.options.allSatisfy { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if empty { _ = withAnimation(CheinMotion.pop) { form.chapters[forkChapter].blocks.remove(at: bi) } }
    }

    /// 重新加载: an opened route reads its edit detail again; the prototype just returns to the editor.
    private func reloadPage() {
        if liveSend != nil, editTopicID != nil, CheinData.resolve(L18PublishData.self) != nil {
            live = "loading"
            Task { @MainActor in
                if let provider = CheinData.resolve(L18PublishData.self) { await liveLoadRoute(provider) }
            }
            return
        }
        go("normal")
        report(c("主题已重新加载", "Theme reloaded"))
    }

    /// On opening: an existing route's edit detail, or the saved draft offered for a new route; then the registration status.
    private func liveLoadRoute(_ data: any L18PublishData) async {
        guard let sender = liveSend else { return }
        let routeKey: String? = L18TopicSend.routeKey(account: data.l18AccountKey, topicID: editTopicID)
        if editTopicID == nil, form.routeID == nil { liveStartRouteID() }
        if let id = editTopicID {
            switch await data.l18TopicEditSeed(topicID: id) {
            case .loaded(let seed):
                let seeded: Draft = L18TopicForm.seeded(seed.draft, base: form)
                form = seeded
                // The page's own wire shape of the loaded route: fields still equal to it keep the stored values.
                sender.adopt(seed, echo: liveDraftWithIDs())
                liveStoredRead = seed.stored
                baseline = seeded
                liveRestoredCopy = false
                liveCopySaved = false
                if let restored = L18TopicForm.restore(seed.page) {
                    form = restored
                    if seed.pageSaved {
                        // The copy of the last cloud save: opened as saved, not as a restored change (QA-491).
                        baseline = restored
                        liveCopySaved = true
                    } else {
                        liveRestoredCopy = true
                        report(c("已恢复草稿", "Draft restored"))
                    }
                }
                liveReadOnly = seed.readOnly
                liveLimited = seed.limited
                // The server's rule for an approved route: dates, structure and prices are read only here.
                if seed.limited { soldLocked = true }
                liveCloudDraft = seed.isCloudDraft
                // The loaded route is the server's own: 已存云端 until the author changes it.
                livePlace = sender.place ?? .cloud
                live = "normal"
                if !Task.isCancelled { liveRouteKey = routeKey }
            case .failed, .empty, .loading:
                live = "error"
                return
            }
        } else if let saved = await data.l18SavedTopicDraft() {
            guard !Task.isCancelled else { return }
            liveRouteKey = routeKey
            liveOffer = saved
            ask = L18Ask(
                title: c("继续编辑草稿？", "Continue your draft?"),
                message: saved.place == .cloud ? c("已保存到云端", "Saved to the cloud") : c("已保存到本机", "Saved on this device"),
                confirm: c("继续编辑", "Continue"),
                cancel: c("新建路线", "New route"),
                danger: false,
                action: .restoreDraft
            )
        } else if !Task.isCancelled {
            liveRouteKey = routeKey
        }
        liveIdentity = await sender.readIdentity()
        await liveLoadClubs(data)
    }

    /// 归属俱乐部: the author's own clubs, then `L18TopicSend.club` (an opened route keeps its stored club).
    /// False when the read failed.
    @discardableResult
    private func liveLoadClubs(_ data: any L18PublishData) async -> Bool {
        switch await data.l18OwnedClubs() {
        case .loaded(let rows):
            liveClubs = rows
        case .empty:
            liveClubs = []
        case .failed, .loading:
            liveClubs = nil
            return false
        }
        if liveCreation == nil || liveCreation == .unknown { liveCreation = await data.l18ClubCreation() }
        liveApplyClubRule()
        return true
    }

    /// The club rule on the form as it is now (after loading, and after a restored draft).
    private func liveApplyClubRule() {
        let next: String = L18TopicSend.club(current: form.club, owned: liveClubs, opened: editTopicID != nil, pass: passRoute)
        guard next != form.club else { return }
        // Filled in by the page, not an edit of the author's.
        let unchanged: Bool = form == baseline
        form.club = next
        if unchanged { baseline = form }
    }

    /// The 归属俱乐部 sheet: the owned clubs (or the samples), then 去创建俱乐部 unless creating is closed.
    private var clubMenuItems: [L18MenuItem] {
        let clubs: [L18MenuItem] = liveSend != nil
            ? (liveClubs ?? []).map { (club: L18PublishOption) -> L18MenuItem in L18MenuItem(id: String(club.id), title: c(club.name, club.name)) }
            : Self.clubs.map { (club: String) -> L18MenuItem in L18MenuItem(id: club, title: show(club)) }
        let creates: Bool = liveSend == nil || L18ClubEntry.offersCreate(liveCreation)
        return creates ? clubs + [L18MenuItem(id: "create", title: c("去创建俱乐部", "Create a club"))] : clubs
    }

    /// The 归属俱乐部 row with live data: a failed read reads again on a tap (never 创建俱乐部 after a failed read);
    /// no owned club opens 创建俱乐部 where creating is open; otherwise the list.
    private func liveTapClubRow() {
        if liveClubs == nil {
            Task { @MainActor in
                guard let data = CheinData.resolve(L18PublishData.self) else { return }
                if await liveLoadClubs(data) {
                    if liveClubs?.isEmpty == false { menu = .clubs }
                } else {
                    buzz.play(.warning)
                    report(c("加载失败，请重试", "Couldn't load. Try again"))
                }
            }
        } else if liveClubs?.isEmpty == true {
            if L18ClubEntry.offersCreate(liveCreation) {
                openPage("club-create")
            } else {
                buzz.play(.warning)
                report(c("暂无可选的俱乐部", "No club to choose"))
            }
        } else {
            menu = .clubs
        }
    }

    /// Back on the page (after 创建俱乐部, or the app comes to the front): the clubs are read again while none is known.
    private func liveRefreshClubs() {
        guard liveSend != nil, liveClubs == nil || liveClubs?.isEmpty == true else { return }
        Task { @MainActor in
            if let data = CheinData.resolve(L18PublishData.self) { await liveLoadClubs(data) }
        }
    }

    /// The 归属俱乐部 row's value with live data.
    private var liveClubValue: CheinCopy {
        if let name = liveClubs?.first(where: { String($0.id) == form.club })?.name { return c(name, name) }
        // A stored club that is not among the author's own (or not read yet): set, without a name to show.
        if !form.club.isEmpty { return c("已设置", "Set") }
        if liveClubs?.isEmpty == true {
            return L18ClubEntry.offersCreate(liveCreation) ? c("请先创建俱乐部", "Create a club first") : c("暂无俱乐部", "No club")
        }
        return c("未选择", "Not chosen")
    }

    private func liveLeadsSomewhere(_ problem: L18TopicProblem) -> Bool {
        if L18TopicSend.namesPicture(problem) { return L18TopicSend.pictureSpot(problem, in: form) != .unknown }
        return L18TopicSend.problemPlace(problem) != .nothing
    }

    /// Opens the page part that holds the picture, to replace it there.
    private func liveOpenPicture(_ spot: L18TopicSend.PictureSpot) {
        switch spot {
        case .cover, .wideCover:
            goIssue("detail")
        case .stop(let chapter, let index, _):
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 340_000_000)
                beginNodeEdit(chapter, index)
            }
        case .story(let chapter, _):
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 340_000_000)
                beginChapterEdit(chapter)
            }
        case .unknown:
            break
        }
    }

    /// A publish-check line opens where it points: the club row, a stop's place, or the stop.
    private func liveOpenProblem(_ problem: L18TopicProblem) {
        func find(_ stopID: String?) -> (Int, Int)? {
            for (chapter, row) in form.chapters.enumerated() {
                if let index = row.nodes.firstIndex(where: { stopID != nil ? $0.id == stopID : $0.countryCode == nil }) { return (chapter, index) }
            }
            return nil
        }
        if L18TopicSend.namesPicture(problem) {
            liveOpenPicture(L18TopicSend.pictureSpot(problem, in: form))
            return
        }
        switch L18TopicSend.problemPlace(problem) {
        case .club:
            goIssue("club")
        case .place(let stopID):
            guard let hit = find(stopID) else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 340_000_000)
                beginPlaceDirect(hit.0, hit.1)
            }
        case .stop(let stopID):
            guard let hit = find(stopID) else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 340_000_000)
                beginNodeEdit(hit.0, hit.1)
            }
        case .nothing:
            break
        }
    }

    /// 继续编辑: the saved form comes back whole (its wire shape when the form can't be read back).
    private func liveRestoreOffer() {
        guard let saved = liveOffer, let sender = liveSend else { return }
        liveOffer = nil
        var restored: Draft = L18TopicForm.restore(saved.page) ?? L18TopicForm.seeded(saved.draft, base: form)
        // The saved page's own route id travels with it; an older page without one gets a new id.
        if editTopicID == nil, restored.routeID == nil { restored.routeID = L18TopicForm.newRouteID() }
        // A cloud draft's rows take the stored keys (the form was kept together with that stored state, in order).
        if saved.place == .cloud { L18TopicForm.rekey(&restored, to: saved.draft) }
        withAnimation(CheinMotion.push) { form = restored }
        baseline = restored
        sender.adopt(saved)
        liveStoredRead = saved.stored
        livePlace = saved.place
        liveCloudDraft = saved.place == .cloud
        liveApplyClubRule()
        report(c("已恢复草稿", "Draft restored"))
    }

    /// 保存草稿: this device first, then the cloud draft. The words say where it is now.
    private func liveSaveDraft(_ snapshot: Draft, origin: String, thenLeave: Bool) async {
        guard let sender = liveSend else { return }
        if liveCheckAccount(), editTopicID != nil {
            withAnimation(CheinMotion.glass) { busy = nil }
            live = "no-permission"
            return
        }
        let draft: L18TopicDraft = liveDraftWithIDs()
        let result: L18TopicDraftSaveResult = await sender.save(draft, form: snapshot)
        withAnimation(CheinMotion.glass) { busy = nil }
        switch result {
        case .saved(let place, _):
            livePlace = place
            liveCloudDraft = sender.cloudDraft
            liveRestoredCopy = false
            liveCopySaved = place == .cloud
            buzz.play(.success)
            if form == snapshot {
                form.saved = "saved"
                baseline = form
            } else {
                baseline = snapshot
            }
            if thenLeave { return leave() }
            // A route that is not a draft (opened with its id) stays in its own state.
            if !origin.hasPrefix("f-"), live == origin, editTopicID == nil || liveCloudDraft { go("draft") }
            report(L18TopicSend.savedWords(place))
        case .signedOut:
            signInResume = live
            live = "signed-out"
        case .failed:
            buzz.play(.warning)
            report(c("未成功，请重试", "Didn't go through. Try again"))
        }
    }

    /// 发布: the registration first when a priced route needs it, then the send. The ID number is cleared after the answer.
    private func liveSendRoute(_ data: any L18PublishData) async {
        guard let sender = liveSend else { return }
        if liveCheckAccount() {
            if editTopicID != nil { live = "no-permission" } else { signInResume = "step3"; live = data.l18SignedIn ? "step3" : "signed-out" }
            return
        }
        let draft: L18TopicDraft = liveDraftWithIDs()
        if data.l18TopicNeedsIdentity(draft) {
            liveIdentity = await sender.readIdentity()
            if sender.needsRegistration(draft) {
                switch liveIdentity {
                case .unconfirmed?:
                    return liveApplySend(.unconfirmed(step: .identity, topicID: sender.topicID))
                case .failed(let network)?:
                    return liveApplySend(.failed(step: .identity, topicID: sender.topicID, network: network, message: nil))
                case .unavailable?:
                    liveFail = L18TopicSend.identityWords(.unavailable)
                    buzz.play(.warning)
                    live = "failed"
                    return
                default:
                    break
                }
                guard !form.realName.isEmpty, !form.idNo.isEmpty, liveConsent else {
                    // The draft stays saved (without the ID number) while the author registers.
                    if case .saved(let place, _) = await sender.save(draft, form: form) {
                        livePlace = place
                        liveCopySaved = place == .cloud
                    }
                    return liveApplySend(.identityNeeded)
                }
                let registered: L18PublisherRegisterResult = await sender.register(name: form.realName, idNumber: form.idNo, consent: liveConsent)
                liveForgetIdentity()
                liveIdentity = sender.identity
                switch registered {
                case .registered:
                    break
                case .unconfirmed:
                    return liveApplySend(.unconfirmed(step: .identity, topicID: sender.topicID))
                case .signedOut:
                    return liveApplySend(.signedOut)
                case .rejected, .failed, .unavailable:
                    liveFail = L18TopicSend.registerWords(registered)
                    buzz.play(.warning)
                    live = "failed"
                    return
                }
            }
        }
        // A send may leave its change on this device: 放弃 then deletes that copy.
        liveCopySaved = false
        liveApplySend(await sender.send(draft, form: form))
    }

    private func liveOutcomeLine(_ outcome: L18TopicOutcome) -> CheinCopy {
        let line = L18TopicSend.outcomeWords(outcome).line
        guard let note = L18TopicSend.sourceNote(liveSourceNotes) else { return line }
        return c("\(line.zh)，\(note.zh)", "\(line.en). \(note.en).")
    }

    private func liveApplySend(_ result: L18TopicSendResult) {
        liveUnconfirmed = nil
        liveSourceNotes = 0
        liveProblem = nil
        if let sender = liveSend {
            livePlace = sender.place
            liveCloudDraft = sender.cloudDraft
        }
        switch result {
        case .sent(let outcome, let topicID):
            liveOutcome = outcome
            // Read after the send: a warning never holds it back.
            if let data = CheinData.resolve(L18PublishData.self) {
                Task { @MainActor in
                    let notes = await data.l18SourceNotes(topicID: topicID)
                    if live == "review", liveOutcome == outcome { liveSourceNotes = notes }
                }
            }
            liveRefusal = nil
            form.saved = "saved"
            baseline = form
            live = "review"
            buzz.play(.success)
            report(L18TopicSend.outcomeWords(outcome).title)
            return
        case .refused(let reason, _):
            liveOutcome = nil
            liveRefusal = .some(reason)
            form.saved = "saved"
            baseline = form
            buzz.play(.warning)
            live = "rejected"
            return
        case .problems(let problems, _):
            let words: [CheinCopy] = problems.map { (problem: L18TopicProblem) -> CheinCopy in
                L18TopicSend.namesPicture(problem) ? L18TopicSend.pictureWords(L18TopicSend.pictureSpot(problem, in: form)) : L18TopicSend.problemWords(problem)
            }
            liveProblem = problems.first.flatMap { liveLeadsSomewhere($0) ? $0 : nil }
            liveFail = words.isEmpty ? c("未成功，请重试", "Didn't go through. Try again.")
                : c(words.map(\.zh).joined(separator: "、"), words.map(\.en).joined(separator: "; "))
            if let first = problems.first { liveOpenProblem(first) }
        case .signedOut:
            signInResume = "step3"
            live = "signed-out"
            return
        case .unconfirmed(let step, _):
            liveUnconfirmed = step
            buzz.play(.warning)
            live = "failed"
            return
        case .invalid(let missing):
            let list: String = missing.isEmpty ? "主题信息" : missing.joined(separator: "、")
            liveFail = c("还需填写：\(list)", "Still to fill in: \(list)")
        case .blocked(let message):
            if let message, !message.isEmpty {
                liveFail = c(message, message)
            } else {
                liveFail = c("当前账号无法发布", "This account can't publish")
            }
        case .failed(let step, _, let network, let message):
            liveFail = L18TopicSend.failureWords(step: step, network: network, message: message)
        case .identityNeeded:
            liveFail = c("实名登记未完成", "Identity registration not completed")
        case .readOnly:
            liveFail = c("此路线仅可查看", "This route is view only")
        }
        buzz.play(.warning)
        live = "failed"
    }

    /// A send or registration whose answer is unknown: one title, one line, one action. Never failed, never sent.
    private func liveUnconfirmedBanner(_ step: L18TopicStep) -> some View {
        let words = L18TopicSend.unconfirmedWords(step)
        return L18TopicEdResult(tone: .wait, title: words.title, message: words.line) {
            L18TopicEdPill(title: c("查看结果", "Check result"), kind: .primary, small: true, busy: busy == "retry") { retryPublish() }
        }
        .l18TopicRise(0)
    }

    /// 放弃 on an own theme: a failed send or an earlier visit left the change on this device, so it goes too, and the
    /// theme opens on the server's copy again. A draft saved to this device in this visit stays, and so does the copy of
    /// the last cloud save (it holds what only the page keeps, such as each place's country).
    private func liveDropCopy() {
        guard liveSend != nil, let topicID = editTopicID, livePlace != .device, !liveCopySaved else { return }
        Task { @MainActor in
            await CheinData.resolve(L18PublishData.self)?.l18DiscardSavedTopicDraft(topicID: topicID)
        }
    }

    /// 清空本地草稿: this device's copy goes; a cloud draft stays on the server.
    private func liveClearDraft() {
        guard let sender = liveSend else { return }
        let topicID: Int? = sender.topicID
        Task { @MainActor in
            await CheinData.resolve(L18PublishData.self)?.l18DiscardSavedTopicDraft(topicID: topicID)
        }
        sender.forgetDraft()
        livePlace = nil
        if editTopicID == nil { liveStoredRead = nil }
        liveCloudDraft = sender.cloudDraft
        var fresh = Draft()
        fresh.idents = []
        fresh.cast = []
        if editTopicID == nil { fresh.routeID = L18TopicForm.newRouteID() }
        withAnimation(CheinMotion.push) { form = editTopicID != nil ? baseline : fresh }
        if editTopicID == nil { baseline = form }
        scrollTarget = "fabu-name"
        buzz.play(.success)
        report(c("已清空本地草稿", "Local drafts cleared"))
    }

    /// A new route's form gets its id (not an edit of the author's: the baseline takes it too).
    private func liveStartRouteID() {
        let id: String = L18TopicForm.newRouteID()
        form.routeID = id
        baseline.routeID = id
    }

    /// The ID number (and the name and consent with it) leave memory: after an answer, on leaving, on account change.
    private func liveForgetIdentity() {
        if !form.realName.isEmpty { form.realName = "" }
        if !form.idNo.isEmpty { form.idNo = "" }
        if !baseline.realName.isEmpty || !baseline.idNo.isEmpty {
            baseline.realName = ""
            baseline.idNo = ""
        }
        liveConsent = false
    }

    /// True when the signed-in account changed since this visit began: its identity input and status are dropped.
    @discardableResult private func liveCheckAccount() -> Bool {
        guard let sender = liveSend, sender.accountChanged() else { return false }
        liveForgetIdentity()
        liveIdentity = nil
        livePlace = nil
        liveOutcome = nil
        liveUnconfirmed = nil
        if editTopicID == nil { liveCloudDraft = false }
        return true
    }

    /// Fields left for 发布者实名: only a priced route that is not registered yet.
    private var liveIdentityGaps: Int {
        guard let sender = liveSend, sender.data.l18TopicNeedsIdentity(liveDraftWithIDs()) else { return 0 }
        if liveIdentity == .registered || liveIdentity == .notRequired { return 0 }
        // Unknown status: one open item (read it again), not three empty fields.
        if let liveIdentity, L18TopicSend.identityUnknown(liveIdentity) { return 1 }
        return (form.realName.isEmpty ? 1 : 0) + (form.idNo.isEmpty ? 1 : 0) + (liveConsent ? 0 : 1)
    }

    /// Registered (or not needed here): the state only, no fields.
    private var liveIdentityDone: some View {
        HStack(spacing: CheinRadius.xs + 2) {
            Image(systemName: "checkmark.seal.fill")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.success)
                .accessibilityHidden(true)
            L18Label(copy: liveIdentity == .notRequired ? c("无需实名登记", "Not required") : c("已实名登记", "Registered"), style: .body)
            Spacer(minLength: 0)
        }
        .padding(.vertical, CheinRadius.m - 2)
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    /// The publisher status could not be read (or a registration is not confirmed): our words and 重试.
    private func liveIdentityUnknown(_ status: L18PublisherIdentityStatus) -> some View {
        HStack(spacing: CheinRadius.xs + 2) {
            Image(systemName: "exclamationmark.circle")
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .accessibilityHidden(true)
            L18Label(copy: L18TopicSend.identityWords(status) ?? c("实名状态未读取，请重试", "Status not read. Try again."), style: .body)
            Spacer(minLength: 0)
            L18TopicEdPill(title: L18Copy.retry, kind: .secondary, small: true) {
                guard let sender = liveSend else { return }
                Task { @MainActor in liveIdentity = await sender.readIdentity() }
            }
        }
        .padding(.vertical, CheinRadius.m - 2)
        .padding(.horizontal, CheinSpace.side)
    }

    /// The explicit consent tick, with the registration view's full consent text.
    private var liveConsentRow: some View {
        let consent: CheinCopy = (CheinData.resolve(L18PublishData.self)?.l18PublisherConsentText() ?? .standard).text
        return Button {
            liveCheckAccount()
            liveConsent.toggle()
            buzz.play(.selection)
        } label: {
            HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
                Image(systemName: liveConsent ? "checkmark.square.fill" : "square")
                    .font(.chein(.body))
                    .foregroundStyle(liveConsent ? CheinColor.accent : CheinColor.textTertiary)
                    .accessibilityHidden(true)
                L18Label(copy: consent, style: .footnote, color: CheinColor.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .frame(minHeight: CheinHit.minimum, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18TopicEdPress())
        .accessibilityLabel(consent.text(lang))
        .accessibilityAddTraits(liveConsent ? .isSelected : [])
    }
}

#Preview("publish-topic") {
    TopicEditorScreen(mode: .publish, state: "normal")
}

#Preview("publish-topic · f-empty") {
    NavigationStack { TopicEditorScreen(mode: .publish, state: "f-empty") }
}

#Preview("publish-topic · f-focused") {
    NavigationStack { TopicEditorScreen(mode: .publish, state: "f-focused") }
}

#Preview("publish-topic · f-filled") {
    NavigationStack { TopicEditorScreen(mode: .publish, state: "f-filled") }
}

#Preview("publish-topic · f-error") {
    NavigationStack { TopicEditorScreen(mode: .publish, state: "f-error") }
}

#Preview("publish-topic · f-loading") {
    NavigationStack { TopicEditorScreen(mode: .publish, state: "f-loading") }
}

/// The editor's date rows as the approved `fmtDate` writes them: `12月13日 19:30` / `Dec 13 19:30`, the time cut to
/// minutes; a day without a time (or 00:00) gets none. Nil for a value that is not a date.
enum L18TopicDates {
    static func parts(_ raw: String) -> (month: Int, day: Int, time: String?)? {
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "T", with: " ")
        let bits: [Substring] = text.split(separator: " ")
        guard let head = bits.first else { return nil }
        let date: [Substring] = head.split(separator: "-")
        guard date.count == 3, let month = Int(date[1]), let day = Int(date[2]), (1...12).contains(month), (1...31).contains(day) else { return nil }
        var time: String?
        if bits.count > 1 {
            let clock: String = String(bits[1].prefix(5))
            if clock.count == 5, clock != "00:00" { time = clock }
        }
        return (month, day, time)
    }
}

/// 类别 of a route: the server's list when it answered (loaded or empty); nil for a failed read.
enum L18TopicCats {
    static func answered(_ load: CheinLoad<[L18PublishOption]>) -> [L18PublishOption]? {
        switch load {
        case .loaded(let rows): return rows
        case .empty: return []
        case .failed, .loading: return nil
        }
    }
}
