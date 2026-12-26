import SwiftUI
import PhotosUI
import CheinAssets
import CheinDesign
import CheinRoute
#if canImport(UIKit)
import UIKit
#endif

struct TemplateEditorScreen: View {
    var state: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var live: String
    @State private var draft: EditorDraft
    @State private var dirty = false
    @State private var errors: [String: String] = [:]
    @State private var adv = false
    @State private var savedHour: Int?
    @State private var savedMinute: Int?
    @State private var toast: CheinCopy?
    @State private var opened: String?
    @State private var overlay: EditorOverlay?
    @State private var undoToken = 0
    @State private var undoBeats: [EditorBeat]?
    @State private var undoRules: [EditorRule]?
    @State private var undoImages: EditorImageSnap?
    @State private var ask: L18Ask<EditorAsk>?
    @State private var flow = false
    @State private var pendingDraft: EditorDraft?
    /// Live: a template write is out (its own task, not tied to the view's lifetime).
    @State private var writing = false
    private var saving: Bool { pendingDraft != nil || writing }
    @State private var submitToken = 0
    @State private var saveToken = 0
    @State private var gameTab = 0
    @State private var gameOpened = false
    @State private var gamePick = ""
    @State private var catPick: [String] = []
    /// Live: the server's categories.
    @State private var serverCats: [EditorCat] = []
    /// Live read of the categories: "loading", "loaded", "empty" or "failed".
    @State private var catsRead: String = "loading"
    /// Live: 时长 choices in minutes; empty (no row) when they did not load.
    @State private var durations: [Int] = []
    @State private var scrollTarget: String?
    @State private var preview = PreviewPlay()
    @State private var toastSeq = 0
    @State private var lift: L18TplLift?
    @State private var sizes: [String: CGSize] = [:]
    @State private var screenBottom: CGFloat = 0
    @State private var liftTick = 0
    @State private var picks = 0
    @State private var warnTick = 0
    @State private var reloading = false
    @State private var reloaded = 0
    @State private var reveal: String?
    @State private var pushed: L18Route?
    /// Live: why the last publish did not go through (shown in the failed banner instead of the sample copy).
    @State private var liveFail: CheinCopy?
    /// Live: the last write's outcome when it did not save (the failed / unknown banners read it).
    @State private var outcome: EditorOutcome?
    /// Live: the form exactly as it was sent; 刷新 asks for that write again, never a new one.
    @State private var sent: L18TemplateDraft?
    @State private var sentMode: L18TemplateSaveMode?
    /// The last write was 保存草稿 (from a story too): it is not handed back, and 重试 saves again.
    @State private var savedOnly = false
    /// Picked photo → its uploaded URL, so a retry does not upload it again.
    @State private var uploadedPictures: [String: String] = [:]
    /// Live: the system photo picker and the slot it fills.
    @State private var photoPicking = false
    @State private var photoItem: PhotosPickerItem?
    @State private var photoTarget: EditorPhotoTarget?
    private var liveBuild: Bool { CheinData.resolve(L18PublishData.self) != nil }
    /// Live, opened from a story: the template is kept for that stop only (no library line, a local copy of the form).
    /// Parts the server's template has no place for (优惠券, tools, 语音讲解, 题干音频, hints off 定位到达, 说明 of
    /// the default games) are not offered in any live entry (`liveBuild`); the save's own check stays as a safety net.
    private var storyLive: Bool { liveBuild && fromStory }
    /// Live: one of the author's own templates, read into the form (`l18LoadTemplate`), then saved as an update.
    private let editID: Int?
    /// Live, 应用 a library template or 复制为新模板 an own one (`from`, the server id): the server copies it into a draft
    /// of this account (`l18AdoptTemplate`), and the editor goes on as with one of my own drafts.
    private let adoptID: Int?
    /// Live: the signed-in account the local copy belongs to.
    private var account: String? { liveBuild ? CheinData.resolve(Studio2Account.self)?.id() : nil }
    @State private var restored = false
    /// The own template was read into the form; appearing again (back from a pushed page) doesn't read it again.
    @State private var ownLoaded = false
    /// The own template is still a draft (`draftStatus` 0): 保存草稿 is offered. A published one or one in review is not
    /// saved as a draft (`/api/template/draft` sets draft, publish and check status to 0 and takes it offline).
    @State private var ownIsDraft = false
    /// An adoption is on its way: a second read waits for it.
    @State private var adopting = false
    /// One editor visit = one template on the server (`l18SaveTemplate`'s coordinator).
    @State private var visit = UUID()
    /// Live: where the page goes back to once someone signs in ("normal" keeps the form as typed; "load" reads the
    /// template again).
    @State private var signInResume: String?
    /// Opened from a story (`from=story`): 完成 checks only the title and the game, saves, and hands the template back.
    private let fromStory: Bool
    @FocusState private var focus: String?
    @GestureState private var holding = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.l18PopAction) private var popAction
    @Environment(\.l18TemplateCreated) private var templateCreated

    init(state: String, from: String = "", editID: Int? = nil, adoptID: Int? = nil) {
        self.state = state
        self.fromStory = from == "story"
        let liveRead: Bool = state == "normal" && CheinData.resolve(L18PublishData.self) != nil
        let editing: Bool = editID != nil && liveRead
        let adopting: Bool = !editing && adoptID != nil && liveRead
        self.editID = editing ? editID : nil
        self.adoptID = adopting ? adoptID : nil
        _live = State(initialValue: editing || adopting ? "loading" : state)
        _draft = State(initialValue: EditorDraft.seeded(state))
    }

    private var busy: Bool { live == "submitting" }
    /// Saving, or a write without an answer: the form cannot change and closing asks first.
    private var locked: Bool { busy || saving || live == "unknown" }
    // v36 --ink3 on the elevated card surface.
    private static let cardDetail = CheinColor.textPrimary.opacity(0.63)

    private var guardedBack: Bool { !["review", "signed-out", "loading", "error", "load-access", "load-op", "load-invalid"].contains(live) }
    private var kitForm: Bool { live.hasPrefix("f-") }
    /// Untitled gate pages (R.error / R.signedOut / load-*): system back, no large-title band above the message.
    private var gateState: Bool { ["error", "signed-out", "load-access", "load-op", "load-invalid"].contains(live) }

    var body: some View {
        ZStack {
            CheinAmbientGround()
            VStack(spacing: 0) {
                switch live {
                case "loading":
                    // Prototype r2: R.skeleton('detail') under the 编辑玩法 large title.
                    ScrollView { L18R2Skeleton(kind: .detail) }
                        .scrollDisabled(true)
                case "error":
                    gateBox(.error(
                        CheinCopy(zh: "加载失败", en: "Couldn't load"),
                        button: CheinCopy(zh: "重新加载", en: "Reload"),
                        busy: reloading,
                        action: reload
                    ))
                case "signed-out":
                    gateBox(.signedOut {
                        opened = CheinLink.to("login")
                        pushed = L18Route("login")
                    })
                case "load-access":
                    // Prototype r2: R.noPerm — the request can't read this game.
                    gateBox(.noPermission(CheinCopy(zh: "无法打开这个玩法", en: "Can’t open this game")))
                case "load-op":
                    gateBox(L18Cuv(
                        icon: "clock",
                        title: CheinCopy(zh: "采用还没确认", en: "Not confirmed yet"),
                        detail: CheinCopy(zh: "稍后在「我的玩法」查看", en: "Check My games later"),
                        button: CheinCopy(zh: "我的玩法", en: "My games")
                    ) {
                        opened = CheinLink.to("my-templates")
                        pushed = L18Route("my-templates")
                    })
                case "load-invalid":
                    gateBox(L18Cuv(
                        icon: "exclamationmark.triangle.fill",
                        title: CheinCopy(zh: "找不到这个玩法", en: "Game not found"),
                        detail: CheinCopy(zh: "编号无效", en: "Invalid link"),
                        button: CheinCopy(zh: "返回", en: "Go back")
                    ) { leave() })
                case "review":
                    review
                case "f-empty", "f-focused", "f-filled", "f-error", "f-loading":
                    // forms-1219g: 玩法信息 on the form kit; 保存 hands the basics back to the editor.
                    TemplateBasicsForm(state: live, station: CheinCopy(zh: "第 3 站 · 外滩信号塔", en: "Stop 3 · Bund Signal Tower")) { values in
                        await applyBasics(values)
                    }
                    .id(live)
                case "normal", "draft", "submitting", "rejected", "failed", "unknown":
                    editor
                default:
                    editor
                }
            }
            if let ask { askCard(ask) }
        }
        .overlay(alignment: .bottom) { undoChrome }
        .overlay(alignment: .bottom) { trash }
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { screenBottom = geo.frame(in: .global).maxY }
                    .onChange(of: geo.frame(in: .global).maxY) { _, bottom in screenBottom = bottom }
            }
        )
        .onPreferenceChange(L18TplSizeKey.self) { new in sizes.merge(new) { _, latest in latest } }
        .onChange(of: holding) { _, now in
            // A drag the system cancelled (scroll, interruption) settles the card back without a drop.
            if !now, lift != nil { withAnimation(CheinMotion.pop) { lift = nil } }
        }
        .l18Stage(item: $overlay, kind: { self.sheetKind($0) }) { sheet($0) }
        .photosPicker(isPresented: $photoPicking, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task { @MainActor in await takePhoto(item) }
        }
        .l18SwipeGuard(overlay == nil && ask == nil && lift == nil && !locked)
        .animation(CheinMotion.pop, value: ask)
        .cheinHaptic(.medium, trigger: liftTick)
        .cheinHaptic(.selection, trigger: picks)
        .cheinHaptic(.warning, trigger: warnTick)
        .cheinHaptic(.success, trigger: reloaded)
        .task(id: toastSeq) {
            // Prototype toast stays 1.6 s.
            guard toast != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(CheinMotion.glass) { toast = nil }
        }
        .onChange(of: state) { _, new in reseed(new) }
        .task(id: submitToken) { await finishSubmit() }
        .task(id: saveToken) { await finishSave() }
        .onDisappear { pendingDraft = nil }
        .task(id: undoToken) { await expireUndo() }
        .task {
            liveGate()
            await openFreshPicker()
        }
        .task { if liveBuild, serverCats.isEmpty { await loadCategories() } }
        .task { if liveBuild, durations.isEmpty { await loadDurations() } }
        .task { await loadOwnTemplate() }
        .onAppear(perform: restoreLocalCopy)
        .cheinResumesAfterSignIn($signInResume) { next in
            if next == "load" {
                Task { @MainActor in await loadOwnTemplate(again: true) }
            } else {
                live = next
            }
        }
        .onChange(of: draft) { _, now in
            // Live: every change is kept on this device until the server confirmed the save.
            guard storyLive, restored, dirty, let account else { return }
            EditorLocalCopy.save(now, account: account)
        }
        .accessibilityIdentifier(opened ?? "template-editor")
        .navigationTitle(kitForm || ["review", "error", "signed-out", "load-access", "load-op", "load-invalid"].contains(live) ? "" : live == "loading" ? CheinCopy(zh: "编辑玩法", en: "Edit game").text(lang) : CheinCopy(zh: "编辑玩法模板", en: "Edit gameplay template").text(lang))
        // The kit form draws its own large title (CheinFormHeader); the bar stays inline above it.
        .l18TitleMode(large: !kitForm && !gateState)
        .toolbar { toolbarItems }
        .l18EditorCancel(dirty: guardedBack && (dirty || locked), shell: kitForm || gateState || L18EditorShell.states.contains(live)) { back() }
        .l18Push($pushed)
    }

    private var editing: Bool { ["normal", "draft", "submitting", "rejected", "failed", "unknown"].contains(live) }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if ["normal", "draft", "rejected", "failed"].contains(live) {
            ToolbarItem(placement: .l18Trail) {
                L18IconButton(system: "ellipsis", label: L18Copy.more) { overlay = .more }
                    .disabled(saving)
            }
        }
        if editing {
            L18ConfirmItem(copy: fromStory ? L18Copy.done : live == "rejected" ? CheinCopy(zh: "重新提交", en: "Resubmit") : CheinCopy(zh: "发布", en: "Publish"),
                           busy: busy || saving, disabled: live == "unknown", action: publish)
        }
    }

    private var editor: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if live == "draft" { draftBanner }
                        if live == "rejected" { rejectedBanner }
                        if busy { submittingBanner }
                        if live == "unknown" { unknownBanner }
                        form.opacity(locked ? 0.45 : 1).allowsHitTesting(!locked)
                        if live == "failed" { failedBanner }
                    }
                    .padding(.bottom, CheinSpace.sectionTop)
                }
                .scrollDisabled(lift != nil)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: scrollTarget) { _, id in
                    guard let id else { return }
                    withAnimation(CheinMotion.sheet) { proxy.scrollTo(id, anchor: .center) }
                    scrollTarget = nil
                }
                .onChange(of: reveal) { _, id in
                    // Prototype paintED: a just-added row scrolls into view only when it landed off screen.
                    guard let id else { return }
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 60_000_000)
                        withAnimation(CheinMotion.sheet) { proxy.scrollTo(id) }
                        reveal = nil
                    }
                }
            }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !draft.modules.contains("finish"), let message = errors["finish"] {
                L18ErrorLine(copy: zh(message)).padding(.horizontal, CheinSpace.side).padding(.top, CheinSpace.cardGap).id("finish")
            }
            if draft.gameLocked {
                // An own template whose game part this form can't show: name, cover, 类别, 奖励 and 剧情 stay editable.
                sectionHead(CheinCopy(zh: "玩法", en: "Games"))
                L18Label(copy: CheinCopy(zh: "此玩法部分内容无法在此编辑", en: "Parts of this game can’t be edited here"),
                         style: .subhead, color: CheinColor.textSecondary)
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .l18Card(radius: CheinRadius.card)
            }
            ForEach(draft.modules, id: \.self) { key in
                if key == "finish" { finishSections.transition(.l18TplInsert) }
                if key == "story" { storySection.transition(.l18TplInsert) }
            }
            rulesSection
            hero
            infoSection
            advanced
            addModuleButton
        }
    }

    private var finishSections: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(CheinCopy(zh: "玩法", en: "Games"), remove: "finish").id("finish")
            VStack(alignment: .leading, spacing: 0) {
                gameRow
                if EditorGames.find(draft.game) != nil, draft.game != "album", draft.game != "bingo" {
                    if onlyFullscreen {
                        valueRow(CheinCopy(zh: "呈现方式", en: "Display style"), value: presentCopy)
                    } else {
                        choiceRow(CheinCopy(zh: "呈现方式", en: "Display style"), value: presentCopy) { overlay = .choice("present") }
                    }
                }
            }
            .padding(.vertical, -6)
            .padding(.horizontal, 2)
            .l18Card(bad: errors["finish"] != nil && draft.game.isEmpty, radius: CheinRadius.card)
            sectionHead(CheinCopy(zh: "参与方式", en: "How to participate"))
            VStack(alignment: .leading, spacing: 0) {
                Button { overlay = .choice("join") } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            L18Label(copy: joinCopy.title, style: .body)
                            L18Label(copy: joinCopy.sub, style: .subhead, color: CheinColor.textSecondary)
                        }
                        Spacer(minLength: CheinSpace.side)
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .frame(minHeight: CheinSpace.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: "选择参与方式", en: "Choose how players join").text(lang)))
                if draft.join == "scan" {
                    L18ToggleRow(title: CheinCopy(zh: "扫完回复", en: "Reply after scanning"), isOn: flag(\.scanReply))
                    if draft.scanReply {
                        EditorBox(text: text(\.scanText, limit: 200), placeholder: CheinCopy(zh: "例如 欢迎来到老城茶馆", en: "e.g. Welcome to the Old Town Teahouse"), label: CheinCopy(zh: "扫完回复的内容", en: "Reply content after scanning"))
                    }
                }
            }
            .padding(.vertical, -6)
            .padding(.horizontal, 2)
            .l18Card(radius: CheinRadius.card)
            if !draft.game.isEmpty {
                sectionHead(CheinCopy(zh: "玩法设置", en: "Gameplay settings"))
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    EditorGameSettings(draft: $draft, error: errors["finish"], text: { text($0, limit: $1, clear: $2) }, number: { text($0, limit: $1, digits: true, clear: $2) }, int: { int($0) }, flag: { flag($0) }, choose: { overlay = .choice($0) }, dirty: { touch(); errors["finish"] = nil }, note: { report($0) }, storyLive: liveBuild)
                    if errors["finish"] != nil, !draft.game.isEmpty { L18ErrorLine(copy: zh(errors["finish"]!)) }
                    if draft.game == "qaText" || draft.game == "qaPick" { mediaRow }
                }
                .l18Card(bad: errors["finish"] != nil)
                sectionHead(CheinCopy(zh: "结果反馈", en: "Result feedback"))
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    ForEach(Array(EditorGames.feedback(draft.game).enumerated()), id: \.offset) { index, line in
                        HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                            Text("\(index + 1)")
                                .font(.chein(.caption, weight: .semibold))
                                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Circle())
                            L18Label(copy: line, style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                    L18ToggleRow(title: EditorGames.once(draft.game) ? CheinCopy(zh: "完成反馈", en: "Completion feedback") : CheinCopy(zh: "成功反馈", en: "Success feedback"), isOn: flag(\.fbPass))
                    if draft.fbPass {
                        EditorBox(text: text(\.fbPassText, limit: 2000), placeholder: CheinCopy(zh: EditorGames.once(draft.game) ? "完成反馈的文字" : "成功反馈的文字", en: EditorGames.once(draft.game) ? "Completion feedback text" : "Success feedback text"), label: CheinCopy(zh: "反馈文字", en: "Feedback text"))
                    }
                    if !EditorGames.once(draft.game) {
                        L18ToggleRow(title: CheinCopy(zh: "失败反馈", en: "Failure feedback"), isOn: flag(\.fbFail))
                        if draft.fbFail {
                            EditorBox(text: text(\.fbFailText, limit: 2000), placeholder: CheinCopy(zh: "失败反馈的文字", en: "Failure feedback text"), label: CheinCopy(zh: "失败反馈", en: "Failure feedback"))
                        }
                    }
                }
                .l18Card()
            }
        }
    }

    private var gameRow: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))
            : AnyLayout(HStackLayout(spacing: CheinRadius.s))
        return Button {
            gamePick = draft.game
            gameTab = gameTabIndex(draft.game)
            overlay = .game
        } label: {
            layout {
                if let game = EditorGames.find(draft.game) {
                    // Prototype `.topic-template-pt-gi.<group tint>`: the chosen game's tile carries its group colour.
                    Image(systemName: game.symbol)
                        .font(.chein(.title3))
                        .foregroundStyle(game.tint)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(game.tint.opacity(0.16), in: CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: 2) {
                        L18Label(copy: game.title, style: .body)
                        L18Label(copy: CheinCopy(zh: "\(game.group.zh) · \(game.sub.zh)", en: "\(game.group.en) · \(game.sub.en)"), style: .subhead, color: CheinColor.textSecondary)
                            .lineLimit(typeSize > .large ? nil : 1)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    L18Label(copy: CheinCopy(zh: "更换", en: "Change"), style: .subhead, weight: .medium, color: CheinColor.accent)
                        .layoutPriority(1)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        L18Label(copy: CheinCopy(zh: "选择玩法", en: "Choose a game mode"), style: .body)
                        L18Label(
                            copy: errors["finish"] == nil
                                ? CheinCopy(zh: "问答、推理、互动、挑战四类", en: "Quiz, deduction, interaction, challenge: four kinds")
                                : zh(errors["finish"]!),
                            style: .subhead,
                            color: errors["finish"] == nil ? CheinColor.textSecondary : CheinColor.destructive
                        )
                        .lineLimit(typeSize > .large || errors["finish"] != nil ? nil : 1)
                    }
                    if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    L18Label(copy: CheinCopy(zh: "选择", en: "Select"), style: .subhead, weight: .medium, color: CheinColor.accent)
                        .layoutPriority(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + 2, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle())
    }

    private var mediaRow: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            L18Label(copy: CheinCopy(zh: "题干附件", en: "Question attachment"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
            HStack(spacing: CheinSpace.cardGap) {
                Button {
                    if liveBuild, draft.qImg.isEmpty { pickPhoto(.question); return }
                    // Prototype qimg: toggles the sample question picture (game-detail-observation).
                    draft.qImg = draft.qImg.isEmpty ? EditorPictures.question : ""
                    touch()
                    report(!draft.qImg.isEmpty ? CheinCopy(zh: "题干配图已上传", en: "Question image uploaded") : CheinCopy(zh: "已删除题干配图", en: "Question image deleted"))
                } label: {
                    if draft.qImg.isEmpty {
                        mediaSlot("photo.badge.plus", CheinCopy(zh: "配图", en: "Images"), on: false)
                    } else {
                        EditorPicture(path: draft.qImg)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side, maxHeight: CheinSpace.rowHeight + CheinSpace.side)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                }
                .buttonStyle(L18PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: draft.qImg.isEmpty ? "上传题干配图" : "删除题干配图", en: draft.qImg.isEmpty ? "Upload question image" : "Delete question image").text(lang)))
                if !liveBuild {
                    Button {
                        draft.qAudio.toggle()
                        touch()
                        report(draft.qAudio ? CheinCopy(zh: "题干音频已上传", en: "Question audio uploaded") : CheinCopy(zh: "已删除题干音频", en: "Question audio deleted"))
                    } label: {
                        mediaSlot(draft.qAudio ? "checkmark" : "waveform", CheinCopy(zh: draft.qAudio ? "已配音频" : "配音", en: draft.qAudio ? "Audio added" : "Voiceover"), on: draft.qAudio)
                    }
                    .buttonStyle(L18PressStyle())
                }
            }
        }
    }

    private func mediaSlot(_ symbol: String, _ title: CheinCopy, on: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.chein(.title3))
            L18Label(copy: title, style: .caption, color: on ? CheinColor.success : CheinColor.textSecondary, align: .center)
        }
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight + CheinSpace.side)
        .background(on ? CheinColor.success.opacity(0.14) : CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        .foregroundStyle(on ? CheinColor.success : CheinColor.textSecondary)
    }

    private var storySection: some View {
        let keys = draft.beats.map { $0.id.uuidString }
        return VStack(alignment: .leading, spacing: 0) {
            sectionHead(CheinCopy(zh: "剧情故事", en: "Story"), remove: "story").id("story")
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ForEach(Array(draft.beats.enumerated()), id: \.element.id) { index, beat in
                    beatCard(index: index, beat: beat)
                        .l18TplSlot(
                            key: beat.id.uuidString,
                            lifted: lift?.key == beat.id.uuidString,
                            lift: lift,
                            shift: shift(group: "beats", index: index, keys: keys)
                        )
                        .gesture(liftGesture(group: "beats", key: beat.id.uuidString, index: index, keys: { draft.beats.map { $0.id.uuidString } }))
                        .transition(.l18TplInsert)
                        .id(beat.id.uuidString)
                }
                Button(action: addBeat) {
                    addLabel(CheinCopy(zh: "添加时间节点 · 延长时间线", en: "Add time stop · extend the timeline"))
                }
                .buttonStyle(L18PressStyle())
                if let message = errors["story"] { L18ErrorLine(copy: zh(message)) }
            }
            .l18Card(bad: errors["story"] != nil)
            L18Label(copy: CheinCopy(zh: "长按时间节点可拖动排序，拖到底部删除", en: "Long-press a moment to reorder · drag to the bottom to delete"), style: .footnote, color: CheinColor.textTertiary)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
        }
    }

    private func beatCard(index: Int, beat: EditorBeat) -> some View {
        let group = "img-\(beat.id.uuidString)"
        let imageKeys = beat.images.indices.map { "\(group)-\($0)" }
        return VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack(spacing: 6) {
                Text("\(index + 1)")
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minWidth: CheinSpace.cardGap + 4, minHeight: CheinSpace.cardGap + 4)
                    .background(CheinColor.strong, in: CheinRadius.continuous(CheinRadius.xs))
                L18Label(copy: CheinCopy(zh: "时间节点", en: "Timeline point"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                Spacer(minLength: 0)
                Image(systemName: "line.3.horizontal")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(CheinCopy(zh: "长按拖动排序，拖到底部删除", en: "Hold and drag to reorder; drag to the bottom to delete").text(lang)))
            EditorBox(text: beatText(index), placeholder: CheinCopy(zh: "这一刻发生了什么？写下玩家此时读到的片段…", en: "What happened at this moment? Write what the player reads here…"), label: CheinCopy(zh: "时间节点内容", en: "Timeline point content"))
            EditorLine(text: beatTag(index), placeholder: CheinCopy(zh: "时刻标签，如「此刻」", en: "Moment label, like \"Right now\""), label: CheinCopy(zh: "时刻标签", en: "Moment label"))
            HStack {
                L18Label(copy: CheinCopy(zh: "配图（最多 6 张）", en: "Images (up to 6)"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: CheinCopy(zh: "\(beat.images.count)/6", en: "\(beat.images.count)/6"), style: .footnote, color: CheinColor.textTertiary)
                    .contentTransition(.numericText())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 4), spacing: CheinRadius.xs) {
                ForEach(Array(beat.images.enumerated()), id: \.offset) { imageIndex, path in
                    let key = "\(group)-\(imageIndex)"
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { EditorPicture(path: path) }
                        .clipShape(CheinRadius.continuous(CheinRadius.xs))
                        .l18TplSlot(key: key, lifted: lift?.key == key, lift: lift, shift: 0)
                        .gesture(liftGesture(group: group, key: key, index: imageIndex, keys: { imageKeys }, grid: true))
                        .transition(.l18TplInsert)
                        .accessibilityLabel(Text(CheinCopy(zh: "剧情配图 \(imageIndex + 1)，长按拖动", en: "Story picture \(imageIndex + 1). Hold and drag").text(lang)))
                }
                if beat.images.count < 6 {
                    Button { addBeatImage(index) } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "plus")
                            L18Label(copy: CheinCopy(zh: "加图", en: "Add image"), style: .caption, color: CheinColor.textSecondary, align: .center)
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay(CheinRadius.continuous(CheinRadius.xs).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(L18PressStyle())
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityLabel(Text(CheinCopy(zh: "添加图片", en: "Add image").text(lang)))
                }
            }
        }
        .padding(CheinSpace.cardGap - 4)
        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
    }

    private var rulesSection: some View {
        let keys = draft.rules.map { $0.id.uuidString }
        return VStack(alignment: .leading, spacing: 0) {
            sectionHead(CheinCopy(zh: "玩法规则", en: "Gameplay rules"), required: true).id("rules")
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ForEach(Array(draft.rules.enumerated()), id: \.element.id) { index, rule in
                    HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
                        Text("\(index + 1)")
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .frame(minWidth: CheinSpace.titleToContent + 2, minHeight: CheinSpace.titleToContent + 2)
                            .background(CheinColor.primaryFill, in: CheinRadius.continuous(CheinRadius.s))
                            .padding(.top, CheinRadius.xs + 2)
                            .contentTransition(.numericText())
                            .accessibilityLabel(Text(CheinCopy(zh: "第 \(index + 1) 步，长按拖动排序", en: "Step \(index + 1). Hold and drag to reorder").text(lang)))
                        EditorBox(text: ruleText(index), placeholder: CheinCopy(zh: "第 \(index + 1) 步要玩家做什么", en: "What the player does in step \(index + 1)"), label: CheinCopy(zh: "第 \(index + 1) 步", en: "Step \(index + 1)"), minLines: 1)
                            .focused($focus, equals: rule.id.uuidString)
                    }
                    .contentShape(Rectangle())
                    .l18TplSlot(
                        key: rule.id.uuidString,
                        lifted: lift?.key == rule.id.uuidString,
                        lift: lift,
                        shift: shift(group: "rules", index: index, keys: keys)
                    )
                    .gesture(liftGesture(group: "rules", key: rule.id.uuidString, index: index, keys: { draft.rules.map { $0.id.uuidString } }))
                    .transition(.l18TplInsert)
                    .id(rule.id.uuidString)
                }
                if draft.rules.count < 10 {
                    Button(action: addRule) { addLabel(CheinCopy(zh: "添加一步", en: "Add a step")) }
                        .buttonStyle(L18PressStyle())
                        .transition(.opacity)
                }
                if let message = errors["rules"] { L18ErrorLine(copy: zh(message)) }
            }
            .l18Card(bad: errors["rules"] != nil, radius: CheinRadius.card)
            if draft.rules.count > 1 {
                L18Label(copy: CheinCopy(zh: "长按步骤可拖动排序，拖到底部删除", en: "Long-press a step to reorder · drag to the bottom to delete"), style: .footnote, color: CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                    .transition(.opacity)
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { overlay = .cover } label: {
                ZStack {
                    CheinColor.secondaryFill
                    if !draft.cover.isEmpty {
                        // Prototype `.topic-template-pt-cover img`: the picked cover fills the 1:1 (mini-program) frame.
                        EditorPicture(path: draft.cover)
                        VStack {
                            Spacer(minLength: 0)
                            HStack {
                                HStack(spacing: 4) {
                                    Image(systemName: "camera")
                                        .font(.chein(.caption, weight: .semibold))
                                    L18Label(copy: CheinCopy(zh: "更换封面", en: "Change cover"), style: .caption, color: CheinColor.textSecondary)
                                }
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .padding(.horizontal, CheinRadius.xs + 2)
                                    .frame(minHeight: CheinSpace.titleToContent)
                                    .background(CheinColor.ground.opacity(0.35), in: Capsule())
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(Capsule().strokeBorder(CheinColor.textTertiary, lineWidth: 1))
                                Spacer(minLength: 0)
                            }
                        }
                        .padding(CheinRadius.xs + 2)
                    } else {
                        VStack(spacing: CheinRadius.xs) {
                            Image(systemName: "plus")
                                .font(.chein(.title2, weight: .bold))
                                .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                                .background(CheinColor.ground.opacity(0.35), in: Circle())
                            L18Label(copy: CheinCopy(zh: "上传玩法封面", en: "Upload game cover"), style: .footnote, color: CheinColor.textSecondary, align: .center)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
            }
            .buttonStyle(L18PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: !draft.cover.isEmpty ? "更换玩法封面" : "上传玩法封面", en: !draft.cover.isEmpty ? "Change game cover" : "Upload game cover").text(lang)))
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("*").font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.destructive).accessibilityHidden(true)
                TextField(CheinCopy(zh: "给这个玩法起个名字", en: "Name this gameplay").text(lang), text: text(\.title, limit: 20, newlines: false, clear: "title"), axis: .vertical)
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .focused($focus, equals: "title")
                    .submitLabel(.done)
                    .accessibilityLabel(Text(CheinCopy(zh: "玩法标题", en: "Gameplay title").text(lang)))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.cardGap)
            if let message = errors["title"] {
                L18ErrorLine(copy: zh(message)).padding(.horizontal, CheinSpace.side).padding(.bottom, CheinSpace.cardGap)
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .clipShape(CheinRadius.continuous(CheinRadius.card))
        .overlay {
            if errors["title"] != nil {
                CheinRadius.continuous(CheinRadius.card).strokeBorder(CheinColor.destructive.opacity(0.8), lineWidth: 1.5)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop - 8)
        .id("title")
        .animation(CheinMotion.glass, value: errors["title"] != nil)
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(CheinCopy(zh: "模板信息", en: "Template info"))
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    L18Req(copy: CheinCopy(zh: "玩法看点", en: "Gameplay highlights"))
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "\(draft.desc.count)/30", en: "\(draft.desc.count)/30"), style: .footnote, color: CheinColor.textTertiary)
                }
                .id("desc")
                EditorBox(text: text(\.desc, limit: 30, clear: "desc"), placeholder: CheinCopy(zh: "一句话介绍这个玩法的看点", en: "One line on what makes this game worth playing"), label: CheinCopy(zh: "玩法看点", en: "Gameplay highlights"))
                if let message = errors["desc"] { L18ErrorLine(copy: zh(message)) }
                L18Req(copy: CheinCopy(zh: "玩法类别", en: "Gameplay category")).id("cats")
                L18Flow(spacing: CheinRadius.xs) {
                    ForEach(draft.cats, id: \.self) { key in
                        Button {
                            draft.cats.removeAll { $0 == key }
                            touch()
                            report(CheinCopy(zh: "移除成功", en: "Removed"))
                        } label: {
                            HStack(spacing: 6) {
                                // Prototype catChip: the category's own icon (assets/topic-template/cat/<key>.png), contained.
                                CheinPicture(EditorPictures.cat(EditorGames.catIcon(key)), mode: .fit)
                                    .frame(width: CheinSpace.side + 4, height: CheinSpace.side + 4)
                                L18Label(copy: EditorGames.cat(key), style: .footnote, weight: .medium)
                                Image(systemName: "xmark").font(.chein(.caption, weight: .bold))
                            }
                            .padding(.horizontal, CheinSpace.cardGap)
                            .frame(minHeight: CheinHit.minimum)
                            .background(EditorGames.catInk(key).opacity(0.18), in: Capsule())
                            .foregroundStyle(EditorGames.catInk(key))
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "删除类别 \(EditorGames.cat(key).zh)", en: "Delete category \(EditorGames.cat(key).en)").text(lang)))
                    }
                    Button {
                        catPick = draft.cats
                        overlay = .cats
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                            L18Label(copy: CheinCopy(zh: "添加类别", en: "Add category"), style: .footnote, color: CheinColor.textSecondary)
                        }
                        .padding(.horizontal, CheinSpace.cardGap)
                        .frame(minHeight: CheinHit.minimum)
                        .overlay(Capsule().strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    .buttonStyle(L18PressStyle())
                }
                if let message = errors["cats"] { L18ErrorLine(copy: zh(message)) }
                // From a story the template is saved for that stop only, not into the library: the line would be false.
                if !storyLive {
                    VStack(alignment: .leading, spacing: 2) {
                        L18Label(copy: CheinCopy(zh: "先保存为我的玩法", en: "Saved to My Games first"), style: .body, weight: .medium)
                        L18Label(copy: CheinCopy(zh: "发布后进入你的模板库，发布主题时可以直接选用", en: "Once published it goes into your template library, ready to use when you publish a theme"), style: .footnote, color: CheinColor.textTertiary)
                    }
                    .padding(.top, CheinSpace.cardGap)
                }
            }
            .l18Card(bad: errors["desc"] != nil || errors["cats"] != nil)
        }
    }

    private var advanced: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { adv.toggle() }
            } label: {
                HStack {
                    L18Label(copy: CheinCopy(zh: "高级设置", en: "Advanced settings"), style: .body, weight: .bold)
                    Spacer(minLength: CheinSpace.side)
                    Image(systemName: "chevron.right")
                        .font(.chein(.body, weight: .semibold))
                        .rotationEffect(.degrees(adv ? 90 : 0))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(L18PressStyle())
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.sectionTop)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(Text(adv ? CheinCopy(zh: "已展开", en: "Expanded").text(lang) : CheinCopy(zh: "已收起", en: "Collapsed").text(lang)))
            if adv {
                VStack(alignment: .leading, spacing: 0) {
                    if EditorGames.isQA(draft.game) {
                        VStack(alignment: .leading, spacing: 0) {
                            L18Label(copy: CheinCopy(zh: "作答规则", en: "Answer rules"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                                .padding(.bottom, CheinSpace.cardGap)
                            choiceRow(CheinCopy(zh: "次数上限", en: "Usage limit"), value: triesCopy) { overlay = .choice("tries") }
                            choiceRow(CheinCopy(zh: "次数用完后", en: "After uses run out"), value: revealCopy) { overlay = .choice("reveal") }
                        }
                        .l18Card()
                    }
                    // From a story with live data hints are kept only on a location node (定位到达).
                    if draft.modules.contains("finish"), !draft.game.isEmpty, !liveBuild || draft.join == "gps" {
                        sectionHead(CheinCopy(zh: "提示", en: "Hint"))
                        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                            L18ToggleRow(title: CheinCopy(zh: "提示", en: "Hint"), subtitle: CheinCopy(zh: "玩家卡住时可以看", en: "Players can look here when stuck"), isOn: flag(\.hint))
                            if draft.hint {
                                EditorLine(text: text(\.hint1), placeholder: CheinCopy(zh: "一级提示，如：留意脚下的石板", en: "A first-level hint, e.g. watch the stone slabs underfoot"), label: CheinCopy(zh: "一级提示", en: "First hint"))
                                EditorLine(text: text(\.hint2), placeholder: CheinCopy(zh: "二级提示（可选）", en: "Second-level hint (optional)"), label: CheinCopy(zh: "二级提示", en: "Second hint"))
                                EditorLine(text: text(\.hint3), placeholder: CheinCopy(zh: "备用答案，卡住时直接给出", en: "Backup answer, shown directly when stuck"), label: CheinCopy(zh: "备用答案", en: "Backup answer"))
                            }
                        }
                        .l18Card()
                    }
                    if draft.modules.contains("reward") { rewardSection.transition(.l18TplInsert) }
                    // From a story with live data no audio is sent (语音讲解 has no upload here): no tool section.
                    if !liveBuild {
                    sectionHead(CheinCopy(zh: "互动工具", en: "Interactive tools")).id("voice")
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(draft.tools, id: \.self) { key in
                            if let tool = EditorGames.tool(key) {
                                Button { configureTool(tool) } label: {
                                    HStack(spacing: CheinSpace.cardGap) {
                                        Image(systemName: tool.symbol)
                                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                                        VStack(alignment: .leading, spacing: 2) {
                                            L18Label(copy: tool.title, style: .body, weight: .semibold)
                                            L18Label(copy: key == "voice" ? (draft.voice.isEmpty ? CheinCopy(zh: "未上传", en: "Not uploaded") : CheinCopy(zh: draft.voice, en: L18English.of(draft.voice))) : tool.sub, style: .footnote, color: CheinColor.textTertiary)
                                        }
                                        Spacer(minLength: CheinSpace.side)
                                        HStack(spacing: 2) {
                                            L18Label(copy: CheinCopy(zh: "配置", en: "Configuration"), style: .footnote, weight: .semibold)
                                            Image(systemName: "chevron.right")
                                                .font(.chein(.caption, weight: .semibold))
                                                .foregroundStyle(CheinColor.textTertiary)
                                        }
                                        .padding(.horizontal, CheinSpace.cardGap)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.secondaryFill, in: Capsule())
                                    }
                                    .frame(minHeight: CheinSpace.rowHeight)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(L18PressStyle())
                                .foregroundStyle(CheinColor.textSecondary)
                                .transition(.l18TplInsert)
                            }
                        }
                        Button { overlay = .tools } label: { addLabel(CheinCopy(zh: "添加互动工具", en: "Add interactive tool")) }
                            .buttonStyle(L18PressStyle())
                        if let message = errors["voice"] { L18ErrorLine(copy: zh(message)) }
                    }
                    .l18Card(bad: errors["voice"] != nil)
                    }
                    VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                        L18Label(copy: CheinCopy(zh: "所需材料", en: "Materials needed"), style: .footnote, color: CheinColor.textSecondary)
                        EditorLine(text: text(\.materials), placeholder: CheinCopy(zh: "如：手机、笔", en: "e.g. Phone, pen"), label: CheinCopy(zh: "所需材料", en: "Materials needed"))
                        if !durations.isEmpty {
                            choiceRow(CheinCopy(zh: "时长", en: "Duration"), value: minutesCopy) { overlay = .choice("minutes") }
                        }
                    }
                    .l18Card()
                }
                .transition(.l18TplInsert)
            }
        }
    }

    private var rewardSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionHead(CheinCopy(zh: "完成奖励", en: "Completion reward"), remove: "reward").id("reward")
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if !liveBuild { L18ToggleRow(title: CheinCopy(zh: "优惠券", en: "Coupon"), isOn: flag(\.rwCoupon, clear: "reward")) }
                if draft.rwCoupon, !liveBuild {
                    Button { overlay = .choice("coupon") } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                L18Label(copy: couponCopy?.title ?? CheinCopy(zh: "选择优惠券", en: "Choose a coupon"), style: .body, weight: .semibold)
                                L18Label(copy: couponCopy?.sub ?? CheinCopy(zh: "从我已发布的券里选，节点完成奖励", en: "Pick from my published coupons as a stop-completion reward"), style: .footnote, color: CheinColor.textTertiary)
                            }
                            Spacer(minLength: CheinSpace.side)
                            Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(minHeight: CheinSpace.rowHeight)
                    }
                    .buttonStyle(L18PressStyle())
                }
                L18ToggleRow(title: CheinCopy(zh: "勋章", en: "Badges"), isOn: flag(\.rwMedal, clear: "reward"))
                if draft.rwMedal {
                    HStack(spacing: CheinSpace.cardGap) {
                        Button {
                            // Live: the picture opens the picker (上传 / 更换); 移除 beside it clears.
                            if liveBuild { pickPhoto(.medal); return }
                            // Prototype medal: toggles the sample 3D star (assets/topic-template/3d/star.png).
                            draft.medalImg = draft.medalImg.isEmpty ? EditorPictures.medal : ""
                            touch()
                            errors["reward"] = nil
                            report(!draft.medalImg.isEmpty ? CheinCopy(zh: "勋章图片已上传", en: "Badge image uploaded") : CheinCopy(zh: "已清除勋章图片", en: "Badge image cleared"))
                        } label: {
                            ZStack {
                                if draft.medalImg.isEmpty {
                                    CheinColor.secondaryFill
                                    Image(systemName: "plus")
                                        .font(.chein(.title3))
                                        .foregroundStyle(CheinColor.textSecondary)
                                } else {
                                    CheinColor.success.opacity(0.14)
                                    EditorPicture(path: draft.medalImg, mode: .fit)
                                        .padding(6)
                                }
                            }
                            .frame(width: CheinSpace.rowHeight + 2, height: CheinSpace.rowHeight + 2)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: !draft.medalImg.isEmpty ? "更换勋章图片" : "上传勋章图片", en: !draft.medalImg.isEmpty ? "Change badge image" : "Upload badge image").text(lang)))
                        if liveBuild, !draft.medalImg.isEmpty {
                            Button {
                                draft.medalImg = ""
                                touch()
                            } label: {
                                L18Label(copy: CheinCopy(zh: "移除", en: "Remove"), style: .footnote, weight: .semibold)
                                    .padding(.horizontal, CheinSpace.cardGap)
                                    .frame(minHeight: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: Capsule())
                            }
                            .buttonStyle(L18PressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "移除勋章图片", en: "Remove badge image").text(lang)))
                        }
                        EditorLine(text: text(\.medalName, clear: "reward"), placeholder: CheinCopy(zh: "勋章名称，如 老城探秘者", en: "Badge name, e.g. Old Town Explorer"), label: CheinCopy(zh: "勋章名称", en: "Badge name"))
                    }
                    choiceRow(CheinCopy(zh: "勋章样式", en: "Badge style"), value: medalStyleCopy) { overlay = .choice("medalStyle") }
                }
                if let message = errors["reward"] { L18ErrorLine(copy: zh(message)) }
            }
            .l18Card(bad: errors["reward"] != nil)
        }
    }

    @ViewBuilder
    private var addModuleButton: some View {
        let left = EditorGames.modules.filter { !draft.modules.contains($0.key) && !(liveBuild && $0.key == "voice") && !(draft.gameLocked && $0.key == "finish") }
        if draft.modules.isEmpty {
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "tray").font(.chein(.title2)).foregroundStyle(CheinColor.textSecondary).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                L18Label(copy: CheinCopy(zh: "还没有添加玩法模块", en: "No game module added yet"), style: .body, weight: .semibold, align: .center)
                CheinButton(CheinCopy(zh: "添加模块", en: "Add module").text(lang)) { overlay = .add }
            }
            .padding(CheinSpace.side)
        } else if !left.isEmpty {
            Button { overlay = .add } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    L18Label(copy: CheinCopy(zh: "添加模块", en: "Add module"), style: .body, weight: .semibold)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            }
            .buttonStyle(L18PressStyle())
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.cardGap)
        }
    }

    private var review: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                VStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "clock")
                        .font(.chein(.largeTitle, weight: .bold))
                        .foregroundStyle(CheinColor.warning)
                        .frame(width: CheinSpace.rowHeight + CheinSpace.side + 6, height: CheinSpace.rowHeight + CheinSpace.side + 6)
                        .background(CheinColor.warning.opacity(0.16), in: Circle())
                        .padding(.top, CheinSpace.side + 2)
                        .modifier(L18TplRise())
                    L18Label(copy: CheinCopy(zh: "已提交审核", en: "Submitted for review"), style: .title2, weight: .bold, align: .center)
                    L18Label(copy: CheinCopy(zh: "审核通过后进入你的模板库，可以用于新的城市路线。", en: "Once approved, it joins your template library and can be used for new city routes."), style: .body, color: CheinColor.textSecondary, align: .center)
                }
                .frame(maxWidth: .infinity)
                Button { openPreview(game: draft.game, start: "arrival") } label: {
                    HStack(spacing: CheinRadius.s) {
                        // Prototype `.topic-template-pt-sum img`: 72 × 72, radius 12, the cover; the sample picture only on the
                        // review host (a live template without a cover shows the empty tile).
                        EditorPicture(path: draft.cover.isEmpty && CheinData.showsSample("template-editor") ? EditorPictures.fallbackCover : draft.cover)
                            .frame(width: CheinSpace.rowHeight + 10, height: CheinSpace.rowHeight + 10)
                            .background(CheinColor.secondaryFill)
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                        VStack(alignment: .leading, spacing: 2) {
                            L18Label(copy: CheinCopy(zh: draft.title.isEmpty ? "未命名玩法" : draft.title, en: draft.title.isEmpty ? "Untitled game" : L18English.of(draft.title)), style: .body, weight: .semibold)
                            L18Label(copy: reviewMeta, style: .footnote, color: CheinColor.textTertiary)
                            HStack(spacing: 4) {
                                Image(systemName: "clock").font(.chein(.caption))
                                L18Label(copy: CheinCopy(zh: "审核中", en: "Under review"), style: .caption, weight: .semibold, color: CheinColor.warning)
                            }
                            .foregroundStyle(CheinColor.warning)
                            .padding(.horizontal, CheinRadius.xs)
                            .padding(.vertical, 3)
                            .background(CheinColor.warning.opacity(0.16), in: Capsule())
                            .padding(.top, 4)
                        }
                        Spacer(minLength: CheinSpace.side)
                        Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                    }
                    .padding(CheinRadius.s)
                    .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                }
                .buttonStyle(L18PressStyle())
                CheinButton(L18Copy.projects.text(lang)) {
                    // Prototype: data-push="my-projects" data-params='{"tab":"template"}'.
                    opened = CheinLink.to("my-projects")
                    pushed = L18Route("my-projects", params: ["tab": "template"])
                }
                CheinButton(CheinCopy(zh: "继续编辑", en: "Continue editing").text(lang), kind: .secondary) { live = "normal" }
                CheinButton(CheinCopy(zh: "返回模板库", en: "Back to template library").text(lang), kind: .secondary) {
                    // Prototype: data-tab="publish" — the 发布 tab's root page is the template library (`template`).
                    opened = CheinLink.to("template")
                    pushed = L18Route("template")
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private var reviewMeta: CheinCopy {
        let game = EditorGames.find(draft.game)?.title
        let cats = draft.cats.map { EditorGames.cat($0) }
        let zh = [game?.zh, cats.map(\.zh).joined(separator: "、")].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        let en = [game?.en, cats.map(\.en).joined(separator: ", ")].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        return CheinCopy(zh: zh.isEmpty ? "未选玩法" : zh, en: en.isEmpty ? "No game selected" : en)
    }

    private var draftBanner: some View {
        let stamp = savedHour.map { hour in String(format: "%02d:%02d", hour, savedMinute ?? 0) }
        return banner(
            "doc.text",
            CheinCopy(
                zh: stamp.map { "草稿已保存 · \($0)" } ?? "草稿已保存",
                en: stamp.map { "Draft saved · \($0)" } ?? "Draft saved"
            ),
            CheinCopy(zh: "可以随时回到模板库继续编辑。", en: "You can return to the template library to keep editing anytime."),
            CheinColor.accent
        )
    }

    private var submittingBanner: some View {
        banner("clock", CheinCopy(zh: "正在提交审核…", en: "Submitting for review…"), CheinCopy(zh: "请稍候，内容已保留。", en: "Please wait. Your content is saved."), CheinColor.accent)
            .accessibilityAddTraits(.updatesFrequently)
    }

    private var rejectedBanner: some View {
        banner(
            "exclamationmark.triangle",
            CheinCopy(zh: "未通过审核", en: "Didn't pass review"),
            CheinCopy(zh: "封面图包含第三方商标，请替换后重新提交", en: "The cover image contains a third-party trademark. Please replace it and resubmit"),
            CheinColor.destructive,
            action: (CheinCopy(zh: "修改后重新提交", en: "Resubmit after editing"), publish)
        )
    }

    private var failedBanner: some View {
        Group {
            switch outcome {
            case .rejected(let line):
                banner("exclamationmark.triangle", CheinCopy(zh: "未成功", en: "Failed"), line, CheinColor.destructive, action: (L18Copy.retry, retry))
            case .notSent:
                banner("exclamationmark.triangle", CheinCopy(zh: "未保存", en: "Not saved"), nil, CheinColor.destructive, action: (L18Copy.retry, retry))
            case .uploadFailed:
                banner("exclamationmark.triangle", CheinCopy(zh: "图片上传失败，请重试", en: "Image upload failed. Try again"), nil, CheinColor.destructive, action: (L18Copy.retry, retry))
            case .unsupported(let names):
                banner("exclamationmark.triangle", CheinCopy(zh: "无法保存", en: "Can't save"), names, CheinColor.destructive, action: (CheinCopy(zh: "修改", en: "Edit"), { outcome = nil; live = "normal" }))
            case .unknown, .none:
                banner(
                    "wifi.slash",
                    CheinCopy(zh: "玩法没有发布成功", en: "Gameplay wasn’t published"),
                    liveFail ?? CheinCopy(zh: "网络暂时不可用，内容已保留，请重试", en: "Network is temporarily unavailable; your content is saved. Please retry"),
                    CheinColor.destructive,
                    action: (L18Copy.retry, publish)
                )
            }
        }
        .padding(.top, CheinSpace.side + 2)
    }

    /// Live: sent, no answer. 刷新 asks for the same write again.
    private var unknownBanner: some View {
        banner("clock", CheinCopy(zh: "未确认", en: "Not confirmed"), nil, CheinColor.warning, action: (CheinCopy(zh: "刷新", en: "Refresh"), refresh))
    }

    /// Prototype `.topic-template-pt-banner`: tinted strip, glyph, white title, tinted message, optional small danger button.
    private func banner(_ symbol: String, _ title: CheinCopy, _ message: CheinCopy?, _ ink: Color, action: (CheinCopy, () -> Void)? = nil) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.xs + 2) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .foregroundStyle(ink)
                .padding(.top, 1)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: title, style: .body, weight: .semibold)
                if let message { L18Label(copy: message, style: .footnote, color: ink) }
                if let action {
                    Button {
                        warnTick += 1
                        action.1()
                    } label: {
                        Text(action.0.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.destructive)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.destructive.opacity(0.16), in: Capsule())
                    }
                    .buttonStyle(L18PressStyle())
                    .padding(.top, CheinRadius.xs + 2)
                    .disabled(busy || saving)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, CheinRadius.s)
        .padding(.horizontal, CheinRadius.s + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 4)
        .padding(.bottom, CheinRadius.xs + 2)
        .accessibilityElement(children: .contain)
    }

    /// Prototype r2 `.r2-cuv` gate, top-aligned under the (empty) nav bar.
    private func gateBox(_ box: L18Cuv) -> some View {
        box
            .frame(maxHeight: .infinity, alignment: .top)
            .modifier(L18TplRise())
    }

    /// Prototype `ui.error` retry: spinner 0.9 s, then the editor with a success tap.
    private func reload() {
        guard !reloading else { return }
        reloading = true
        if editID != nil || adoptID != nil {
            Task { @MainActor in await loadOwnTemplate(again: true) }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard reloading, live == "error" else { return }
            reloading = false
            reloaded += 1
            draft = EditorDraft()
            live = "normal"
        }
    }

    @ViewBuilder
    private func sheet(_ item: EditorOverlay) -> some View {
        switch item {
        case .game: gameSheet
        case .tools: toolSheet
        case .cats: catSheet
        case .add: addSheet
        case .more:
            // Editing an own template: 保存草稿 only while it is still a draft.
            let moreItems: [L18MenuItem?] = [
                L18MenuItem(id: "preview", title: CheinCopy(zh: "查看预览", en: "View preview")),
                editID == nil || ownIsDraft ? L18MenuItem(id: "draft", title: CheinCopy(zh: "保存草稿", en: "Save draft")) : nil,
                // Live: nobody else can open an unpublished game, and there is no link to send.
                liveBuild ? nil : L18MenuItem(id: "share", title: CheinCopy(zh: "分享给合作者", en: "Share with collaborators")),
                L18MenuItem(id: "discard", title: CheinCopy(zh: "放弃编辑", en: "Discard edits"), destructive: true)
            ]
            L18MenuSheet(title: L18Copy.more, items: moreItems.compactMap { $0 }) { item in
                overlay = nil
                // Prototype preview2 / share: the action sheet closes first, the next sheet rises 0.32 s later.
                if item.id == "preview" || item.id == "share" {
                    let id = item.id
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 320_000_000)
                        if id == "preview" { openPreview(game: draft.game, start: "arrival") } else { overlay = .share }
                    }
                } else if item.id == "draft" {
                    saveDraft()
                } else {
                    // Prototype 更多 › 放弃编辑: the dialog keeps the default 取消.
                    confirmDiscard(cancel: L18Copy.cancel)
                }
            }
        case .share:
            L18ShareSheet(message: CheinCopy(zh: draft.title.isEmpty ? "未命名玩法" : draft.title, en: draft.title.isEmpty ? "Untitled game" : L18English.of(draft.title)))
        case .cover:
            coverSheet
        case .choice(let kind):
            choiceSheet(kind)
        case .tool(let key):
            toolAction(key)
        case .voice:
            voiceSheet
        case .preview:
            EditorPreview(draft: draft, play: $preview, close: { overlay = nil }, report: report)
        }
    }

    /// Prototype game sheet (r2 skin): Close leading, the 28 pt 选择玩法 title, four capsule tabs, one row per game
    /// (group-tinted 44 pt tile, 17 pt title, 13 pt secondary line, radio trailing, hairline between rows) and 完成
    /// docked at the bottom. 预览 sits trailing in the header once a game is picked.
    private var gameSheet: some View {
        let tabs = EditorGames.tabs
        let items = tabs[min(gameTab, tabs.count - 1)].items
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                CheinGlassClose { overlay = nil }
                Spacer(minLength: CheinSpace.side)
                if let game = EditorGames.find(gamePick) {
                    Button {
                        // Prototype gprev: close the picker, then the preview rises at 点位任务 0.32 s later.
                        overlay = nil
                        let key = game.key
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 320_000_000)
                            openPreview(game: key, start: "challenge")
                        }
                    } label: {
                        L18Label(copy: CheinCopy(zh: "预览", en: "Preview"), style: .body, weight: .medium, color: CheinColor.accent)
                            .padding(.horizontal, CheinRadius.xs)
                            .frame(minHeight: CheinHit.minimum)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L18PressStyle())
                }
            }
            .padding(.horizontal, CheinRadius.s - 2)
            .padding(.top, CheinRadius.xs)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    L18Label(copy: CheinCopy(zh: "选择玩法", en: "Choose a game mode"), style: .title1, weight: .bold)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, CheinSpace.side + 4)
                        .padding(.top, 2)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CheinRadius.xs) {
                            ForEach(tabs.indices, id: \.self) { index in
                                gameTabChip(tabs[index].title, on: gameTab == index) {
                                    guard gameTab != index else { return }
                                    picks += 1
                                    withAnimation(CheinMotion.glass) { gameTab = index }
                                }
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                    }
                    .padding(.top, CheinSpace.side + 2)
                    .padding(.bottom, CheinSpace.side + 2)
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, game in
                        if index > 0 {
                            Rectangle()
                                .fill(CheinColor.separator)
                                .frame(height: 0.5)
                                .padding(.horizontal, CheinSpace.side + 4)
                                .accessibilityHidden(true)
                        }
                        gameSheetRow(game)
                    }
                }
                .padding(.bottom, CheinSpace.side)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CheinButton(L18Copy.done.text(lang), action: commitGame)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                .padding(.bottom, CheinRadius.xs)
                .cheinBottomFade(overlapping: CheinRadius.xs)
        }
        .l18Sheet()
    }

    /// r2 game-sheet tab (12-20 reference): 44 pt capsule (the touch minimum), 15 pt bold label, 18 pt sides; cream when chosen.
    private func gameTabChip(_ title: CheinCopy, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .bold))
                .foregroundStyle(on ? CheinColor.primaryText : CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side + 2)
                .frame(minHeight: CheinHit.minimum)
                .background(on ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(L18PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func gameSheetRow(_ game: EditorGame) -> some View {
        let on = gamePick == game.key
        return Button {
            if let reason = game.reason {
                report(reason)
                return
            }
            picks += 1
            withAnimation(CheinMotion.glass) { gamePick = game.key }
        } label: {
            HStack(spacing: CheinRadius.s + 2) {
                Image(systemName: game.symbol)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(game.tint)
                    .frame(width: CheinHit.minimum - 4, height: CheinHit.minimum - 4)
                    .background(game.tint.opacity(0.16), in: CheinRadius.continuous(CheinRadius.xs))
                VStack(alignment: .leading, spacing: 3) {
                    L18Label(copy: game.title, style: .body, weight: .semibold)
                    L18Label(copy: game.reason ?? game.sub, style: .footnote, color: CheinColor.textSecondary)
                }
                Spacer(minLength: CheinRadius.s)
                ZStack {
                    Circle()
                        .strokeBorder(on ? Color.clear : CheinColor.textTertiary, lineWidth: 1.5)
                        .background(Circle().fill(on ? CheinColor.primaryFill : Color.clear))
                    if on {
                        Image(systemName: "checkmark")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                    }
                }
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, CheinSpace.side + 4)
            .frame(minHeight: CheinSpace.rowHeight + 6)
            .opacity(game.reason == nil ? 1 : 0.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pickerSheet<Content: View>(_ header: L18SheetHeader, @ViewBuilder content: () -> Content) -> some View {
        let rows = content().padding(.bottom, CheinSpace.titleToContent)
        return VStack(spacing: CheinRadius.xs) {
            header.fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .vertical) {
                rows.fixedSize(horizontal: false, vertical: true)
                ScrollView { rows }
            }
        }
    }

    private var toolSheet: some View {
        pickerSheet(L18SheetHeader(title: CheinCopy(zh: "互动工具", en: "Interactive tools"), complete: true, missing: L18Copy.gotIt, onClose: { overlay = nil }, onConfirm: { overlay = nil })) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                L18Flow(spacing: CheinRadius.xs) {
                    ForEach(liveBuild ? EditorGames.tools.filter { $0.key == "voice" } : EditorGames.tools) { tool in
                        let on = draft.tools.contains(tool.key)
                        Button { toggleTool(tool) } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tool.symbol)
                                L18Label(copy: tool.title, style: .body, color: on ? CheinColor.success : CheinColor.textPrimary)
                                if on { Image(systemName: "checkmark").foregroundStyle(CheinColor.success) }
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(on ? CheinColor.success.opacity(0.16) : CheinColor.secondaryFill, in: Capsule())
                            .overlay(Capsule().strokeBorder(on ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1))
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L18Label(copy: draft.game.isEmpty ? CheinCopy(zh: "请先选择主玩法", en: "Choose a main game mode first") : CheinCopy(zh: "已添加的打勾，再点一次移除", en: "Added items are checked; tap again to remove"), style: .footnote, color: CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
            }
        }
    }

    private var catSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "选择玩法类别", en: "Choose a game category"), complete: true, missing: L18Copy.gotIt, onClose: { overlay = nil }, onConfirm: {
                    draft.cats = catPick
                    if !draft.cats.isEmpty { errors["cats"] = nil }
                    touch()
                    overlay = nil
                })
                L18Label(copy: CheinCopy(zh: "可多选 · 已选 \(catPick.count) 个", en: "Multi-select · Selected \(catPick.count)"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                    .frame(maxWidth: .infinity)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: CheinSpace.cardGap), count: 3), spacing: CheinSpace.cardGap) {
                    ForEach(catChoices, id: \.key) { cat in
                        let on = catPick.contains(cat.key)
                        Button {
                            withAnimation(CheinMotion.glass) {
                                if on { catPick.removeAll { $0 == cat.key } } else { catPick.append(cat.key) }
                            }
                        } label: {
                            VStack(spacing: 6) {
                                CheinPicture(EditorPictures.cat(cat.icon ?? cat.key), mode: .fit).frame(width: 38, height: 38)
                                L18Label(copy: cat.title, style: .caption, align: .center)
                            }
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.vertical, CheinRadius.xs)
                            .background(cat.ink.opacity(0.14), in: CheinRadius.continuous(CheinRadius.m))
                            .overlay {
                                if on { CheinRadius.continuous(CheinRadius.m).strokeBorder(cat.ink, lineWidth: 2) }
                            }
                            .overlay(alignment: .topTrailing) {
                                if on {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .frame(width: CheinRadius.m, height: CheinRadius.m)
                                        .background(cat.ink, in: Circle())
                                        .padding(CheinRadius.xs)
                                }
                            }
                        }
                        .buttonStyle(L18PressStyle(scale: 0.95))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if liveBuild, catChoices.isEmpty, catsRead == "loading" {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                } else if liveBuild, catChoices.isEmpty, catsRead == "empty" {
                    L18Label(copy: CheinCopy(zh: "暂无类别", en: "No categories"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                } else if liveBuild, catChoices.isEmpty {
                    L18Label(copy: CheinCopy(zh: "加载失败", en: "Couldn’t load"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                        .frame(maxWidth: .infinity)
                    Button { Task { @MainActor in await loadCategories() } } label: {
                        L18Label(copy: L18Copy.retry, style: .footnote, weight: .semibold, color: CheinColor.accent, align: .center)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(L18PressStyle())
                }
            }
        }
        .l18Sheet()
    }

    /// Live: the server's categories (none offered when they did not load); the review host: the page's own list.
    private var catChoices: [EditorCat] { liveBuild ? serverCats : EditorGames.cats }

    /// Live: `l18Options(.templateCategories)` (`/api/category/list`, the stop games' type 4). Without it 完成 from a
    /// story still saves.
    private func loadCategories() async {
        guard let data = CheinData.resolve(L18PublishData.self) else { return }
        if serverCats.isEmpty { catsRead = "loading" }
        let answer: CheinLoad<[L18PublishOption]> = await data.l18Options(.templateCategories)
        switch answer {
        case .loaded(let rows):
            let cats = rows.filter { $0.id > 0 }.map { EditorGames.serverCat(id: $0.id, name: $0.name) }
            serverCats = cats
            EditorGames.serverCats = cats
            catsRead = cats.isEmpty ? "empty" : "loaded"
        case .empty:
            catsRead = serverCats.isEmpty ? "empty" : "loaded"
        case .failed, .loading:
            catsRead = serverCats.isEmpty ? "failed" : "loaded"
        }
    }

    /// Live: `l18TemplateDurations()`. Not loaded: no 时长 row, and a stored value goes back as it is.
    private func loadDurations() async {
        guard let data = CheinData.resolve(L18PublishData.self) else { return }
        let answer: CheinLoad<[Int]> = await data.l18TemplateDurations()
        if case .loaded(let rows) = answer {
            EditorGames.durations = rows
            durations = rows
        }
    }

    private var minutesCopy: CheinCopy {
        guard let minutes = draft.minutes else { return CheinCopy(zh: "未设置", en: "Not set") }
        return EditorGames.minutes(minutes)
    }

    private var addSheet: some View {
        let left = EditorGames.modules.filter { !draft.modules.contains($0.key) && !(liveBuild && $0.key == "voice") && !(draft.gameLocked && $0.key == "finish") }
        return pickerSheet(L18SheetHeader(title: CheinCopy(zh: "添加模块", en: "Add module"), complete: true, missing: L18Copy.gotIt, onClose: { overlay = nil }, onConfirm: { overlay = nil })) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                if left.isEmpty {
                    L18Label(copy: CheinCopy(zh: "全部模块已添加", en: "All modules added"), style: .footnote, color: CheinColor.textTertiary, align: .center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, CheinSpace.side)
                } else {
                    ForEach(left) { item in
                        Button { addModule(item.key) } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: item.symbol)
                                    .foregroundStyle(CheinColor.textPrimary)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(item.ink, in: CheinRadius.continuous(CheinRadius.s))
                                VStack(alignment: .leading, spacing: 2) {
                                    L18Label(copy: item.title, style: .body, weight: .medium)
                                    L18Label(copy: item.sub, style: .footnote, color: CheinColor.textTertiary)
                                }
                                Spacer(minLength: CheinSpace.side)
                                Image(systemName: "plus").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinSpace.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(L18PressStyle())
                    }
                }
            }
        }
    }

    private var coverSheet: some View {
        L18ActionList(
            title: CheinCopy(zh: "玩法封面", en: "Gameplay cover"),
            items: liveBuild ? [
                // Live: the system photo picker; no sample picture is offered.
                L18MenuItem(id: "album", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos"))
            ] : [
                L18MenuItem(id: "camera", title: CheinCopy(zh: "拍照", en: "Take photo")),
                L18MenuItem(id: "album", title: CheinCopy(zh: "从相册选择", en: "Choose from Photos")),
                L18MenuItem(id: "sample", title: CheinCopy(zh: "使用示例封面", en: "Use sample cover"))
            ],
            onPick: { item in
                if liveBuild {
                    overlay = nil
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 320_000_000)
                        pickPhoto(.cover)
                    }
                    return
                }
                // Prototype coverset: 拍照 → game-photo-moment, 从相册选择 → game-detail-observation, 示例 → game-street-puzzle.
                let name: String
                switch item.id {
                case "camera": name = "game-photo-moment"
                case "album": name = "game-detail-observation"
                default: name = "game-street-puzzle"
                }
                draft.cover = EditorPictures.cover(name)
                touch()
                overlay = nil
                report(CheinCopy(zh: "封面已上传", en: "Cover uploaded"))
            },
            onCancel: { overlay = nil }
        )
        .l18Sheet(full: false)
    }

    private func choiceSheet(_ kind: String) -> some View {
        let spec = EditorGames.choice(kind, draft: draft)
        return pickerSheet(L18SheetHeader(title: spec.title, onClose: { overlay = nil })) {
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                ForEach(spec.options) { option in
                    Button {
                        picks += 1
                        applyChoice(kind, option.key)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                L18Label(copy: option.title, style: .body, weight: .medium)
                                if let sub = option.sub { L18Label(copy: sub, style: .footnote, color: CheinColor.textTertiary) }
                            }
                            Spacer(minLength: CheinSpace.side)
                            if spec.value == option.key {
                                Image(systemName: "checkmark")
                                    .font(.chein(.body, weight: .bold))
                                    .accessibilityLabel(Text(""))
                                    .accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, CheinSpace.side)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(spec.value == option.key ? .isSelected : [])
                    .buttonStyle(L18PressStyle())
                    .foregroundStyle(CheinColor.textPrimary)
                }
            }
        }
    }

    private func toolAction(_ key: String) -> some View {
        let tool = EditorGames.tool(key)
        return L18ActionList(
            title: CheinCopy(zh: "\(tool?.title.zh ?? key) · \(tool?.sub.zh ?? "")", en: "\(tool?.title.en ?? key) · \(tool?.sub.en ?? "")"),
            items: [
                L18MenuItem(id: "edit", title: CheinCopy(zh: "编辑\(tool?.title.zh ?? "")", en: "Edit \(tool?.title.en ?? "")")),
                L18MenuItem(id: "remove", title: CheinCopy(zh: "移除这个工具", en: "Remove this tool"), destructive: true)
            ],
            onPick: { item in
                overlay = nil
                if item.id == "remove" {
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.tools.removeAll { $0 == key } }
                    touch()
                    report(CheinCopy(zh: "已移除", en: "Removed"))
                } else {
                    report(CheinCopy(zh: "已打开\(tool?.title.zh ?? "")设置", en: "Opened \(tool?.title.en ?? "") settings"))
                }
            },
            onCancel: { overlay = nil }
        )
        .l18Sheet(full: false)
    }

    private var voiceSheet: some View {
        // Prototype SHEETS.mod('voice'): ✕ · title · ✓; once the module is gone the ✓ gives way to a blank slot.
        let present = draft.modules.contains("voice")
        let confirm: (() -> Void)? = present ? { overlay = nil } : nil
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18SheetHeader(title: CheinCopy(zh: "语音讲解", en: "Audio narration"), onClose: { overlay = nil }, onConfirm: confirm)
                if present {
                    L18Label(copy: CheinCopy(zh: "上传一段音频导览", en: "Upload an audio guide"), style: .footnote, color: CheinColor.textTertiary)
                        .padding(.horizontal, CheinSpace.side + 2)
                }
                if !present {
                    VStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: "tray")
                            .font(.chein(.title2))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        L18Label(copy: CheinCopy(zh: "这个模块已移除", en: "This module has been removed"), style: .body, weight: .semibold, align: .center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, CheinSpace.sectionTop)
                } else if draft.voice.isEmpty {
                    Button {
                        draft.voice = "老城讲解.mp3"
                        errors["voice"] = nil
                        touch()
                        report(CheinCopy(zh: "已上传音频", en: "Audio uploaded"))
                    } label: { addLabel(CheinCopy(zh: "上传音频文件", en: "Upload audio file")) }
                    .buttonStyle(L18PressStyle())
                    .padding(.horizontal, CheinSpace.side)
                } else {
                    HStack(spacing: CheinSpace.cardGap) {
                        Button { report(CheinCopy(zh: "正在试听 · 老城讲解.mp3", en: "Previewing · Old Town Tour.mp3")) } label: {
                            HStack(spacing: CheinSpace.cardGap) {
                                Image(systemName: "play.fill")
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                                VStack(alignment: .leading, spacing: 2) {
                                    L18Label(copy: CheinCopy(zh: draft.voice, en: L18English.of(draft.voice)), style: .body, weight: .semibold)
                                    L18Label(copy: CheinCopy(zh: "02:36 · 点按试听", en: "02:36 · tap to preview"), style: .footnote, color: CheinColor.textTertiary)
                                }
                            }
                        }
                        .buttonStyle(L18PressStyle())
                        Spacer(minLength: CheinSpace.side)
                        Button {
                            draft.voice = "老城讲解.mp3"
                            touch()
                            report(CheinCopy(zh: "已上传音频", en: "Audio uploaded"))
                        } label: {
                            L18Label(copy: CheinCopy(zh: "更换", en: "Change"), style: .footnote, weight: .semibold)
                                .padding(.horizontal, CheinSpace.cardGap)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.secondaryFill, in: Capsule())
                        }
                        .buttonStyle(L18PressStyle())
                    }
                    .padding(.horizontal, CheinSpace.side)
                }
                if let message = errors["voice"] { L18ErrorLine(copy: zh(message)).padding(.horizontal, CheinSpace.side) }
            }
        }
        .l18Sheet()
    }

    private func sectionHead(_ title: CheinCopy, required: Bool = false, remove: String? = nil) -> some View {
        // Prototype r2 `.tb-te .topic-template-pt-sec`: 13 pt regular secondary label over the card, the inline action
        // (移除) as 15 pt accent text on the same baseline.
        HStack(alignment: .firstTextBaseline) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                L18Label(copy: title, style: .footnote, color: CheinColor.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                if required {
                    Text("*").font(.chein(.footnote)).foregroundStyle(CheinColor.destructive).accessibilityHidden(true)
                }
            }
            Spacer(minLength: CheinSpace.side)
            if let remove {
                Button { confirmRemove(remove) } label: {
                    L18Label(copy: CheinCopy(zh: "移除", en: "Remove"), style: .subhead, weight: .medium, color: CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L18PressStyle())
                .accessibilityLabel(Text(CheinCopy(zh: remove == "finish" ? "移除玩法模块" : "移除\(EditorGames.module(remove)?.title.zh ?? "")", en: remove == "finish" ? "Remove the game module" : "Remove \(EditorGames.module(remove)?.title.en ?? "")").text(lang)))
            }
        }
        .padding(.horizontal, CheinSpace.side * 2)
        .padding(.top, CheinSpace.sectionTop - 2)
        .padding(.bottom, remove == nil ? CheinRadius.xs : 0)
    }

    private func choiceRow(_ title: CheinCopy, value: CheinCopy, go: @escaping () -> Void) -> some View {
        Button(action: go) {
            HStack {
                L18Label(copy: title, style: .body)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: value, style: .subhead, color: CheinColor.textSecondary)
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .frame(minHeight: CheinSpace.rowHeight)
        }
        .buttonStyle(L18PressStyle())
    }

    /// The same row with nothing to choose: no chevron, not a button.
    private func valueRow(_ title: CheinCopy, value: CheinCopy) -> some View {
        HStack {
            L18Label(copy: title, style: .body)
            Spacer(minLength: CheinSpace.side)
            L18Label(copy: value, style: .subhead, color: CheinColor.textSecondary)
        }
        .frame(minHeight: CheinSpace.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private func addLabel(_ title: CheinCopy) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "plus")
            L18Label(copy: title, style: .footnote, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
        .overlay(CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    // MARK: long-press drag (prototype dnd.js): hold 0.35 s to lift (medium tap), drag to reorder, drop on the bin to delete

    /// Where siblings slide while a card is lifted: every card the lifted one passed moves by its height plus the gap.
    private func shift(group: String, index: Int, keys: [String]) -> CGFloat {
        guard let lift, lift.group == group, keys.indices.contains(index), lift.key != keys[index], !lift.hot else { return 0 }
        let step = (sizes[lift.key]?.height ?? CheinSpace.rowHeight) + CheinSpace.cardGap
        if lift.from < lift.to, index > lift.from, index <= lift.to { return -step }
        if lift.from > lift.to, index < lift.from, index >= lift.to { return step }
        return 0
    }

    /// Prototype landing rule: count the slot midpoints the lifted card's midpoint has passed.
    private func target(keys: [String], from: Int, dy: CGFloat) -> Int {
        guard keys.indices.contains(from) else { return from }
        var tops: [CGFloat] = []
        var y: CGFloat = 0
        for key in keys {
            tops.append(y)
            y += (sizes[key]?.height ?? CheinSpace.rowHeight) + CheinSpace.cardGap
        }
        let mid = tops[from] + (sizes[keys[from]]?.height ?? CheinSpace.rowHeight) / 2 + dy
        var to = from
        for index in keys.indices {
            let center = tops[index] + (sizes[keys[index]]?.height ?? CheinSpace.rowHeight) / 2
            if index < from, mid < center { to = min(to, index) }
            if index > from, mid > center { to = max(to, index) }
        }
        return to
    }

    /// Story pictures sit in a four-column grid, so they land by column and row.
    private func gridTarget(key: String, from: Int, count: Int, dx: CGFloat, dy: CGFloat) -> Int {
        let cell = sizes[key] ?? CGSize(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
        let col = Int((dx / max(cell.width + CheinRadius.xs, 1)).rounded())
        let row = Int((dy / max(cell.height + CheinRadius.xs, 1)).rounded())
        return min(max(from + row * 4 + col, 0), max(count - 1, 0))
    }

    private func liftState(group: String, key: String, index: Int, keys: [String], grid: Bool, drag: DragGesture.Value?) -> L18TplLift {
        var next = L18TplLift(group: group, key: key, from: index, to: index)
        if let current = lift, current.key == key { next = current }
        guard let drag else { return next }
        next.dx = grid ? drag.translation.width : drag.translation.width * 0.15
        next.dy = drag.translation.height
        next.hot = screenBottom > 0 && drag.location.y > screenBottom - L18TplLift.band
        if next.hot {
            next.to = next.from
        } else if grid {
            next.to = gridTarget(key: key, from: next.from, count: keys.count, dx: drag.translation.width, dy: drag.translation.height)
        } else {
            next.to = target(keys: keys, from: next.from, dy: next.dy)
        }
        return next
    }

    private func liftGesture(group: String, key: String, index: Int, keys: @escaping () -> [String], grid: Bool = false) -> some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($holding) { value, state, _ in
                if case .second(true, _) = value { state = true }
            }
            .onChanged { value in
                guard !busy, case .second(true, let drag) = value else { return }
                if lift?.key != key {
                    focus = nil
                    liftTick += 1
                }
                lift = liftState(group: group, key: key, index: index, keys: keys(), grid: grid, drag: drag)
            }
            .onEnded { value in
                guard !busy, case .second(true, let drag) = value else { return }
                let done = liftState(group: group, key: key, index: index, keys: keys(), grid: grid, drag: drag)
                withAnimation(reduceMotion ? nil : CheinMotion.pop) {
                    lift = nil
                    drop(done)
                }
            }
    }

    private func drop(_ done: L18TplLift) {
        if done.hot {
            deleteSlot(done)
            return
        }
        guard done.to != done.from else { return }
        switch done.group {
        case "rules":
            guard draft.rules.indices.contains(done.from), draft.rules.indices.contains(done.to) else { return }
            let item = draft.rules.remove(at: done.from)
            draft.rules.insert(item, at: done.to)
        case "beats":
            guard draft.beats.indices.contains(done.from), draft.beats.indices.contains(done.to) else { return }
            let item = draft.beats.remove(at: done.from)
            draft.beats.insert(item, at: done.to)
        default:
            guard let beat = beatIndex(forImageGroup: done.group) else { return }
            var images = draft.beats[beat].images
            guard images.indices.contains(done.from), images.indices.contains(done.to) else { return }
            let item = images.remove(at: done.from)
            images.insert(item, at: done.to)
            draft.beats[beat].images = images
        }
        dirty = true
        picks += 1
    }

    /// Dropping on the bin deletes at once and offers the 4 s undo pill; lists keep at least one row.
    private func deleteSlot(_ done: L18TplLift) {
        switch done.group {
        case "rules":
            guard draft.rules.count > 1 else {
                report(CheinCopy(zh: "至少保留一项", en: "Keep at least one"))
                return
            }
            guard draft.rules.indices.contains(done.from) else { return }
            let snap = draft.rules
            draft.rules.remove(at: done.from)
            errors["rules"] = nil
            offerUndo(rules: snap)
        case "beats":
            guard draft.beats.count > 1 else {
                report(CheinCopy(zh: "至少保留一项", en: "Keep at least one"))
                return
            }
            guard draft.beats.indices.contains(done.from) else { return }
            let snap = draft.beats
            draft.beats.remove(at: done.from)
            offerUndo(beats: snap)
        default:
            guard let beat = beatIndex(forImageGroup: done.group), draft.beats[beat].images.indices.contains(done.from) else { return }
            let snap = EditorImageSnap(beatID: draft.beats[beat].id, images: draft.beats[beat].images)
            draft.beats[beat].images.remove(at: done.from)
            offerUndo(images: snap)
        }
        dirty = true
    }

    private func beatIndex(forImageGroup group: String) -> Int? {
        guard group.hasPrefix("img-") else { return nil }
        let id = String(group.dropFirst(4))
        return draft.beats.firstIndex { $0.id.uuidString == id }
    }

    /// Prototype bin: a frosted 86 pt slab that springs up from the bottom on lift and turns red under the finger.
    private var trash: some View {
        let hot = lift?.hot == true
        return VStack(spacing: 4) {
            Image(systemName: "trash")
                .font(.chein(.title2))
                .scaleEffect(hot ? 1.25 : 1)
                .rotationEffect(.degrees(hot ? -8 : 0))
            L18Label(copy: CheinCopy(zh: "拖到这里删除", en: "Drag here to delete"), style: .footnote, weight: .semibold, color: hot ? CheinColor.textPrimary : CheinColor.textSecondary, align: .center)
        }
        .foregroundStyle(hot ? CheinColor.textPrimary : CheinColor.textSecondary)
        .frame(maxWidth: .infinity, minHeight: L18TplLift.binHeight)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                (hot ? CheinColor.destructive.opacity(0.85) : CheinColor.surface.opacity(0.62))
            }
        }
        .clipShape(CheinRadius.continuous(CheinRadius.l))
        .overlay(CheinRadius.continuous(CheinRadius.l).strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
        .padding(.horizontal, CheinRadius.s)
        .padding(.bottom, CheinRadius.s + 2)
        .offset(y: lift == nil ? L18TplLift.binHeight * 1.3 + CheinSpace.side : 0)
        .opacity(lift == nil ? 0 : 1)
        .animation(reduceMotion ? nil : CheinMotion.pop, value: lift == nil)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: hot)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var hasUndo: Bool { undoBeats != nil || undoRules != nil || undoImages != nil }

    private var undoChrome: some View {
        VStack(spacing: CheinSpace.cardGap) {
            if hasUndo {
                HStack(spacing: CheinSpace.cardGap - 2) {
                    L18Label(copy: CheinCopy(zh: "已删除", en: "Deleted"), style: .footnote, weight: .medium)
                    Button(action: undoDelete) {
                        L18Label(copy: CheinCopy(zh: "撤销", en: "Undo"), style: .footnote, weight: .semibold)
                            .padding(.horizontal, CheinSpace.cardGap - 2)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(L18PressStyle())
                    .accessibilityLabel(Text(CheinCopy(zh: "撤销删除", en: "Undo delete").text(lang)))
                }
                .padding(.leading, CheinSpace.side + 2)
                .padding(.trailing, CheinRadius.xs)
                .padding(.vertical, 2)
                .background(.ultraThinMaterial, in: Capsule())
                .background(CheinColor.surface.opacity(0.9), in: Capsule())
                .overlay(Capsule().strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 0.5))
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityElement(children: .contain)
            }
            if let toast {
                L18Toast(copy: toast)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .padding(.bottom, CheinSpace.sectionTop - 2)
        .animation(reduceMotion ? nil : CheinMotion.pop, value: hasUndo)
        .animation(CheinMotion.glass, value: toast)
    }

    private func text(_ keyPath: WritableKeyPath<EditorDraft, String>, limit: Int = 0, digits: Bool = false, newlines: Bool = true, clear: String? = nil) -> Binding<String> {
        Binding(
            get: { draft[keyPath: keyPath] },
            set: { new in
                var value = newlines ? new : new.replacingOccurrences(of: "\n", with: "")
                if digits { value = value.filter(\.isNumber) }
                if limit > 0 { value = String(value.prefix(limit)) }
                draft[keyPath: keyPath] = value
                if let clear { errors[clear] = nil }
                dirty = true
            }
        )
    }

    private func flag(_ keyPath: WritableKeyPath<EditorDraft, Bool>, clear: String? = nil) -> Binding<Bool> {
        Binding(get: { draft[keyPath: keyPath] }, set: {
            draft[keyPath: keyPath] = $0
            if let clear { errors[clear] = nil }
            dirty = true
        })
    }

    private func int(_ keyPath: WritableKeyPath<EditorDraft, Int>) -> Binding<Int> {
        Binding(get: { draft[keyPath: keyPath] }, set: { draft[keyPath: keyPath] = $0; dirty = true })
    }

    private func ruleText(_ index: Int) -> Binding<String> {
        Binding(get: { draft.rules[index].text }, set: {
            draft.rules[index].text = String($0.prefix(60))
            errors["rules"] = nil
            dirty = true
        })
    }

    private func beatText(_ index: Int) -> Binding<String> {
        Binding(get: { draft.beats[index].text }, set: { draft.beats[index].text = $0; errors["story"] = nil; dirty = true })
    }

    private func beatTag(_ index: Int) -> Binding<String> {
        Binding(get: { draft.beats[index].tag }, set: { draft.beats[index].tag = $0; dirty = true })
    }

    private func touch() { dirty = true }

    private func performRuleDelete(_ id: UUID) {
        guard let index = draft.rules.firstIndex(where: { $0.id == id }) else { return }
        guard draft.rules.count > 1 else {
            report(CheinCopy(zh: "至少保留一项", en: "Keep at least one"))
            return
        }
        let snap = draft.rules
        withAnimation(CheinMotion.pop) { _ = draft.rules.remove(at: index) }
        dirty = true
        offerUndo(rules: snap)
    }

    private func performBeatDelete(_ id: UUID) {
        guard let index = draft.beats.firstIndex(where: { $0.id == id }) else { return }
        guard draft.beats.count > 1 else {
            report(CheinCopy(zh: "至少保留一项", en: "Keep at least one"))
            return
        }
        let snap = draft.beats
        withAnimation(CheinMotion.pop) { _ = draft.beats.remove(at: index) }
        dirty = true
        offerUndo(beats: snap)
    }

    private func offerUndo(beats: [EditorBeat]? = nil, rules: [EditorRule]? = nil, images: EditorImageSnap? = nil) {
        undoBeats = beats
        undoRules = rules
        undoImages = images
        undoToken += 1
    }

    private func undoDelete() {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            if let beats = undoBeats { draft.beats = beats }
            if let rules = undoRules { draft.rules = rules }
            if let snap = undoImages, let index = draft.beats.firstIndex(where: { $0.id == snap.beatID }) {
                draft.beats[index].images = snap.images
            }
        }
        undoBeats = nil
        undoRules = nil
        undoImages = nil
        undoToken += 1
        dirty = true
        report(CheinCopy(zh: "已撤销", en: "Undone"))
    }

    private func expireUndo() async {
        let token = undoToken
        guard token > 0 else { return }
        // Undo window is 4 s everywhere (OPEN.md; CheinUndo.window).
        try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
        guard !Task.isCancelled, token == undoToken else { return }
        undoBeats = nil
        undoRules = nil
        undoImages = nil
    }

    private func addBeatImage(_ index: Int) {
        guard draft.beats[index].images.count < 6 else {
            report(CheinCopy(zh: "每个节点最多6张", en: "Up to 6 per stop"))
            return
        }
        if liveBuild {
            pickPhoto(.beat(draft.beats[index].id))
            return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            draft.beats[index].images.append(EditorPictures.beat(draft.beats[index].images.count))
        }
        dirty = true
        report(CheinCopy(zh: "已添加图片", en: "Image added"))
    }

    /// Prototype ruleadd: the new step springs in, scrolls into view if needed, and takes focus.
    private func addRule() {
        guard draft.rules.count < 10 else {
            report(CheinCopy(zh: "最多 10 步", en: "Up to 10 steps"))
            return
        }
        let rule = EditorRule()
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.rules.append(rule) }
        dirty = true
        reveal = rule.id.uuidString
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            focus = rule.id.uuidString
        }
    }

    private func addBeat() {
        let beat = EditorBeat()
        withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.beats.append(beat) }
        dirty = true
        reveal = beat.id.uuidString
    }

    /// Prototype gamedone: ✓ always closes; a new pick is applied with a toast, and the 玩法 module comes back if it was removed.
    private func commitGame() {
        if !gamePick.isEmpty, gamePick != draft.game {
            let name = EditorGames.find(gamePick)?.title
            draft.game = gamePick
            errors["finish"] = nil
            report(CheinCopy(zh: "已选择「\(name?.zh ?? "")」", en: "Selected “\(name?.en ?? "")”"))
        }
        if !draft.modules.contains("finish") {
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.modules.insert("finish", at: 0) }
        }
        dirty = true
        overlay = nil
    }

    private func toggleTool(_ tool: EditorGameTool) {
        if draft.game.isEmpty, tool.key != "voice", tool.key != "music" {
            report(CheinCopy(zh: "请先选择主玩法", en: "Choose a main game mode first"))
            return
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            if let index = draft.tools.firstIndex(of: tool.key) {
                draft.tools.remove(at: index)
                if tool.key == "voice" {
                    draft.modules.removeAll { $0 == "voice" }
                    draft.voice = ""
                }
            } else {
                draft.tools.append(tool.key)
                if tool.key == "voice", !draft.modules.contains("voice") { draft.modules.append("voice") }
            }
        }
        dirty = true
    }

    private func configureTool(_ tool: EditorGameTool) {
        if tool.key == "voice" {
            overlay = .voice
        } else {
            let added = draft.tools.contains(tool.key)
            let extra = added ? CheinCopy(zh: "当前配置：已添加", en: "Current setup: added") : CheinCopy(zh: "", en: "")
            ask = L18Ask(
                title: tool.title,
                message: CheinCopy(zh: tool.sub.zh + (added ? " 当前配置：已添加" : ""), en: tool.sub.en + (added ? " Current setup: added" : "")),
                confirm: CheinCopy(zh: "确定", en: "OK"),
                cancel: nil,
                danger: false,
                action: .openTool(tool.key)
            )
            _ = extra
        }
    }

    private func addModule(_ key: String) {
        guard !draft.modules.contains(key) else { return }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            draft.modules.append(key)
            if key == "reward" || key == "voice" { adv = true }
            if key == "voice", !draft.tools.contains("voice") { draft.tools.append("voice") }
        }
        dirty = true
        overlay = nil
        reveal = key == "voice" ? "voice" : key
        let name = EditorGames.module(key)?.title
        report(CheinCopy(zh: "已添加「\(name?.zh ?? "")」", en: "Added “\(name?.en ?? "")”"))
    }

    private func confirmRemove(_ key: String) {
        let name = EditorGames.module(key)?.title ?? CheinCopy(zh: "玩法", en: "Games")
        ask = L18Ask(
            title: CheinCopy(zh: key == "finish" ? "移除玩法？" : "移除\(name.zh)？", en: key == "finish" ? "Remove gameplay?" : "Remove \(name.en)?"),
            message: CheinCopy(zh: key == "finish" ? "已选的玩法和它的设置会一起清空。" : "「\(name.zh)」里已填的内容会一起清空。", en: key == "finish" ? "The selected game mode and its settings will be cleared together." : "What you entered in “\(name.en)” will be cleared."),
            confirm: CheinCopy(zh: "移除", en: "Remove"),
            cancel: L18Copy.cancel,
            danger: true,
            action: .remove(key)
        )
    }

    private func applyChoice(_ kind: String, _ key: String) {
        switch kind {
        case "present": draft.present = key
        case "join":
            draft.join = key
            // Hints are kept only on a location node; from a story with live data their section goes with it.
            if liveBuild, key != "gps" { draft.hint = false }
        case "roll": draft.roll = key
        case "tries": draft.tries = Int(key) ?? 0
        case "reveal": draft.reveal = key
        case "coupon":
            draft.coupon = key
            errors["reward"] = nil
            report(CheinCopy(zh: "已选择优惠券", en: "Coupon selected"))
        case "medalStyle": draft.medalStyle = key
        case "minutes": if let minutes = Int(key) { draft.minutes = minutes }
        default: break
        }
        dirty = true
        overlay = nil
    }

    private func openPreview(game: String, start: String) {
        preview = PreviewPlay(game: game.isEmpty ? draft.game : game, start: start, draft: draft)
        overlay = .preview
    }

    private func back() {
        if locked {
            ask = L18Ask(title: live == "unknown" ? CheinCopy(zh: "保存未确认，确定离开？", en: "Save not confirmed. Leave?") : CheinCopy(zh: "正在保存，确定离开？", en: "Still saving. Leave?"), message: CheinCopy(zh: "已发出的保存不会撤回。", en: "A save already sent is not withdrawn."), confirm: CheinCopy(zh: "离开", en: "Leave"), cancel: L18Copy.keepEditing, danger: true, action: .leave)
        } else if guardedBack, dirty { confirmDiscard() }
        else { leave() }
    }

    /// Prototype `P.nav.pop()` (ACTS.back with nothing unsaved, ACTS.discard). Leaving never toasts.
    private func leave() {
        pendingDraft = nil
        EditorPicked.clear()
        CheinData.resolve(L18PublishData.self)?.l18EndTemplateVisit(visit)
        opened = CheinLink.to("back")
        l18Leave(popAction, dismiss)
    }

    private func confirmDiscard(cancel: CheinCopy = L18Copy.keepEditing) {
        ask = L18Ask(
            title: CheinCopy(zh: "放弃未保存的玩法？", en: "Discard unsaved game?"),
            message: CheinCopy(zh: "本次修改尚未保存为草稿。", en: "These changes haven't been saved as a draft."),
            confirm: L18Copy.giveUp,
            cancel: cancel,
            danger: true,
            action: .discard
        )
    }

    private func saveDraft() {
        // A published own template (or one in review) is never saved as a draft: it would go offline.
        guard !locked, editID == nil || ownIsDraft else { return }
        let found = validate(draft: true)
        errors = found
        if found["title"] != nil {
            ask = L18Ask(title: CheinCopy(zh: "先给玩法起个名字", en: "Name the game first"), message: CheinCopy(zh: "保存草稿至少需要玩法标题。", en: "Saving a draft requires at least a game title."), confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .goError)
            return
        }
        if CheinData.resolve(L18PublishData.self) != nil {
            // From a story the draft is the story's template (status 0, not synced); 完成 then hands it back.
            savedOnly = true
            write(fromStory ? .story : .draft)
            return
        }
        pendingDraft = draft
        saveToken += 1
    }

    private func publish() {
        guard !locked else { return }
        guard CheinAgeGate.enter(.studioPublishing) else { return } // AgePolicy: no-op for adults; shows the closed page
        let found = fromStory ? Self.issues(draft.wire, mode: .story) : validate(draft: false)
        errors = found
        let keys = EditorDraft.errorOrder.filter { found[$0] != nil }
        if !keys.isEmpty {
            let names = CheinCopy(
                zh: keys.map { EditorDraft.errorName($0).zh }.joined(separator: "、") + "。" + (found[keys[0]] ?? ""),
                en: keys.map { EditorDraft.errorName($0).en }.joined(separator: ", ") + ". " + EditorDraft.errorEnglish(found[keys[0]] ?? "")
            )
            ask = L18Ask(title: CheinCopy(zh: "还有 \(keys.count) 项没填好", en: cheinCount(keys.count, "item", "items") + (keys.count == 1 ? " still needs filling" : " still need filling")), message: names, confirm: L18Copy.fillIn, cancel: nil, danger: false, action: .goError)
            return
        }
        if CheinData.resolve(L18PublishData.self) != nil {
            savedOnly = false
            write(fromStory ? .story : .publish)
            return
        }
        flow = true
        live = "submitting"
        submitToken += 1
    }

    /// Live: one write through `l18SaveTemplate`, in its own task so leaving the page does not cut it.
    private func write(_ mode: L18TemplateSaveMode) {
        guard !writing, let data = CheinData.resolve(L18PublishData.self) else { return }
        outcome = nil
        writing = true
        // 发布 shows 正在提交审核; the sample's own wait (`finishSubmit`, needs `flow`) never runs here.
        if mode == .publish { live = "submitting" }
        let visit = visit
        let picked = draft
        Task { @MainActor in
            // A picture the user picked goes up first; if it can't, nothing is saved.
            guard let form = await uploadPictures(picked.wire, data: data) else {
                writing = false
                return
            }
            sent = form
            sentMode = mode
            let result = await data.l18SaveTemplate(form, as: mode, visit: visit)
            writing = false
            settle(result, mode: mode)
        }
    }

    /// Uploads every photo the user picked that has no URL yet (once per photo; a retry reuses the URL).
    /// A bundled sample picture is not the user's work and stays out. Nil when an upload failed.
    private func uploadPictures(_ form: L18TemplateDraft, data: L18PublishData) async -> L18TemplateDraft? {
        var form = form
        func remote(_ path: String) -> Bool { path.hasPrefix("https://") || path.hasPrefix("http://") }
        // An upload belongs to the account that made it: another account on this phone uploads the photo again.
        let owner: String = account ?? ""
        var refusal: String?
        func upload(_ path: String) async -> String?? {
            if path.isEmpty || remote(path) { return .some(path) }
            let key: String = owner + "|" + path
            if let done = uploadedPictures[key] { return .some(done) }
            guard EditorPicked.isPicked(path) else { return .some("") }
            guard let bytes = EditorPicked.data[path] else { return .none }
            switch await data.l18UploadImage(bytes, use: .templatePicture) {
            case .uploaded(let url):
                uploadedPictures[key] = url
                return .some(url)
            case .signedOut:
                signInResume = "normal"
                live = "signed-out"
                return .none
            case .failed(let message):
                refusal = message
                return .none
            case .unavailable, .locked:
                return .none
            }
        }
        func fail() -> L18TemplateDraft? {
            if live != "signed-out" {
                warnTick += 1
                // The server's sentence when it gave one (Chinese page), else the page's own line.
                let line: CheinCopy = CheinCopy(zh: "图片上传失败，请重试", en: "Image upload failed. Try again")
                if let refusal, !refusal.isEmpty {
                    outcome = .rejected(L18Reason.words(refusal, else: line))
                } else {
                    outcome = .uploadFailed
                }
                live = "failed"
            }
            return nil
        }
        guard let cover = await upload(form.cover) else { return fail() }
        form.cover = cover ?? ""
        guard let question = await upload(form.questionImage) else { return fail() }
        form.questionImage = question ?? ""
        guard let medal = await upload(form.medalImage) else { return fail() }
        form.medalImage = medal ?? ""
        for index in form.beats.indices {
            var images: [String] = []
            for path in form.beats[index].images {
                guard let url = await upload(path) else { return fail() }
                if let url, !url.isEmpty { images.append(url) }
            }
            form.beats[index].images = images
        }
        return form
    }

    /// Live, from a story: the form left on this device by this account (the app closed in the middle) comes back.
    private func restoreLocalCopy() {
        guard !restored else { return }
        restored = true
        guard storyLive, live == "normal", let account, let kept = EditorLocalCopy.load(account: account) else { return }
        draft = kept
        dirty = true
        gameOpened = true
    }

    private func clearLocalCopy() {
        if let account { EditorLocalCopy.clear(account: account) }
    }

    /// Live: opens the system photo picker for one picture slot.
    private func pickPhoto(_ target: EditorPhotoTarget) {
        guard !locked else { return }
        photoTarget = target
        photoPicking = true
    }

    /// The picked photo goes into its slot now and is uploaded when the template is saved.
    private func takePhoto(_ item: PhotosPickerItem) async {
        guard let target = photoTarget else { return }
        photoTarget = nil
        guard let bytes = try? await item.loadTransferable(type: Data.self), !bytes.isEmpty,
              let token = EditorPicked.add(bytes) else {
            warnTick += 1
            report(CheinCopy(zh: "图片读取失败", en: "Couldn't read the image"))
            return
        }
        switch target {
        case .cover: draft.cover = token
        case .question: draft.qImg = token
        case .medal:
            draft.medalImg = token
            errors["reward"] = nil
        case .beat(let id):
            guard let index = draft.beats.firstIndex(where: { $0.id == id }), draft.beats[index].images.count < 6 else { return }
            withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.beats[index].images.append(token) }
        }
        touch()
        picks += 1
    }

    /// 刷新: the original write again (the provider never sends a new one after an unknown outcome).
    private func refresh() {
        guard live == "unknown", let form = sent, let mode = sentMode else { return }
        guard !writing, let data = CheinData.resolve(L18PublishData.self) else { return }
        writing = true
        let visit = visit
        Task { @MainActor in
            let result = await data.l18SaveTemplate(form, as: mode, visit: visit)
            writing = false
            settle(result, mode: mode)
        }
    }

    private func retry() {
        outcome = nil
        live = "normal"
        if savedOnly { saveDraft() } else { publish() }
    }

    private func settle(_ result: L18TemplateSaveResult, mode: L18TemplateSaveMode) {
        switch result {
        case let .saved(id, title, cover, _, _, status):
            outcome = nil
            dirty = false
            clearLocalCopy()
            if mode == .story, !savedOnly, let templateCreated {
                // Called once, after the server confirmed the save; then the editor leaves.
                CheinData.resolve(L18PublishData.self)?.l18EndTemplateVisit(visit)
                templateCreated(L18CreatedTemplate(id: id, title: title, cover: cover.isEmpty ? nil : cover))
                leave()
                return
            }
            if mode == .story, !savedOnly {
                leave()
                return
            }
            if status == .review {
                live = "review"
                return
            }
            let now = Date()
            savedHour = Calendar.current.component(.hour, from: now)
            savedMinute = Calendar.current.component(.minute, from: now)
            live = "draft"
            report(CheinCopy(zh: "模板草稿已保存", en: "Template draft saved"))
        case .rejected(let message):
            warnTick += 1
            outcome = .rejected(L18Reason.words(message, else: CheinCopy(zh: "内容已保留，请重试", en: "Your changes are kept. Try again")))
            live = "failed"
        case .notSent:
            warnTick += 1
            outcome = .notSent
            live = "failed"
        case .unsupported(let keys):
            warnTick += 1
            outcome = .unsupported(Self.names(keys))
            live = "failed"
        case .unknown:
            warnTick += 1
            outcome = .unknown
            live = "unknown"
        case .signedOut:
            outcome = nil
            signInResume = "normal"
            live = "signed-out"
        }
    }

    /// The form's parts the template could not take, by their names on this page.
    static func names(_ keys: [String]) -> CheinCopy {
        let copies: [CheinCopy] = keys.map { key in
            if let game = EditorGames.find(key) { return game.title }
            if let tool = EditorGames.tool(key) { return tool.title }
            switch key {
            case "cover": return CheinCopy(zh: "封面", en: "Cover")
            case "categories": return EditorDraft.errorName("cats")
            case "coupon": return CheinCopy(zh: "优惠券", en: "Coupon")
            case "medalImage": return CheinCopy(zh: "勋章图片", en: "Badge image")
            case "story", "storyImages": return EditorDraft.errorName("story")
            case "voice": return EditorDraft.errorName("voice")
            case "questionImage": return CheinCopy(zh: "题干配图", en: "Question image")
            case "questionAudio": return CheinCopy(zh: "题干音频", en: "Question audio")
            case "hints", "hint3": return CheinCopy(zh: "提示", en: "Hints")
            case "tries": return CheinCopy(zh: "次数上限", en: "Usage limit")
            case "feedbackPass": return CheinCopy(zh: "成功反馈", en: "Success feedback")
            case "feedbackFail": return CheinCopy(zh: "失败反馈", en: "Failure feedback")
            case "players": return CheinCopy(zh: "人数", en: "Players")
            case "minutes": return CheinCopy(zh: "时长", en: "Duration")
            case "guess": return CheinCopy(zh: "正确数值", en: "Correct value")
            case "title", "description", "descriptionLength": return key == "title" ? EditorDraft.errorName("title") : EditorDraft.errorName("desc")
            default: return CheinCopy(zh: "其他设置", en: "Other settings")
            }
        }
        var zh: [String] = []
        var en: [String] = []
        for copy in copies where !zh.contains(copy.zh) {
            zh.append(copy.zh)
            en.append(copy.en)
        }
        return CheinCopy(zh: zh.joined(separator: "、"), en: en.joined(separator: ", "))
    }

    private func finishSave() async {
        let token = saveToken
        guard saving else { return }
        try? await Task.sleep(nanoseconds: 900_000_000)
        guard !Task.isCancelled, token == saveToken, saving else { return }
        defer { pendingDraft = nil }
        guard !busy, pendingDraft == draft else { return }
        if !CheinData.showsSample("template-editor") {
            // No provider behind this host: never report 草稿已保存 for a draft that was not sent.
            warnTick += 1
            outcome = .notSent
            live = "failed"
            return
        }
        let now = Date()
        let hour = Calendar.current.component(.hour, from: now)
        let minute = Calendar.current.component(.minute, from: now)
        savedHour = hour
        savedMinute = minute
        dirty = false
        live = "draft"
        report(CheinCopy(zh: "模板草稿已保存", en: "Template draft saved"))
    }

    private func finishSubmit() async {
        guard flow, live == "submitting" else { return }
        try? await Task.sleep(nanoseconds: 1_300_000_000)
        guard !Task.isCancelled, flow, live == "submitting" else { return }
        if CheinData.resolve(L18PublishData.self) != nil || !CheinData.showsSample("template-editor") {
            // Live: L18PublishData has no template publish write yet; never report 已提交审核 for a template
            // that was not sent. The form stays as filled.
            flow = false
            outcome = .notSent
            warnTick += 1
            live = "failed"
            return
        }
        flow = false
        dirty = false
        live = "review"
    }

    private func goError() {
        let first = EditorDraft.errorOrder.first { errors[$0] != nil }
        if first == "reward" || first == "voice" { adv = true }
        scrollTarget = first ?? "finish"
        if first == "title" {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 350_000_000)
                focus = "title"
            }
        }
    }

    private func validate(draft isDraft: Bool) -> [String: String] {
        Self.issues(draft.wire, mode: isDraft ? .draft : .publish)
    }

    /// The page's own check. 保存草稿: the title. From a story (`.story`): the title and a chosen game with its
    /// required fields, nothing else. 发布: everything.
    static func issues(_ draft: L18TemplateDraft, mode: L18TemplateSaveMode) -> [String: String] {
        var found: [String: String] = [:]
        if draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { found["title"] = "请填写玩法标题" }
        if mode == .story {
            if let game = gameIssue(draft) { found["finish"] = game }
            return found
        }
        if mode == .publish {
            if trimmed(draft.highlights).isEmpty { found["desc"] = "请填写玩法看点" }
            if draft.categories.isEmpty && draft.categoryIDs.isEmpty { found["cats"] = "请选择至少一个玩法类别" }
            if !draft.rules.contains(where: { !trimmed($0).isEmpty }) { found["rules"] = "请至少写一步玩法规则" }
            if let game = gameIssue(draft) { found["finish"] = game }
            if draft.modules.contains("reward") {
                if !draft.rewardCoupon && !draft.rewardMedal { found["reward"] = "请至少配置一种奖励" }
                else if draft.rewardCoupon && draft.coupon.isEmpty { found["reward"] = "请选择优惠券" }
                else if draft.rewardMedal && (draft.medalImage.isEmpty || trimmed(draft.medalName).isEmpty) { found["reward"] = "勋章需同时上传图片和名称" }
            }
            if draft.modules.contains("voice"), draft.voice.isEmpty { found["voice"] = "请上传音频文件" }
            if draft.modules.contains("story"), !draft.beats.contains(where: { !trimmed($0.text).isEmpty }) { found["story"] = "请至少写一个时间节点" }
        }
        return found
    }

    private static func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// A chosen game and the fields that game cannot do without.
    static func gameIssue(_ draft: L18TemplateDraft) -> String? {
        // A locked game part is sent back as the server has it.
        if draft.gameLocked { return nil }
        if !draft.modules.contains("finish") || draft.game.isEmpty { return "请添加「玩法」并选一个玩法，这是节点体验的核心" }
        if draft.game == "qaText", trimmed(draft.question).isEmpty || trimmed(draft.answer).isEmpty { return "请填写问题和正确答案" }
        if draft.game == "branch",
           draft.branch.filter({ (choice: L18TemplateBranchChoice) -> Bool in !trimmed(choice.label).isEmpty }).count < 2 { return "请至少写 2 个选择" }
        if draft.game == "qaPick" {
            if trimmed(draft.question).isEmpty { return "请填写问题" }
            if draft.options.filter({ !trimmed($0.text).isEmpty }).count < 2 { return "至少需要 2 个选项" }
            if !draft.options.contains(where: { $0.correct }) { return "请设置正确答案" }
        }
        return nil
    }

    private func askCard(_ box: L18Ask<EditorAsk>) -> some View {
        Group {
            L18DialogCard(title: box.title, message: box.message, confirm: box.confirm, cancel: box.cancel, danger: box.danger, onConfirm: {
                switch box.action {
                case .leave:
                    leave()
                case .discard:
                    // ACTS.discard: ED = freshED(); P.nav.pop()
                    clearLocalCopy()
                    draft = EditorDraft()
                    dirty = false
                    errors = [:]
                    leave()
                case .goError:
                    goError()
                case .remove(let key):
                    removeModule(key)
                case .deleteBeat(let id):
                    performBeatDelete(id)
                case .deleteRule(let id):
                    performRuleDelete(id)
                case .openTool(let key):
                    overlay = .tool(key)
                }
                ask = nil
            }, onCancel: { ask = nil })
        }
    }

    private func sheetKind(_ item: EditorOverlay) -> L18SheetKind {
        switch item {
        case .more, .cover, .tool: .menu
        case .tools, .add, .choice: .fittedHeader
        default: .sheet
        }
    }

    private func removeModule(_ key: String) {
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            draft.modules.removeAll { $0 == key }
            errors[key] = nil
            if key == "finish" { draft.game = "" }
            if key == "reward" { draft.rwCoupon = false; draft.rwMedal = false; draft.coupon = "" }
            if key == "voice" { draft.voice = ""; draft.tools.removeAll { $0 == "voice" } }
            if key == "story" { draft.beats = [EditorBeat()] }
        }
        dirty = true
        report(CheinCopy(zh: "移除成功", en: "Removed"))
    }

    /// Live entry gate: a signed-out viewer opening the editor directly gets the prototype's signed-out
    /// state (deferred sign-in), as `publish-template` does when it pushes the editor.
    /// Prototype bind: a fresh editor (no game yet) opens the game picker itself, once, 80 ms after it lands.
    private func openFreshPicker() async {
        guard !gameOpened, live == "normal", draft.game.isEmpty, overlay == nil else { return }
        gameOpened = true
        try? await Task.sleep(nanoseconds: 80_000_000)
        guard !Task.isCancelled, live == "normal", draft.game.isEmpty, overlay == nil else { return }
        gamePick = ""
        gameTab = 0
        overlay = .game
    }

    private func gameTabIndex(_ key: String) -> Int {
        EditorGames.tabs.firstIndex { tab in tab.items.contains { $0.key == key } } ?? 0
    }

    /// Live, editing one of the author's own templates: the server's template into the form. A failed read is the
    /// page's error state (重新加载 reads again); another account's template its no-access state.
    private func loadOwnTemplate(again: Bool = false) async {
        if adoptID != nil {
            await adoptTemplate(again: again)
            return
        }
        guard let editID, again || !ownLoaded, let data = CheinData.resolve(L18PublishData.self) else { return }
        guard data.l18SignedIn else {
            reloading = false
            signInResume = "load"
            live = "signed-out"
            return
        }
        live = "loading"
        let result: L18TemplateLoadResult = await data.l18LoadTemplate(id: editID, visit: visit)
        reloading = false
        switch result {
        case .loaded(let form, let isDraft):
            ownLoaded = true
            ownIsDraft = isDraft
            draft = EditorDraft(wire: form)
            dirty = false
            errors = [:]
            live = "normal"
        case .signedOut:
            signInResume = "load"
            live = "signed-out"
        case .notOwn:
            live = "load-access"
        case .failed:
            live = "error"
        }
    }

    /// Live, 应用 / 复制为新模板: the server copies the template into a draft of this account, and that draft opens like one
    /// of my own (every later save updates it). An answer not known yet is 采用还没确认: opening it again or 重新加载 goes on
    /// with the same adoption, never a second copy. Back from a pushed page, nothing is adopted again.
    private func adoptTemplate(again: Bool) async {
        guard let adoptID, again || !ownLoaded, !adopting, let data = CheinData.resolve(L18PublishData.self) else { return }
        guard data.l18SignedIn else {
            reloading = false
            signInResume = "load"
            live = "signed-out"
            return
        }
        adopting = true
        live = "loading"
        let result: L18TemplateAdoptResult = await data.l18AdoptTemplate(sourceID: adoptID, visit: visit)
        adopting = false
        reloading = false
        switch result {
        case .loaded(let form, _):
            ownLoaded = true
            ownIsDraft = true
            draft = EditorDraft(wire: form)
            dirty = false
            errors = [:]
            live = "normal"
        case .pending:
            live = "load-op"
        case .refused:
            live = "load-access"
        case .invalid:
            live = "load-invalid"
        case .signedOut:
            signInResume = "load"
            live = "signed-out"
        case .failed:
            live = "error"
        }
    }

    private func liveGate() {
        guard state == "normal", live == "normal", let data = CheinData.resolve(L18PublishData.self) else { return }
        if !data.l18SignedIn {
            signInResume = "normal"
            live = "signed-out"
        }
    }

    private func reseed(_ new: String) {
        live = new
        liveFail = nil
        outcome = nil
        sent = nil
        sentMode = nil
        draft = EditorDraft.seeded(new)
        uploadedPictures = [:]
        dirty = false
        errors = [:]
        adv = false
        flow = false
        pendingDraft = nil
        savedHour = nil
        savedMinute = nil
        reloading = false
        signInResume = nil
        lift = nil
        undoBeats = nil
        undoRules = nil
        undoImages = nil
    }

    private func report(_ copy: CheinCopy) {
        toast = copy
        toastSeq += 1
    }

    /// 玩法信息 保存 (forms-1219g `then: { toast: 已保存, state: normal }`): the basics become the editor's title and
    /// question / answer. There is no template draft write here, so the live build says the values were filled in.
    private func applyBasics(_ values: TemplateBasicsForm.Values) async {
        try? await Task.sleep(nanoseconds: 900_000_000)
        guard !Task.isCancelled else { return }
        draft.title = values.name.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.q = values.rule.trimmingCharacters(in: .whitespacesAndNewlines)
        draft.a = values.answer.trimmingCharacters(in: .whitespacesAndNewlines)
        dirty = true
        live = "normal"
        report(CheinData.showsSample("template-editor")
            ? CheinCopy(zh: "已保存", en: "Saved")
            : CheinCopy(zh: "已填入玩法模板", en: "Added to the template"))
    }
    private func zh(_ message: String) -> CheinCopy { CheinCopy(zh: message, en: EditorDraft.errorEnglish(message)) }

    /// The chosen game only plays full screen (Core `presentationRequiresFullscreen`; the save sends 整屏 for it).
    private var onlyFullscreen: Bool {
        CheinData.resolve(L18PublishData.self)?.l18GameNeedsFullscreen(draft.game) ?? false
    }

    private var presentCopy: CheinCopy {
        draft.present == "fullscreen" || onlyFullscreen ? CheinCopy(zh: "整屏", en: "Full screen") : CheinCopy(zh: "内嵌故事流", en: "Embedded story feed")
    }

    private var joinCopy: (title: CheinCopy, sub: CheinCopy) {
        switch draft.join {
        case "direct": return (CheinCopy(zh: "直接参与", en: "Join directly"), CheinCopy(zh: "直接开始", en: "Start now"))
        case "scan": return (CheinCopy(zh: "扫码参与", en: "Scan to join"), CheinCopy(zh: "扫现场码后开始", en: "Starts after scanning the on-site code"))
        default: return (CheinCopy(zh: "定位到达", en: "Arrive by location"), CheinCopy(zh: "到达节点后开始", en: "Starts after reaching the stop"))
        }
    }

    private var triesCopy: CheinCopy {
        draft.tries == 0 ? CheinCopy(zh: "不限次数", en: "Unlimited") : CheinCopy(zh: "\(draft.tries) 次", en: draft.tries == 1 ? "1 time" : "\(draft.tries) times")
    }

    private var revealCopy: CheinCopy {
        draft.reveal == "yes" ? CheinCopy(zh: "亮出正确答案", en: "Reveal the correct answer") : CheinCopy(zh: "不亮出答案", en: "Don't reveal the answer")
    }

    private var medalStyleCopy: CheinCopy {
        draft.medalStyle == "enamel" ? CheinCopy(zh: "3D 珐琅", en: "3D enamel") : CheinCopy(zh: "二维发光", en: "2D glow")
    }

    private var couponCopy: (title: CheinCopy, sub: CheinCopy)? { EditorGames.coupon(draft.coupon) }
}

/// Prototype `.tt5-auto` textarea: grows with the text and never clips it.
private struct EditorBox: View {
    @Binding var text: String
    var placeholder: CheinCopy
    var label: CheinCopy
    var minLines: Int = 2
    @Environment(\.cheinLang) private var lang

    var body: some View {
        TextField(placeholder.text(lang), text: $text, axis: .vertical)
            .font(.chein(minLines == 1 ? .subhead : .body))
            .foregroundStyle(CheinColor.textPrimary)
            .lineLimit(minLines...)
            .frame(minHeight: minLines > 1 ? CheinSpace.fieldHeight : CheinSpace.titleToContent - 2, alignment: .topLeading)
            .padding(minLines == 1 ? CheinRadius.s : CheinSpace.cardGap)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityLabel(Text(label.text(lang)))
    }
}

private struct EditorLine: View {
    @Binding var text: String
    var placeholder: CheinCopy
    var label: CheinCopy
    @Environment(\.cheinLang) private var lang

    var body: some View {
        TextField(placeholder.text(lang), text: shown)
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .frame(minHeight: CheinSpace.fieldHeight)
            .padding(.horizontal, CheinSpace.side)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
            .accessibilityLabel(Text(label.text(lang)))
    }

    /// Single-line fields match the prototype, which rewrites input values in English. An echo of that translation is not an edit.
    private var shown: Binding<String> {
        Binding(
            get: { lang == .en ? L18English.of(text) : text },
            set: { new in
                if lang == .en, new == L18English.of(text) { return }
                text = new
            }
        )
    }
}

private struct EditorGameSettings: View {
    @Binding var draft: EditorDraft
    var error: String?
    var text: (WritableKeyPath<EditorDraft, String>, Int, String?) -> Binding<String>
    var number: (WritableKeyPath<EditorDraft, String>, Int, String?) -> Binding<String>
    var int: (WritableKeyPath<EditorDraft, Int>) -> Binding<Int>
    var flag: (WritableKeyPath<EditorDraft, Bool>) -> Binding<Bool>
    var choose: (String) -> Void
    var dirty: () -> Void
    var note: (CheinCopy) -> Void
    /// From a story with live data: only fields the save sends are shown.
    var storyLive: Bool = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picks = 0

    var body: some View {
        Group { settings }
            .cheinHaptic(.selection, trigger: picks)
    }

    @ViewBuilder
    private var settings: some View {
        switch draft.game {
        case "qaText":
            labeled(CheinCopy(zh: "问题", en: "Question"), required: true) { EditorBox(text: text(\.q, 0, "finish"), placeholder: CheinCopy(zh: "例如：这座桥建于哪一年？", en: "e.g. In what year was this bridge built?"), label: CheinCopy(zh: "问题", en: "Question")) }
            labeled(CheinCopy(zh: "正确答案", en: "Correct answer"), required: true) { EditorBox(text: text(\.a, 0, "finish"), placeholder: CheinCopy(zh: "可填多个，用、分隔", en: "Several answers allowed, separated by commas"), label: CheinCopy(zh: "正确答案", en: "Correct answer")) }
        case "qaPick", "blindTaste", "predict":
            labeled(CheinCopy(zh: "问题", en: "Question"), required: true) { EditorBox(text: text(\.q, 0, "finish"), placeholder: CheinCopy(zh: "例如：石碑上的图案象征什么？", en: "e.g. What does the pattern on the stele symbolize?"), label: CheinCopy(zh: "问题", en: "Question")) }
            L18Label(copy: CheinCopy(zh: "选项 · 点圆圈设为正确答案", en: "Options · Tap the circle to mark the correct answer"), style: .footnote, color: CheinColor.textSecondary)
            ForEach(draft.opts) { option in
                if let index = draft.opts.firstIndex(where: { $0.id == option.id }) {
                    HStack(spacing: CheinSpace.cardGap) {
                        Button {
                            var opts = draft.opts
                            for cursor in opts.indices { opts[cursor].ok = cursor == index }
                            picks += 1
                            withAnimation(CheinMotion.glass) { draft.opts = opts }
                            dirty()
                        } label: {
                            ZStack {
                                if option.ok {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.footnote, weight: .bold))
                                        .foregroundStyle(CheinColor.primaryText)
                                } else {
                                    Text(["A", "B", "C", "D"][min(index, 3)])
                                        .font(.chein(.footnote, weight: .semibold))
                                        .foregroundStyle(CheinColor.textSecondary)
                                }
                            }
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(option.ok ? CheinColor.success : CheinColor.secondaryFill, in: Circle())
                            .overlay(Circle().strokeBorder(option.ok ? CheinColor.success : CheinColor.textTertiary, lineWidth: 1.5))
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "设为正确答案 \(["A", "B", "C", "D"][min(index, 3)])", en: "Mark as correct answer \(["A", "B", "C", "D"][min(index, 3)])").text(lang)))
                        .accessibilityAddTraits(option.ok ? .isSelected : [])
                        EditorLine(text: optionText(index), placeholder: CheinCopy(zh: "选项 \(["A", "B", "C", "D"][min(index, 3)])", en: "Option \(["A", "B", "C", "D"][min(index, 3)])"), label: CheinCopy(zh: "选项", en: "Options"))
                        if draft.opts.count > 2 {
                            Button {
                                guard draft.opts.count > 2 else {
                                    note(CheinCopy(zh: "至少需要 2 个选项", en: "At least 2 options required"))
                                    return
                                }
                                var opts = draft.opts
                                opts.remove(at: index)
                                withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.opts = opts }
                                dirty()
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundStyle(CheinColor.destructive)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L18PressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除选项 \(["A", "B", "C", "D"][min(index, 3)])", en: "Delete option \(["A", "B", "C", "D"][min(index, 3)])").text(lang)))
                        }
                    }
                    .transition(.l18TplInsert)
                }
            }
            if draft.opts.count < 4 {
                Button {
                    guard draft.opts.count < 4 else {
                        note(CheinCopy(zh: "最多 4 个选项", en: "Up to 4 options"))
                        return
                    }
                    var opts = draft.opts
                    opts.append(EditorOption())
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.opts = opts }
                    dirty()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        L18Label(copy: CheinCopy(zh: "添加选项", en: "Add option"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L18PressStyle())
            }
        case "branch":
            branchSettings
        case "qaShot", "photoCheck", "objectCard":
            HStack {
                L18Label(copy: CheinCopy(zh: "拍照要求", en: "Photo requirements"), style: .footnote, color: CheinColor.textSecondary)
                Spacer(minLength: CheinSpace.side)
                L18Label(copy: CheinCopy(zh: "\(draft.shot.count)/50", en: "\(draft.shot.count)/50"), style: .footnote, color: CheinColor.textTertiary)
            }
            EditorBox(text: text(\.shot, 50, nil), placeholder: CheinCopy(zh: "告诉玩家要拍什么，例如：与这棵古树合影", en: "Tell players what to photograph, e.g. a photo with this old tree"), label: CheinCopy(zh: "拍照要求", en: "Photo requirements"))
        case "d20":
            labeled(CheinCopy(zh: "标题", en: "Title")) { EditorLine(text: text(\.q, 0, nil), placeholder: CheinCopy(zh: "例如 能否找到暗门", en: "e.g. Can you find the hidden door"), label: CheinCopy(zh: "标题", en: "Title")) }
            HStack {
                L18Req(copy: CheinCopy(zh: "难度 DC · 1 至 40", en: "Difficulty DC · 1 to 40"), style: .body, color: CheinColor.textPrimary)
                Spacer(minLength: CheinSpace.side)
                L18Stepper(value: int(\.dc), range: 1...40, label: CheinCopy(zh: "难度 DC", en: "Difficulty DC"))
            }
            HStack {
                L18Label(copy: CheinCopy(zh: "加值（−20–20）", en: "Bonus (−20–20)"), style: .body)
                Spacer(minLength: CheinSpace.side)
                L18Stepper(value: int(\.bonus), range: -20...20, label: CheinCopy(zh: "加值", en: "Bonus"))
            }
            Button { choose("roll") } label: {
                HStack {
                    L18Label(copy: CheinCopy(zh: "掷骰方式", en: "Dice method"), style: .body, weight: .semibold)
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: rollCopy, style: .footnote, color: CheinColor.textSecondary)
                    Image(systemName: "chevron.right").foregroundStyle(CheinColor.textTertiary)
                }
                .frame(minHeight: CheinSpace.rowHeight)
            }
            .buttonStyle(L18PressStyle())
            labeled(CheinCopy(zh: "成功结果", en: "Success outcome"), required: true) { EditorLine(text: text(\.okText, 0, nil), placeholder: CheinCopy(zh: "成功后发生什么", en: "What happens on success"), label: CheinCopy(zh: "成功结果", en: "Success outcome")) }
            labeled(CheinCopy(zh: "失败结果", en: "Failure outcome"), required: true) { EditorLine(text: text(\.badText, 0, nil), placeholder: CheinCopy(zh: "失败后发生什么，玩家接下来做什么", en: "What happens on failure and what players do next"), label: CheinCopy(zh: "失败结果", en: "Failure outcome")) }
        case "check":
            L18Label(copy: CheinCopy(zh: "难度", en: "Difficulty"), style: .footnote, color: CheinColor.textSecondary)
            HStack(spacing: 2) {
                ForEach([("easy", "简单", "Easy"), ("medium", "中等", "Medium"), ("hard", "困难", "Hard")], id: \.0) { item in
                    Button {
                        var next = draft
                        next.tier = item.0
                        if draft.tier != item.0 { picks += 1 }
                        withAnimation(CheinMotion.glass) { draft = next }
                        dirty()
                    } label: {
                        Text(CheinCopy(zh: item.1, en: item.2).text(lang))
                            .font(.chein(.footnote, weight: draft.tier == item.0 ? .semibold : .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .background(draft.tier == item.0 ? CheinColor.secondaryFill : Color.clear, in: CheinRadius.continuous(CheinRadius.xs))
                    }
                    .buttonStyle(L18PressStyle())
                }
            }
            .padding(2)
            .background(CheinColor.secondaryFill.opacity(0.45), in: CheinRadius.continuous(CheinRadius.xs))
            labeled(CheinCopy(zh: "成功结果", en: "Success outcome")) { EditorLine(text: text(\.okText, 0, nil), placeholder: CheinCopy(zh: "成功后发生什么", en: "What happens on success"), label: CheinCopy(zh: "成功结果", en: "Success outcome")) }
            labeled(CheinCopy(zh: "失败结果", en: "Failure outcome")) { EditorLine(text: text(\.badText, 0, nil), placeholder: CheinCopy(zh: "失败后发生什么，玩家接下来做什么", en: "What happens on failure and what players do next"), label: CheinCopy(zh: "失败结果", en: "Failure outcome")) }
        case "coin":
            labeled(CheinCopy(zh: "一句话", en: "One line")) { EditorLine(text: text(\.q, 0, nil), placeholder: CheinCopy(zh: "例如 抛一次，认结果", en: "e.g. Toss once, accept the result"), label: CheinCopy(zh: "一句话", en: "One line")) }
            labeled(CheinCopy(zh: "正面", en: "Front")) { EditorLine(text: text(\.heads, 0, nil), placeholder: CheinCopy(zh: "那就做什么，如 向左走一条街", en: "Do whatever it says, e.g. walk one street left"), label: CheinCopy(zh: "正面", en: "Front")) }
            labeled(CheinCopy(zh: "反面", en: "Back")) { EditorLine(text: text(\.tails, 0, nil), placeholder: CheinCopy(zh: "那就做什么，如 向右走一条街", en: "Do whatever it says, e.g. walk one street right"), label: CheinCopy(zh: "反面", en: "Back")) }
        case "dice":
            labeled(CheinCopy(zh: "标题", en: "Title")) { EditorLine(text: text(\.q, 0, nil), placeholder: CheinCopy(zh: "例如 掷到几就做第几件事", en: "e.g. Do whatever task number you roll"), label: CheinCopy(zh: "标题", en: "Title")) }
            labeled(CheinCopy(zh: "六个面各写一件事", en: "Write one task on each of the six faces"), required: true) { EmptyView() }
            ForEach(0..<6, id: \.self) { index in
                HStack(spacing: CheinSpace.cardGap) {
                    Text("\(index + 1)")
                        .font(.chein(.footnote, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                    EditorLine(text: faceText(index), placeholder: CheinCopy(zh: "掷到 \(index + 1) 要做什么", en: "What to do when you roll \(index + 1)"), label: CheinCopy(zh: "第 \(index + 1) 面", en: "Face \(index + 1)"))
                }
            }
        case "random":
            L18Label(copy: CheinCopy(zh: "卡池 · 每张卡是一个任务", en: "Card pool · Each card is a task"), style: .footnote, color: CheinColor.textSecondary)
            ForEach(draft.cards.indices, id: \.self) { index in
                HStack(spacing: CheinSpace.cardGap) {
                    Text("\(index + 1)")
                        .font(.chein(.footnote, weight: .semibold))
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .background(CheinColor.secondaryFill, in: Circle())
                    EditorLine(text: cardText(index), placeholder: CheinCopy(zh: "这张卡的任务", en: "This card's task"), label: CheinCopy(zh: "第 \(index + 1) 张卡", en: "Card \(index + 1)"))
                    if draft.cards.count > 2 {
                        Button {
                            var cards = draft.cards
                            cards.remove(at: index)
                            withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.cards = cards }
                            dirty()
                        } label: {
                            Image(systemName: "xmark").foregroundStyle(CheinColor.destructive).frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityLabel(Text(CheinCopy(zh: "删除第 \(index + 1) 张卡", en: "Delete card \(index + 1)").text(lang)))
                    }
                }
            }
            if draft.cards.count < 8 {
                Button {
                    var cards = draft.cards
                    cards.append("")
                    withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.cards = cards }
                    dirty()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        L18Label(copy: CheinCopy(zh: "添加一张卡", en: "Add a card"), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                }
                .buttonStyle(L18PressStyle())
            }
        case "estimate":
            labeled(CheinCopy(zh: "题目", en: "Question")) { EditorLine(text: text(\.q, 0, nil), placeholder: CheinCopy(zh: "例如 这条街一共有多少棵梧桐？", en: "e.g. How many plane trees are on this street?"), label: CheinCopy(zh: "题目", en: "Question")) }
            labeled(CheinCopy(zh: "正确数值", en: "Correct value")) { EditorLine(text: number(\.guess, 0, nil), placeholder: CheinCopy(zh: "例如 128", en: "e.g. 128"), label: CheinCopy(zh: "正确数值", en: "Correct value")) }
        case "bingo":
            L18Label(copy: CheinCopy(zh: "九宫格", en: "Nine-grid"), style: .body, weight: .semibold)
            L18Label(copy: CheinCopy(zh: "走到一处点亮一格，连成线就换奖", en: "Light one square for each stop; connect a line to win a prize"), style: .footnote, color: CheinColor.textSecondary)
            L18Label(copy: CheinCopy(zh: "在主题里配置", en: "Set up in the theme"), style: .footnote, color: CheinColor.textTertiary)
            L18Label(copy: CheinCopy(zh: "九宫格在主题编辑页配置", en: "Nine-grid is configured on the theme editor page"), style: .footnote, color: CheinColor.textSecondary)
        default:
            // These games take the server's defaults: from a story with live data their 说明 has no field to go to.
            if !storyLive {
                labeled(CheinCopy(zh: "说明", en: "Description")) { EditorLine(text: text(\.q, 0, nil), placeholder: CheinCopy(zh: "告诉玩家这一关要做什么", en: "Tell players what to do at this level"), label: CheinCopy(zh: "说明", en: "Description")) }
            }
            L18Label(copy: CheinCopy(zh: "其余设置按默认配置即可试玩，点「查看预览」看看玩家看到的样子。", en: "Everything else works with defaults, so you can start playtesting. Tap “Preview” to see what players see."), style: .footnote, color: CheinColor.textTertiary)
        }
    }

    /// 分支剧情: the question and its scene, then 2 to 4 choices, each with its ending.
    @ViewBuilder
    private var branchSettings: some View {
        labeled(CheinCopy(zh: "问题", en: "Question")) { EditorBox(text: text(\.q, 80, nil), placeholder: CheinCopy(zh: "例如：门楼下，你会怎么告别？", en: "e.g. How will you say goodbye under the gateway?"), label: CheinCopy(zh: "问题", en: "Question")) }
        labeled(CheinCopy(zh: "场景", en: "Scene")) { EditorBox(text: branchLeadText, placeholder: CheinCopy(zh: "玩家做选择前读到的内容", en: "What players read before they choose"), label: CheinCopy(zh: "场景", en: "Scene")) }
        ForEach(draft.branch) { (choice: EditorBranchChoice) in
            if let index = draft.branch.firstIndex(where: { (other: EditorBranchChoice) -> Bool in other.id == choice.id }) {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    HStack {
                        L18Req(copy: CheinCopy(zh: "选择 \(index + 1)", en: "Choice \(index + 1)"), style: .footnote)
                        Spacer(minLength: CheinSpace.side)
                        if draft.branch.count > 2 {
                            Button {
                                var rows = draft.branch
                                rows.remove(at: index)
                                withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.branch = rows }
                                dirty()
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundStyle(CheinColor.destructive)
                                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            }
                            .buttonStyle(L18PressStyle())
                            .accessibilityLabel(Text(CheinCopy(zh: "删除选择 \(index + 1)", en: "Delete choice \(index + 1)").text(lang)))
                        }
                    }
                    EditorLine(text: branchText(index, \.label, 80), placeholder: CheinCopy(zh: "玩家点的选项", en: "The option players tap"), label: CheinCopy(zh: "选择 \(index + 1)", en: "Choice \(index + 1)"))
                    EditorLine(text: branchText(index, \.ending, 80), placeholder: CheinCopy(zh: "结局标题", en: "Ending title"), label: CheinCopy(zh: "选择 \(index + 1) 的结局标题", en: "Ending title for choice \(index + 1)"))
                    EditorBox(text: branchText(index, \.endingText, 1000), placeholder: CheinCopy(zh: "结局内容", en: "Ending text"), label: CheinCopy(zh: "选择 \(index + 1) 的结局内容", en: "Ending text for choice \(index + 1)"))
                }
                .transition(.l18TplInsert)
            }
        }
        if draft.branch.count < 4 {
            Button {
                var rows = draft.branch
                rows.append(EditorBranchChoice())
                withAnimation(reduceMotion ? nil : CheinMotion.pop) { draft.branch = rows }
                dirty()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    L18Label(copy: CheinCopy(zh: "添加选择", en: "Add choice"), style: .footnote, color: CheinColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L18PressStyle())
        }
    }

    private var branchLeadText: Binding<String> {
        Binding(
            get: { draft.branchLead },
            set: { (new: String) in
                draft.branchLead = String(new.prefix(1000))
                dirty()
            }
        )
    }

    private func branchText(_ index: Int, _ field: WritableKeyPath<EditorBranchChoice, String>, _ limit: Int) -> Binding<String> {
        Binding(
            get: { draft.branch.indices.contains(index) ? draft.branch[index][keyPath: field] : "" },
            set: { (new: String) in
                guard draft.branch.indices.contains(index) else { return }
                var rows = draft.branch
                rows[index][keyPath: field] = String(new.prefix(limit))
                draft.branch = rows
                dirty()
            }
        )
    }

    private func labeled<Inner: View>(_ title: CheinCopy, required: Bool = false, @ViewBuilder inner: () -> Inner) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if required { L18Req(copy: title, style: .footnote) }
            else { L18Label(copy: title, style: .footnote, color: CheinColor.textSecondary) }
            inner()
        }
    }

    private func optionText(_ index: Int) -> Binding<String> {
        Binding(
            get: { draft.opts.indices.contains(index) ? draft.opts[index].text : "" },
            set: { new in
                guard draft.opts.indices.contains(index) else { return }
                var opts = draft.opts
                opts[index].text = new
                draft.opts = opts
                dirty()
            }
        )
    }

    private func faceText(_ index: Int) -> Binding<String> {
        Binding(
            get: { draft.faces.indices.contains(index) ? draft.faces[index] : "" },
            set: { new in
                guard draft.faces.indices.contains(index) else { return }
                var faces = draft.faces
                faces[index] = new
                draft.faces = faces
                dirty()
            }
        )
    }

    private func cardText(_ index: Int) -> Binding<String> {
        Binding(
            get: { draft.cards.indices.contains(index) ? draft.cards[index] : "" },
            set: { new in
                guard draft.cards.indices.contains(index) else { return }
                var cards = draft.cards
                cards[index] = new
                draft.cards = cards
                dirty()
            }
        )
    }

    private var rollCopy: CheinCopy {
        switch draft.roll {
        case "advantage": CheinCopy(zh: "优势 · 两颗取高", en: "Advantage · Keep the higher of two dice")
        case "disadvantage": CheinCopy(zh: "劣势 · 两颗取低", en: "Disadvantage · Take lower of two")
        default: CheinCopy(zh: "普通 · 掷一颗", en: "Normal · Roll one")
        }
    }
}

private struct EditorPreview: View {
    var draft: EditorDraft
    @Binding var play: PreviewPlay
    var close: () -> Void
    var report: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pickTick = 0

    var body: some View {
        let step = play.steps.isEmpty ? "arrival" : play.steps[min(play.index, play.steps.count - 1)]
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                HStack {
                    CheinGlassClose { close() }
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "玩家视角预览", en: "Player view preview"), style: .body, weight: .semibold, align: .center)
                    Spacer(minLength: CheinSpace.side)
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                HStack(spacing: 4) {
                    ForEach(play.steps.indices, id: \.self) { index in
                        Capsule().fill(index <= play.index ? CheinColor.textPrimary : CheinColor.textTertiary).frame(height: 3)
                    }
                }
                .animation(CheinMotion.glass, value: play.index)
                L18Label(copy: CheinCopy(zh: "\(PreviewPlay.label(step).zh) \(play.index + 1) / \(play.steps.count)", en: "\(PreviewPlay.label(step).en) \(play.index + 1) / \(play.steps.count)"), style: .footnote, color: CheinColor.textTertiary)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    panel(step)
                }
                .id(step)
                .transition(.opacity)
                HStack {
                    Button { shift(-1) } label: {
                        Image(systemName: "chevron.left").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L18PressStyle())
                    .disabled(play.index <= 0)
                    .opacity(play.index <= 0 ? 0.3 : 1)
                    .accessibilityLabel(Text(CheinCopy(zh: "上一步", en: "Previous step").text(lang)))
                    Spacer(minLength: CheinSpace.side)
                    L18Label(copy: CheinCopy(zh: "\(play.index + 1) / \(play.steps.count)", en: "\(play.index + 1) / \(play.steps.count)"), style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    Spacer(minLength: CheinSpace.side)
                    Button { shift(1) } label: {
                        Image(systemName: "chevron.right").frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L18PressStyle())
                    .disabled(play.index >= play.steps.count - 1)
                    .opacity(play.index >= play.steps.count - 1 ? 0.3 : 1)
                    .accessibilityLabel(Text(CheinCopy(zh: "下一步", en: "Next").text(lang)))
                }
            }
            .padding(CheinSpace.side)
            .id("pv-top")
        }
        // The answer and the decimal-pad guess close their keyboard when the preview is scrolled.
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: play.index) { _, _ in
            // Prototype pvnext: each new step starts at the top of the sheet.
            proxy.scrollTo("pv-top", anchor: .top)
        }
        }
        .cheinHaptic(.selection, trigger: pickTick)
        .l18Sheet()
    }

    @ViewBuilder
    private func panel(_ step: String) -> some View {
        switch step {
        case "story":
            ForEach(Array(draft.beats.enumerated()), id: \.element.id) { index, beat in
                // Prototype `.topic-template-pt-pvbeat`: purple dash + tag, every picture full width 16:10 r12, then the text.
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(spacing: CheinRadius.xs) {
                        Capsule().fill(CheinColor.accent).frame(width: CheinSpace.side + 2, height: 2)
                        L18Label(copy: CheinCopy(zh: beat.tag.isEmpty ? "时间节点 \(index + 1)" : beat.tag, en: beat.tag.isEmpty ? "Timeline node \(index + 1)" : L18English.of(beat.tag)), style: .caption, weight: .semibold, color: CheinColor.textTertiary)
                    }
                    ForEach(Array(beat.images.enumerated()), id: \.offset) { _, path in
                        Color.clear
                            .aspectRatio(16 / 10, contentMode: .fit)
                            .overlay { EditorPicture(path: path) }
                            .clipShape(CheinRadius.continuous(CheinRadius.s))
                    }
                    L18Label(copy: CheinCopy(zh: beat.text, en: L18English.of(beat.text)), style: .body)
                }
                .padding(.bottom, CheinSpace.side + 6 - CheinSpace.cardGap)
            }
            CheinButton(CheinCopy(zh: "继续", en: "Continue").text(lang)) { shift(1) }
        case "challenge":
            challenge
        case "complete":
            VStack(spacing: CheinSpace.cardGap) {
                Image(systemName: "checkmark")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.success)
                    .frame(width: CheinSpace.rowHeight + CheinSpace.sectionTop + 4, height: CheinSpace.rowHeight + CheinSpace.sectionTop + 4)
                    .background(CheinColor.success.opacity(0.16), in: Circle())
                    .padding(.top, CheinSpace.sectionTop)
                    .modifier(L18TplRise())
                L18Label(copy: CheinCopy(zh: "任务完成！", en: "Task complete!"), style: .title2, weight: .bold, align: .center)
                L18Label(copy: CheinCopy(zh: "你解开了这个节点的秘密", en: "You've solved this stop's secret"), style: .body, color: CheinColor.textSecondary, align: .center)
                CheinButton((draft.modules.contains("reward") && (draft.rwCoupon || draft.rwMedal) ? CheinCopy(zh: "领取奖励", en: "Claim reward") : CheinCopy(zh: "完成", en: "Done")).text(lang)) { shift(1) }
            }
            .frame(maxWidth: .infinity)
        case "reward":
            L18Label(copy: CheinCopy(zh: "获得奖励", en: "Earn rewards"), style: .title2, weight: .bold)
            if let coupon = EditorGames.coupon(draft.coupon), draft.rwCoupon {
                rewardRow(coupon.title, coupon.sub, "券")
            }
            if draft.rwMedal, !draft.medalName.isEmpty {
                rewardRow(CheinCopy(zh: draft.medalName, en: L18English.of(draft.medalName)), CheinCopy(zh: draft.medalStyle == "enamel" ? "3D 珐琅勋章" : "二维发光勋章", en: draft.medalStyle == "enamel" ? "3D enamel badge" : "Flat glow badge"), "章", picture: draft.medalImg, ink: CheinColor.accent)
            }
            if !(draft.rwCoupon && EditorGames.coupon(draft.coupon) != nil) && !(draft.rwMedal && !draft.medalName.isEmpty) {
                // Prototype fallback row: gift tile + 未配置奖励模块.
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "gift")
                        .font(.chein(.title3))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinSpace.cta, height: CheinSpace.cta)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    L18Label(copy: CheinCopy(zh: "未配置奖励模块", en: "Reward module not configured"), style: .body)
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
            }
            CheinButton(CheinCopy(zh: "完成预览", en: "Finish preview").text(lang)) { close() }
        default:
            // Prototype `.topic-template-pt-pvcover`: 16:10, radius 22, the cover or game-detail-observation.
            Color.clear
                .aspectRatio(16 / 10, contentMode: .fit)
                .overlay { EditorPicture(path: draft.cover.isEmpty && CheinData.showsSample("template-editor") ? EditorPictures.fallbackCover : draft.cover) }
                .background(CheinColor.secondaryFill)
                .clipShape(CheinRadius.continuous(CheinRadius.card))
            L18Label(copy: CheinCopy(zh: "你已抵达", en: "You've arrived"), style: .caption, weight: .semibold, color: CheinColor.success)
            L18Label(copy: CheinCopy(zh: draft.title.isEmpty ? "未命名玩法" : draft.title, en: draft.title.isEmpty ? "Untitled game" : L18English.of(draft.title)), style: .title2, weight: .bold)
            L18Label(copy: CheinCopy(zh: arrivalMeta.zh, en: arrivalMeta.en), style: .footnote, color: CheinColor.textSecondary)
            if !draft.desc.isEmpty { L18Label(copy: CheinCopy(zh: draft.desc, en: L18English.of(draft.desc)), style: .body, color: CheinColor.textSecondary) }
            let rules = draft.rules.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            if !rules.isEmpty {
                L18Label(copy: CheinCopy(zh: "玩法规则", en: "Gameplay rules"), style: .footnote, weight: .semibold, color: CheinColor.textTertiary)
                ForEach(Array(rules.enumerated()), id: \.offset) { index, rule in
                    HStack(alignment: .top, spacing: CheinSpace.cardGap) {
                        Text("\(index + 1)").font(.chein(.caption, weight: .semibold)).frame(width: CheinHit.minimum, height: CheinHit.minimum).background(CheinColor.secondaryFill, in: Circle())
                        L18Label(copy: CheinCopy(zh: rule.text, en: L18English.of(rule.text)), style: .footnote, color: CheinColor.textSecondary)
                    }
                }
            }
            CheinButton(CheinCopy(zh: "开始任务", en: "Start task").text(lang)) { shift(1) }
        }
    }

    private var arrivalMeta: CheinCopy {
        let game = EditorGames.find(draft.game)?.title ?? CheinCopy(zh: "未选玩法", en: "No game selected")
        if draft.materials.isEmpty { return game }
        return CheinCopy(zh: "\(game.zh) · 需要 \(draft.materials)", en: "\(game.en) · Needs \(draft.materials)")
    }

    @ViewBuilder
    private var challenge: some View {
        if play.done {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: doneTitle, style: .footnote, weight: .semibold, color: CheinColor.success)
                if !play.rollBig.isEmpty {
                    L18Label(copy: CheinCopy(zh: play.rollBig, en: L18English.of(play.rollBig)), style: .largeTitle, weight: .heavy, align: .center)
                        .frame(maxWidth: .infinity)
                        .modifier(L18TplRise())
                }
                L18Label(copy: doneNote, style: .body)
                CheinButton(CheinCopy(zh: "继续故事", en: "Continue story").text(lang)) { shift(1) }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .transition(.l18TplInsert)
        } else if EditorGames.find(play.game) == nil {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L18Label(copy: CheinCopy(zh: "本节点无需验证，点击下方按钮即可完成", en: "This stop needs no verification. Tap the button below to complete it"), style: .title3, weight: .bold)
                CheinButton(CheinCopy(zh: "完成任务", en: "Complete task").text(lang), action: submit)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        } else {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                if ["qaShot", "photoCheck", "objectCard", "steps", "react", "shake", "quiet", "compass", "shout"].contains(play.game) {
                    L18Label(copy: CheinCopy(zh: "试玩 · 不计成绩", en: "Trial play · Not scored"), style: .caption, color: CheinColor.textSecondary)
                }
                if let game = EditorGames.find(play.game) {
                    HStack(spacing: CheinSpace.cardGap) {
                        Image(systemName: game.symbol)
                            .foregroundStyle(game.tint)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(game.tint.opacity(0.16), in: CheinRadius.continuous(CheinRadius.s))
                        L18Label(copy: game.title, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
                    }
                }
                L18Label(copy: challengeTitle, style: .title3, weight: .bold)
                challengeBody
                if play.wrong {
                    L18ErrorLine(copy: CheinCopy(zh: draft.fbFail && !draft.fbFailText.isEmpty ? draft.fbFailText : "回答不正确，再试一次", en: draft.fbFail && !draft.fbFailText.isEmpty ? L18English.of(draft.fbFailText) : "Wrong answer. Try again."))
                }
                if draft.hint, !draft.hint1.isEmpty, !play.hintShown {
                    CheinButton(CheinCopy(zh: "需要提示？", en: "Need a hint?").text(lang), kind: .secondary) { play.hintShown = true }
                }
                if play.hintShown { L18Label(copy: CheinCopy(zh: draft.hint1, en: L18English.of(draft.hint1)), style: .footnote, color: CheinColor.accent) }
                CheinButton(challengeButton.text(lang), action: submit)
            }
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
    }

    private var doneNote: CheinCopy {
        if draft.fbPass, !draft.fbPassText.isEmpty { return CheinCopy(zh: draft.fbPassText, en: L18English.of(draft.fbPassText)) }
        if !play.rollText.isEmpty { return rolled(play.rollText) }
        return CheinCopy(zh: "做得好，这一关完成了。", en: "Well done, this stage is complete.")
    }

    private func rolled(_ zh: String) -> CheinCopy {
        let prefix = "掷到 "
        if zh.hasPrefix(prefix) {
            return CheinCopy(zh: zh, en: "Rolled \(zh.dropFirst(prefix.count))")
        }
        return CheinCopy(zh: zh, en: L18English.of(zh))
    }

    private var doneTitle: CheinCopy {
        if EditorGames.once(play.game) || ["coin", "dice", "random"].contains(play.game) {
            return CheinCopy(zh: "完成", en: "Done")
        }
        return CheinCopy(zh: "成功", en: "Success")
    }

    private var challengeTitle: CheinCopy {
        if !draft.q.isEmpty { return CheinCopy(zh: draft.q, en: L18English.of(draft.q)) }
        if play.game == "qaPick" { return CheinCopy(zh: "请选择正确答案", en: "Choose the correct answer") }
        if play.game == "qaText" { return CheinCopy(zh: "请回答下面的问题", en: "Answer the question below") }
        if !draft.shot.isEmpty { return CheinCopy(zh: draft.shot, en: L18English.of(draft.shot)) }
        return EditorGames.find(play.game)?.sub ?? CheinCopy(zh: "开始", en: "Start")
    }

    private var challengeButton: CheinCopy {
        switch play.game {
        case "qaText", "qaPick", "blindTaste", "predict": CheinCopy(zh: "提交答案", en: "Submit answer")
        case "qaShot", "photoCheck", "objectCard": CheinCopy(zh: "提交照片", en: "Submit photo")
        case "coin": CheinCopy(zh: "抛硬币", en: "Coin flip")
        case "dice": CheinCopy(zh: "掷骰子", en: "Roll the dice")
        case "d20", "check": CheinCopy(zh: "掷 D20", en: "Roll D20")
        case "random": CheinCopy(zh: "翻一张卡", en: "Flip a card")
        case "estimate": CheinCopy(zh: "提交", en: "Submit")
        default: CheinCopy(zh: "完成任务", en: "Complete task")
        }
    }

    @ViewBuilder
    private var challengeBody: some View {
        switch play.game {
        case "qaText":
            TextField(CheinCopy(zh: "输入你的答案", en: "Enter your answer").text(lang), text: $play.answer)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        case "qaPick", "blindTaste", "predict":
            ForEach(Array(draft.opts.enumerated()), id: \.offset) { index, option in
                Button {
                    if play.pick != index { pickTick += 1 }
                    withAnimation(CheinMotion.glass) {
                        play.pick = index
                        play.wrong = false
                    }
                } label: {
                    HStack {
                        Text(["A", "B", "C", "D"][min(index, 3)])
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                            .background(CheinColor.secondaryFill, in: Circle())
                        L18Label(copy: CheinCopy(zh: option.text.isEmpty ? "选项" : option.text, en: option.text.isEmpty ? "Options" : L18English.of(option.text)), style: .body)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .padding(.horizontal, CheinSpace.cardGap)
                    .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
                    .overlay { if play.pick == index { CheinRadius.continuous(CheinRadius.s).strokeBorder(CheinColor.textPrimary, lineWidth: 1.5) } }
                }
                .buttonStyle(L18PressStyle())
            }
        case "qaShot", "photoCheck", "objectCard":
            Button(action: submit) {
                VStack {
                    Image(systemName: "camera").font(.chein(.title2))
                    L18Label(copy: CheinCopy(zh: "拍照上传", en: "Take and upload photo"), style: .body, color: CheinColor.textSecondary, align: .center)
                }
                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            }
            .buttonStyle(L18PressStyle())
        case "coin":
            L18Label(copy: CheinCopy(zh: draft.q.isEmpty ? "抛一次，认结果" : draft.q, en: draft.q.isEmpty ? "Toss once and accept the result" : L18English.of(draft.q)), style: .body, color: CheinColor.textSecondary)
        case "dice":
            L18Label(copy: CheinCopy(zh: draft.q.isEmpty ? "掷到几就做第几件事" : draft.q, en: draft.q.isEmpty ? "Do whatever number you roll" : L18English.of(draft.q)), style: .body, color: CheinColor.textSecondary)
        case "d20":
            L18Label(copy: CheinCopy(zh: "难度 DC \(draft.dc) · 加值 \(draft.bonus >= 0 ? "+" : "")\(draft.bonus)", en: "DC \(draft.dc) · bonus \(draft.bonus >= 0 ? "+" : "")\(draft.bonus)"), style: .body, color: CheinColor.textSecondary)
        case "check":
            L18Label(copy: CheinCopy(zh: "难度 \(tierZH)", en: "Difficulty \(tierEN)"), style: .body, color: CheinColor.textSecondary)
        case "random":
            // Prototype `.topic-template-pt-pvtile` (not tappable): gift glyph over 卡池 N 张.
            VStack {
                Image(systemName: "gift").font(.chein(.title2))
                L18Label(copy: CheinCopy(zh: "卡池 \(draft.cards.count) 张", en: cheinCount(draft.cards.count, "card", "cards") + " in the deck"), style: .body, color: CheinColor.textSecondary, align: .center)
            }
            .foregroundStyle(CheinColor.textSecondary)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
            .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
        case "estimate":
            TextField(CheinCopy(zh: "猜一个数", en: "Guess a number").text(lang), text: digitsAnswer)
                .l18TENumberPad()
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(minHeight: CheinSpace.fieldHeight)
                .padding(.horizontal, CheinSpace.side)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.s))
        default:
            if let game = EditorGames.find(play.game) {
                Button(action: submit) {
                    VStack {
                        Image(systemName: game.symbol).font(.chein(.title2))
                        L18Label(copy: CheinCopy(zh: "开始\(game.title.zh)", en: "Start \(game.title.en)"), style: .body, align: .center)
                    }
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 2)
                    .overlay(CheinRadius.continuous(CheinRadius.m).strokeBorder(CheinColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                }
                .buttonStyle(L18PressStyle())
            }
        }
    }

    /// Prototype `data-num`: the guess keeps digits and the decimal point only.
    private var digitsAnswer: Binding<String> {
        Binding(
            get: { play.answer },
            set: { new in play.answer = new.filter { $0.isNumber || $0 == "." } }
        )
    }

    private var tierZH: String { draft.tier == "easy" ? "简单" : draft.tier == "hard" ? "困难" : "中等" }
    private var tierEN: String { draft.tier == "easy" ? "Easy" : draft.tier == "hard" ? "Hard" : "Medium" }

    /// Prototype `.topic-template-pt-pvrw`: a 52 pt tinted tile (券 amber, 章 violet with the medal picture contained at 40 pt).
    private func rewardRow(_ title: CheinCopy, _ sub: CheinCopy, _ mark: String, picture: String = "", ink: Color = CheinColor.warning) -> some View {
        HStack(spacing: CheinSpace.cardGap) {
            ZStack {
                if picture.isEmpty {
                    Text(mark).font(.chein(.body, weight: .bold)).foregroundStyle(ink)
                } else {
                    EditorPicture(path: picture, mode: .fit)
                        .frame(width: CheinSpace.hit - 4, height: CheinSpace.hit - 4)
                }
            }
            .frame(width: CheinSpace.cta, height: CheinSpace.cta)
            .background(ink.opacity(0.2), in: CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: 2) {
                L18Label(copy: title, style: .body, weight: .semibold)
                L18Label(copy: sub, style: .footnote, color: CheinColor.textTertiary)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func shift(_ delta: Int) {
        let next = play.index + delta
        if next >= play.steps.count {
            close()
            report(CheinCopy(zh: "预览结束", en: "Preview ended"))
            return
        }
        guard next >= 0 else { return }
        play.index = next
        play.answer = ""
        play.pick = -1
        play.wrong = false
        play.hintShown = false
        play.done = false
        play.rollBig = ""
        play.rollText = ""
    }

    private func submit() {
        let key = play.game
        if key == "qaText" {
            let answers = draft.a.split { "、,，".contains($0) }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            if play.answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                report(CheinCopy(zh: "输入你的答案", en: "Enter your answer"))
                return
            }
            if !answers.isEmpty, !answers.contains(play.answer.trimmingCharacters(in: .whitespacesAndNewlines)) {
                play.wrong = true
                return
            }
        } else if ["qaPick", "blindTaste", "predict"].contains(key) {
            if play.pick < 0 {
                report(CheinCopy(zh: "请选择一个选项", en: "Choose an option"))
                return
            }
            if let ok = draft.opts.firstIndex(where: \.ok), ok != play.pick {
                play.wrong = true
                return
            }
        } else if key == "coin" {
            let heads = Bool.random()
            play.rollBig = heads ? "正面" : "反面"
            play.rollText = heads ? (draft.heads.isEmpty ? "正面朝上，照做吧" : draft.heads) : (draft.tails.isEmpty ? "反面朝上，照做吧" : draft.tails)
        } else if key == "dice" {
            let face = Int.random(in: 1...6)
            let pips = ["⚀", "⚁", "⚂", "⚃", "⚄", "⚅"]
            play.rollBig = "\(pips[face - 1]) \(face)"
            play.rollText = draft.faces[face - 1].isEmpty ? "掷到 \(face)" : draft.faces[face - 1]
        } else if key == "d20" || key == "check" {
            let roll = Int.random(in: 1...20)
            let dc = key == "d20" ? draft.dc : (draft.tier == "easy" ? 8 : draft.tier == "hard" ? 16 : 12)
            let total = roll + (key == "d20" ? draft.bonus : 0)
            let win = total >= dc
            play.rollBig = String(total)
            play.rollText = win ? (draft.okText.isEmpty ? "检定成功" : draft.okText) : (draft.badText.isEmpty ? "检定失败，换条路试试" : draft.badText)
        } else if key == "random" {
            let index = draft.cards.isEmpty ? 0 : Int.random(in: 0..<draft.cards.count)
            play.rollBig = "第 \(index + 1) 张"
            play.rollText = draft.cards.indices.contains(index) && !draft.cards[index].isEmpty ? draft.cards[index] : "这张卡还没写任务"
        } else if key == "estimate" {
            if play.answer.isEmpty {
                report(CheinCopy(zh: "猜一个数", en: "Guess a number"))
                return
            }
            let target = Int(draft.guess) ?? 0
            let guess = Int(play.answer) ?? 0
            play.rollBig = play.answer
            play.rollText = target == 0 ? "作者还没设正确数值" : "正确答案 \(target)，差 \(abs(target - guess))"
        }
        withAnimation(reduceMotion ? nil : CheinMotion.pop) {
            play.done = true
            play.wrong = false
        }
    }
}

private struct PreviewPlay: Equatable {
    var game = ""
    var steps: [String] = ["arrival", "complete"]
    var index = 0
    var answer = ""
    var pick = -1
    var wrong = false
    var hintShown = false
    var done = false
    var rollBig = ""
    var rollText = ""

    init() {}

    init(game: String, start: String, draft: EditorDraft) {
        self.game = game
        var steps = ["arrival"]
        if draft.modules.contains("story"), draft.beats.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !$0.images.isEmpty }) {
            steps.append("story")
        }
        if draft.modules.contains("finish") || !game.isEmpty { steps.append("challenge") }
        steps.append("complete")
        if draft.modules.contains("reward") { steps.append("reward") }
        self.steps = steps
        self.index = max(0, steps.firstIndex(of: start) ?? 0)
    }

    static func label(_ step: String) -> CheinCopy {
        switch step {
        case "story": CheinCopy(zh: "剧情", en: "Story")
        case "challenge": CheinCopy(zh: "点位任务", en: "Spot tasks")
        case "complete": CheinCopy(zh: "任务完成", en: "Task complete")
        case "reward": CheinCopy(zh: "获得奖励", en: "Earn rewards")
        default: CheinCopy(zh: "到达节点", en: "Reach stop")
        }
    }
}

/// Live: the form kept on this device per account until the server confirmed its save (closing the app in the
/// middle loses nothing). One file per account in Application Support; photos picked but not yet uploaded are not
/// kept (their slot comes back empty).
private enum EditorLocalCopy {
    private static func file(_ account: String) -> URL? {
        guard !account.isEmpty, account.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }),
              let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return base.appendingPathComponent("l18-template-editor", isDirectory: true).appendingPathComponent(account + ".json")
    }

    static func load(account: String) -> EditorDraft? {
        guard let url = file(account), let bytes = try? Data(contentsOf: url),
              var draft = try? JSONDecoder().decode(EditorDraft.self, from: bytes) else { return nil }
        func kept(_ path: String) -> String { EditorPicked.isPicked(path) ? "" : path }
        draft.cover = kept(draft.cover)
        draft.qImg = kept(draft.qImg)
        draft.medalImg = kept(draft.medalImg)
        for index in draft.beats.indices { draft.beats[index].images = draft.beats[index].images.filter { !EditorPicked.isPicked($0) } }
        return draft
    }

    static func save(_ draft: EditorDraft, account: String) {
        guard let url = file(account), let bytes = try? JSONEncoder().encode(draft) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? bytes.write(to: url, options: [.atomic, .completeFileProtection])
    }

    static func clear(account: String) {
        guard let url = file(account) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

/// Live: the picture slot the system photo picker fills.
private enum EditorPhotoTarget: Equatable {
    case cover, question, medal
    case beat(UUID)
}

/// Live: photos picked on this device, by a local token, until the save uploads them.
private enum EditorPicked {
    static let prefix = "picked-photo:"
    static var data: [String: Data] = [:]
    #if canImport(UIKit)
    static var images: [String: UIImage] = [:]
    #endif

    static func isPicked(_ path: String) -> Bool { path.hasPrefix(prefix) }

    /// The editor closed: no picked photo is kept.
    static func clear() {
        data.removeAll()
        #if canImport(UIKit)
        images.removeAll()
        #endif
    }

    static func add(_ bytes: Data) -> String? {
        #if canImport(UIKit)
        guard let image = UIImage(data: bytes) else { return nil }
        let token = prefix + UUID().uuidString
        data[token] = bytes
        images[token] = image
        return token
        #else
        return nil
        #endif
    }
}

/// One picture slot: a photo picked on this device, an uploaded URL, or a bundled sample (review host).
private struct EditorPicture: View {
    var path: String
    var mode: ContentMode = .fill

    var body: some View {
        #if canImport(UIKit)
        if let image = EditorPicked.images[path] {
            Color.clear
                .overlay { Image(uiImage: image).resizable().aspectRatio(contentMode: mode) }
                .clipped()
                .accessibilityHidden(true)
        } else {
            L18LivePicture(path: path, mode: mode)
        }
        #else
        L18LivePicture(path: path, mode: mode)
        #endif
    }
}

/// Live: why the last write did not save. The names are the form's own words.
private enum EditorOutcome: Equatable {
    case rejected(CheinCopy?)
    case notSent
    case unsupported(CheinCopy)
    case uploadFailed
    case unknown
}

private enum EditorAsk: Equatable {
    case leave
    case discard
    case goError
    case remove(String)
    case deleteBeat(UUID)
    case deleteRule(UUID)
    case openTool(String)
}

private struct EditorImageSnap: Equatable {
    var beatID: UUID
    var images: [String]
}

/// The editor's prototype pictures, as paths relative to `assets/` (`tt.cover(x)` / `tt.img(x)`).
private enum EditorPictures {
    static func cover(_ name: String) -> String { "topic-template/covers/\(name).jpg" }
    static func cat(_ key: String) -> String { "topic-template/cat/\(key).png" }
    /// `ED.cover || tt.cover('game-detail-observation')` on the review card and the preview's arrival.
    static let fallbackCover = cover("game-detail-observation")
    /// ACTS.qimg sample picture.
    static let question = cover("game-detail-observation")
    /// ACTS.medal sample picture.
    static let medal = "topic-template/3d/star.png"
    /// ACTS.beatimg pool, cycled by how many pictures the beat already has.
    static let beatPool = ["topic-old-movie", "topic-shanghai-slice", "topic-fe-night", "topic-midlife-day", "topic-fe-coffee", "topic-fe-tea"]
    static func beat(_ count: Int) -> String { cover(beatPool[count % beatPool.count]) }
}

private enum EditorOverlay: Identifiable, Equatable {
    case game, tools, cats, add, more, share, cover, voice, preview
    case choice(String)
    case tool(String)

    var id: String {
        switch self {
        case .game: "game"
        case .tools: "tools"
        case .cats: "cats"
        case .add: "add"
        case .more: "more"
        case .share: "share"
        case .cover: "cover"
        case .voice: "voice"
        case .preview: "preview"
        case .choice(let key): "choice-\(key)"
        case .tool(let key): "tool-\(key)"
        }
    }
}

private struct EditorOption: Identifiable, Equatable, Codable {
    var id = UUID()
    var text = ""
    var ok = false
}

private struct EditorRule: Identifiable, Equatable, Codable {
    var id = UUID()
    var text = ""
}

private struct EditorBeat: Identifiable, Equatable, Codable {
    var id = UUID()
    var text = ""
    var tag = ""
    var images: [String] = []
}

/// One 分支剧情 choice; `optionID` / `stepID` are the server's ids of a choice read from an own template.
private struct EditorBranchChoice: Identifiable, Equatable, Codable {
    var id = UUID()
    var label = ""
    var ending = ""
    var endingText = ""
    var optionID = ""
    var stepID = ""
    var outcome = ""
}

private struct EditorDraft: Equatable, Codable {
    var title = ""
    var cover = ""
    var desc = ""
    var cats: [String] = []
    var modules = ["finish", "reward"]
    var game = ""
    var present = "inline"
    var join = "gps"
    var scanReply = false
    var scanText = ""
    var q = ""
    var a = ""
    var opts = [EditorOption(), EditorOption()]
    var qImg = ""
    var qAudio = false
    var shot = ""
    var dc = 12
    var bonus = 0
    var roll = "normal"
    var tier = "medium"
    var okText = ""
    var badText = ""
    var heads = ""
    var tails = ""
    var faces = Array(repeating: "", count: 6)
    var cards = ["", ""]
    var guess = ""
    var fbPass = false
    var fbFail = false
    var fbPassText = ""
    var fbFailText = ""
    var rules = [EditorRule()]
    var beats = [EditorBeat()]
    var rwCoupon = false
    var coupon = ""
    var rwMedal = false
    var medalImg = ""
    var medalName = ""
    var medalStyle = "glow"
    var voice = ""
    var tries = 0
    var reveal = "no"
    var hint = false
    var hint1 = ""
    var hint2 = ""
    var hint3 = ""
    var tools: [String] = []
    var materials = ""
    /// 时长 in minutes; nil when not set.
    var minutes: Int?
    /// Optional in the stored draft: one an older build left on the phone has neither key and must still open.
    var keptGameLock: Bool?
    var keptGameTitle: String?
    /// An own template whose game part the form can't show (`L18TemplateDraft.gameLocked`).
    var gameLocked: Bool {
        get { keptGameLock ?? false }
        set { keptGameLock = newValue ? true : nil }
    }
    /// An own photo game's own title (`L18TemplateDraft.gameTitle`).
    var gameTitle: String {
        get { keptGameTitle ?? "" }
        set { keptGameTitle = newValue.isEmpty ? nil : newValue }
    }
    var keptBranch: [EditorBranchChoice]?
    var keptBranchLead: String?
    var keptBranchStart: String?
    /// 分支剧情 choices (two empty ones to start with).
    var branch: [EditorBranchChoice] {
        get { keptBranch ?? [EditorBranchChoice(), EditorBranchChoice()] }
        set { keptBranch = newValue }
    }
    /// 分支剧情 opening scene.
    var branchLead: String {
        get { keptBranchLead ?? "" }
        set { keptBranchLead = newValue.isEmpty ? nil : newValue }
    }

    /// The form as plain values for `l18SaveTemplate`.
    var wire: L18TemplateDraft {
        L18TemplateDraft(
            title: title, cover: cover, highlights: desc, categories: cats.filter { !$0.hasPrefix("cat:") },
            categoryIDs: cats.compactMap { $0.hasPrefix("cat:") ? Int($0.dropFirst(4)) : nil }, materials: materials,
            rules: rules.map(\.text), modules: modules, game: game, present: present, join: join,
            scanReply: scanReply, scanText: scanText, question: q, answer: a,
            options: opts.map { L18TemplateOption(text: $0.text, correct: $0.ok) }, questionImage: qImg,
            questionAudio: qAudio, photoPrompt: shot, dc: dc, bonus: bonus, roll: roll, tier: tier,
            passText: okText, failText: badText, heads: heads, tails: tails, faces: faces, cards: cards, guess: guess,
            feedbackPass: fbPass, feedbackFail: fbFail, feedbackPassText: fbPassText, feedbackFailText: fbFailText,
            beats: beats.map { L18TemplateBeat(text: $0.text, tag: $0.tag, images: $0.images) },
            rewardCoupon: rwCoupon, coupon: coupon, rewardMedal: rwMedal, medalImage: medalImg, medalName: medalName,
            medalStyle: medalStyle, voice: voice, tries: tries, revealAnswer: reveal == "yes", hints: hint,
            hint1: hint1, hint2: hint2, hint3: hint3, tools: tools
        ).locked(gameLocked, gameTitle: gameTitle).timed(minutes).branched(lead: branchLead, start: keptBranchStart ?? "", choices: branch.map { (choice: EditorBranchChoice) -> L18TemplateBranchChoice in
            L18TemplateBranchChoice(label: choice.label, ending: choice.ending, endingText: choice.endingText, optionID: choice.optionID,
                                    stepID: choice.stepID, outcome: choice.outcome)
        })
    }

    static let errorOrder = ["title", "finish", "story", "rules", "desc", "cats", "reward", "voice"]

    static func errorName(_ key: String) -> CheinCopy {
        switch key {
        case "title": CheinCopy(zh: "玩法标题", en: "Gameplay title")
        case "finish": CheinCopy(zh: "玩法", en: "Games")
        case "story": CheinCopy(zh: "剧情故事", en: "Story")
        case "reward": CheinCopy(zh: "完成奖励", en: "Completion reward")
        case "voice": CheinCopy(zh: "语音讲解", en: "Audio narration")
        case "rules": CheinCopy(zh: "玩法规则", en: "Gameplay rules")
        case "desc": CheinCopy(zh: "玩法看点", en: "Gameplay highlights")
        default: CheinCopy(zh: "玩法类别", en: "Gameplay category")
        }
    }

    static func errorEnglish(_ message: String) -> String {
        switch message {
        case "请填写玩法标题": "Enter a game mode title"
        case "请填写玩法看点": "Enter the game mode highlights"
        case "请选择至少一个玩法类别": "Choose at least one game category"
        case "请至少写一步玩法规则": "Write at least one step of game rules"
        case "请添加「玩法」并选一个玩法，这是节点体验的核心": "Add a \"Game mode\" and pick one. It's the core of the node experience"
        case "请填写问题和正确答案": "Enter the question and correct answer"
        case "请填写问题": "Enter a question"
        case "至少需要 2 个选项": "At least 2 options required"
        case "请设置正确答案": "Set the correct answer"
        case "请至少配置一种奖励": "Set up at least one reward"
        case "请选择优惠券": "Choose a coupon"
        case "勋章需同时上传图片和名称": "A badge needs both an image and a name"
        case "请上传音频文件": "Upload an audio file"
        case "请至少写一个时间节点": "Add at least one timeline point"
        case "请至少写 2 个选择": "Add at least 2 choices"
        default: message
        }
    }

    static func seeded(_ state: String) -> EditorDraft {
        guard ["draft", "rejected", "failed", "submitting", "review"].contains(state) else { return EditorDraft() }
        var draft = EditorDraft()
        draft.title = "门牌年份观察"
        // Prototype ensureSample → fromGame(g1): the game's own cover.
        draft.cover = EditorPictures.cover("game-detail-observation")
        draft.desc = "在建筑上找到指定细节并拍照"
        draft.cats = ["city"]
        draft.game = "qaShot"
        draft.materials = "手机"
        draft.q = "这座建筑的门牌上写着哪一年？"
        draft.a = "1926、一九二六"
        draft.shot = "在门牌前拍一张，门牌数字要清楚"
        draft.opts = [
            EditorOption(text: "1926 年", ok: true),
            EditorOption(text: "1937 年", ok: false),
            EditorOption(text: "1949 年", ok: false)
        ]
        draft.rules = [
            EditorRule(text: "到达节点后，先找到建筑正门的门牌"),
            EditorRule(text: "按题目提示完成「细节观察」"),
            EditorRule(text: "提交答案，拿到下一站的线索")
        ]
        draft.fbPass = true
        draft.fbPassText = "答对了！门牌上的年份就是第一条线索。"
        draft.rwMedal = true
        draft.medalName = "老城探秘者"
        draft.medalImg = EditorPictures.medal
        draft.join = "gps"
        draft.present = "inline"
        draft.modules = ["finish", "reward"]
        return draft
    }
}

extension EditorDraft {
    /// One of the author's own templates as the form (`l18LoadTemplate`): the reverse of `wire`.
    init(wire form: L18TemplateDraft) {
        self.init()
        title = form.title
        cover = form.cover
        desc = form.highlights
        cats = form.categories + form.categoryIDs.map { "cat:\($0)" }
        materials = form.materials
        minutes = form.minutes
        rules = form.rules.isEmpty ? [EditorRule()] : form.rules.map { EditorRule(text: $0) }
        modules = form.modules
        game = form.game
        present = form.present
        join = form.join
        scanReply = form.scanReply
        scanText = form.scanText
        q = form.question
        a = form.answer
        opts = form.options.isEmpty ? [EditorOption(), EditorOption()] : form.options.map { EditorOption(text: $0.text, ok: $0.correct) }
        qImg = form.questionImage
        qAudio = form.questionAudio
        shot = form.photoPrompt
        dc = form.dc
        bonus = form.bonus
        roll = form.roll
        tier = form.tier
        okText = form.passText
        badText = form.failText
        heads = form.heads
        tails = form.tails
        faces = form.faces
        cards = form.cards
        guess = form.guess
        fbPass = form.feedbackPass
        fbFail = form.feedbackFail
        fbPassText = form.feedbackPassText
        fbFailText = form.feedbackFailText
        beats = form.beats.isEmpty ? [EditorBeat()] : form.beats.map { EditorBeat(text: $0.text, tag: $0.tag, images: $0.images) }
        rwCoupon = form.rewardCoupon
        coupon = form.coupon
        rwMedal = form.rewardMedal
        medalImg = form.medalImage
        medalName = form.medalName
        medalStyle = form.medalStyle
        voice = form.voice
        tries = form.tries
        reveal = form.revealAnswer ? "yes" : "no"
        hint = form.hints
        hint1 = form.hint1
        hint2 = form.hint2
        hint3 = form.hint3
        tools = form.tools
        gameLocked = form.gameLocked
        gameTitle = form.gameTitle
        if !form.branch.isEmpty {
            branch = form.branch.map { (choice: L18TemplateBranchChoice) -> EditorBranchChoice in
                EditorBranchChoice(label: choice.label, ending: choice.ending, endingText: choice.endingText, optionID: choice.optionID,
                                   stepID: choice.stepID, outcome: choice.outcome)
            }
        }
        branchLead = form.branchLead
        keptBranchStart = form.branchStart.isEmpty ? nil : form.branchStart
    }
}

private struct EditorGame: Identifiable {
    var key: String
    var title: CheinCopy
    var sub: CheinCopy
    var group: CheinCopy
    var symbol: String
    var reason: CheinCopy? = nil
    var id: String { key }

    /// Prototype group tints (`.gi.qa` green, `.gi.logic` blue, `.gi.play` teal-green, `.gi.challenge` amber).
    var tint: Color {
        switch group.zh {
        case "推理": return CheinColor.accent
        case "挑战": return CheinColor.warning
        default: return CheinColor.success
        }
    }
}

private struct EditorGameTool: Identifiable {
    var key: String
    var title: CheinCopy
    var sub: CheinCopy
    var symbol: String
    var id: String { key }
}

private struct EditorModule: Identifiable {
    var key: String
    var title: CheinCopy
    var sub: CheinCopy
    var symbol: String
    var ink: Color
    var id: String { key }
}

private struct EditorCat {
    var key: String
    var title: CheinCopy
    var ink: Color
    /// The icon's key in `EditorPictures.cat` (a server category borrows the matching local one).
    var icon: String? = nil
}

private struct EditorChoiceOption: Identifiable {
    var key: String
    var title: CheinCopy
    var sub: CheinCopy?
    var id: String { key }
}

private struct EditorChoice {
    var title: CheinCopy
    var value: String
    var options: [EditorChoiceOption]
}

private enum EditorGames {
    static let tabs: [(title: CheinCopy, items: [EditorGame])] = {
        let all = ordered
        return [
            (CheinCopy(zh: "问答", en: "Q&A"), all.filter { $0.group.zh == "问答" }),
            (CheinCopy(zh: "推理", en: "Deduction"), all.filter { $0.group.zh == "推理" }),
            (CheinCopy(zh: "互动", en: "Social"), all.filter { $0.group.zh == "互动" }),
            (CheinCopy(zh: "挑战", en: "Challenge"), all.filter { $0.group.zh == "挑战" })
        ]
    }()

    static func find(_ key: String) -> EditorGame? { ordered.first { $0.key == key } }

    static func isQA(_ key: String) -> Bool { ["qaText", "qaPick", "pricePair", "blindTaste"].contains(key) }
    static func once(_ key: String) -> Bool { ["coin", "dice", "random", "note", "dailySign", "album", "profile", "branch"].contains(key) }

    static func feedback(_ key: String) -> [CheinCopy] {
        let first: CheinCopy
        switch key {
        case "qaPick": first = CheinCopy(zh: "玩家从选项里选一个", en: "Player picks one of the options")
        case "qaShot", "photoCheck": first = CheinCopy(zh: "玩家拍一张照片交上来", en: "Player takes a photo and submits it")
        case "qaText": first = CheinCopy(zh: "玩家打字作答", en: "Player types an answer")
        case "d20", "check": first = CheinCopy(zh: "玩家掷 D20", en: "Player rolls a D20")
        case "dice": first = CheinCopy(zh: "玩家掷骰子", en: "Player rolls the dice")
        default: first = CheinCopy(zh: "玩家完成这一关", en: "Player completes this level")
        }
        if once(key) {
            return [first, CheinCopy(zh: "做完就算完成", en: "Done means complete"), CheinCopy(zh: "玩家看到完成反馈，然后继续", en: "Player sees completion feedback, then continues")]
        }
        return [first, CheinCopy(zh: "达成就是成功，没达成就是失败", en: "Reaching it is a win; missing it is a loss"), CheinCopy(zh: "玩家看到成功或失败的反馈，然后继续", en: "Player sees success or failure feedback, then continues")]
    }

    static let tools: [EditorGameTool] = [
        EditorGameTool(key: "cost", title: CheinCopy(zh: "费用", en: "Fee"), sub: CheinCopy(zh: "成功时支付数值或物资，可设任选一组", en: "On success, pay a value or supplies; you can set one option group"), symbol: "yensign.circle"),
        EditorGameTool(key: "reward", title: CheinCopy(zh: "奖励", en: "Reward"), sub: CheinCopy(zh: "成功时获得物资，可设任选一组", en: "On success, gain supplies; you can set one option group"), symbol: "gift"),
        EditorGameTool(key: "clue", title: CheinCopy(zh: "线索", en: "Clues"), sub: CheinCopy(zh: "成功时获得线索，可设为全场公开", en: "On success, gain a clue; can be made public to everyone"), symbol: "flag"),
        EditorGameTool(key: "uses", title: CheinCopy(zh: "成功使用次数", en: "Successful uses"), sub: CheinCopy(zh: "限制成功次数及归属", en: "Limit success count and ownership"), symbol: "checkmark.circle"),
        EditorGameTool(key: "vote", title: CheinCopy(zh: "投票与投入", en: "Votes & stakes"), sub: CheinCopy(zh: "配置表决方式、方案和投入", en: "Set up voting method, options, and stakes"), symbol: "checklist"),
        EditorGameTool(key: "voice", title: CheinCopy(zh: "语音讲解", en: "Audio narration"), sub: CheinCopy(zh: "上传一段音频导览", en: "Upload an audio guide"), symbol: "play.circle"),
        EditorGameTool(key: "music", title: CheinCopy(zh: "背景音乐", en: "Background music"), sub: CheinCopy(zh: "玩法进行时循环播放", en: "Loops during gameplay"), symbol: "music.note")
    ]

    static func tool(_ key: String) -> EditorGameTool? { tools.first { $0.key == key } }

    static let modules: [EditorModule] = [
        EditorModule(key: "finish", title: CheinCopy(zh: "玩法", en: "Games"), sub: CheinCopy(zh: "选一个玩法，这是节点体验的核心", en: "Pick a game mode. It's the core of the stop experience"), symbol: "checkmark", ink: CheinPaper.leadWell),
        EditorModule(key: "reward", title: CheinCopy(zh: "完成奖励", en: "Completion reward"), sub: CheinCopy(zh: "优惠券 / 勋章", en: "Coupons / badges"), symbol: "gift", ink: CheinPaper.leadWell),
        EditorModule(key: "story", title: CheinCopy(zh: "剧情故事", en: "Story"), sub: CheinCopy(zh: "到达后的剧情", en: "Story after arrival"), symbol: "pencil", ink: CheinPaper.leadWell),
        EditorModule(key: "voice", title: CheinCopy(zh: "语音讲解", en: "Audio narration"), sub: CheinCopy(zh: "上传一段音频导览", en: "Upload an audio guide"), symbol: "play.fill", ink: CheinPaper.leadWell)
    ]

    static func module(_ key: String) -> EditorModule? { modules.first { $0.key == key } }

    static let cats: [EditorCat] = [
        EditorCat(key: "city", title: CheinCopy(zh: "城市探索", en: "City exploration"), ink: CheinColor.accent),
        EditorCat(key: "culture", title: CheinCopy(zh: "人文历史", en: "Culture and history"), ink: CheinColor.warning),
        EditorCat(key: "food", title: CheinCopy(zh: "美食烹饪", en: "Cooking"), ink: CheinColor.accent),
        EditorCat(key: "coffee", title: CheinCopy(zh: "咖啡茶饮", en: "Coffee and tea"), ink: CheinColor.warning),
        EditorCat(key: "photo", title: CheinCopy(zh: "摄影打卡", en: "Photography check-in"), ink: CheinColor.accent),
        EditorCat(key: "art", title: CheinCopy(zh: "艺术手作", en: "Art & crafts"), ink: CheinColor.accent),
        EditorCat(key: "sport", title: CheinCopy(zh: "运动健身", en: "Sports and fitness"), ink: CheinColor.success),
        EditorCat(key: "fun", title: CheinCopy(zh: "休闲娱乐", en: "Leisure and entertainment"), ink: CheinColor.warning),
        EditorCat(key: "family", title: CheinCopy(zh: "亲子家庭", en: "Families"), ink: CheinColor.accent),
        EditorCat(key: "pet", title: CheinCopy(zh: "萌宠", en: "Pets"), ink: CheinColor.warning),
        EditorCat(key: "stage", title: CheinCopy(zh: "演出剧场", en: "Theater"), ink: CheinColor.accent),
        EditorCat(key: "travel", title: CheinCopy(zh: "旅行", en: "Travel"), ink: CheinColor.accent),
        EditorCat(key: "tech", title: CheinCopy(zh: "科技数码", en: "Tech and gadgets"), ink: CheinColor.accent),
        EditorCat(key: "cloth", title: CheinCopy(zh: "穿搭", en: "Outfits"), ink: CheinColor.accent),
        EditorCat(key: "biz", title: CheinCopy(zh: "商业", en: "Commercial"), ink: CheinColor.textSecondary),
        EditorCat(key: "world", title: CheinCopy(zh: "城市漫游", en: "City Roam"), ink: CheinColor.success),
        EditorCat(key: "repair", title: CheinCopy(zh: "手工修复", en: "Handmade restoration"), ink: CheinColor.success),
        EditorCat(key: "other", title: CheinCopy(zh: "其他", en: "Other"), ink: CheinColor.textTertiary)
    ]

    /// Live: the server's categories (`cat:<id>` keys), loaded by the page; empty in the review host.
    static var serverCats: [EditorCat] = []
    static func cat(_ key: String) -> CheinCopy { (serverCats + cats).first { $0.key == key }?.title ?? CheinCopy(zh: key, en: key) }
    static func catInk(_ key: String) -> Color { (serverCats + cats).first { $0.key == key }?.ink ?? CheinColor.textSecondary }
    static func catIcon(_ key: String) -> String { (serverCats + cats).first { $0.key == key }?.icon ?? key }

    /// A server row as a category of this page: the icon and tint of the local one with the same name, else 其他.
    static func serverCat(id: Int, name: String) -> EditorCat {
        let local = cats.first { $0.title.zh == name } ?? cats[cats.count - 1]
        return EditorCat(key: "cat:\(id)", title: CheinCopy(zh: name, en: L18English.of(name)), ink: local.ink, icon: local.key)
    }

    static func coupon(_ key: String) -> (title: CheinCopy, sub: CheinCopy)? {
        switch key {
        case "c1": return (CheinCopy(zh: "满 50 减 10", en: "Spend 50, get 10 off"), CheinCopy(zh: "街角咖啡 · 节点完成奖励", en: "Corner cafe · stop completion reward"))
        case "c2": return (CheinCopy(zh: "饮品第二杯半价", en: "Second drink half price"), CheinCopy(zh: "老城茶馆 · 节点完成奖励", en: "Old town teahouse · stop completion reward"))
        case "c3": return (CheinCopy(zh: "全场 9 折券", en: "10% off coupon for the whole session"), CheinCopy(zh: "城瘾小铺 · 节点完成奖励", en: "Chein Shop · Stop completion rewards"))
        default: return nil
        }
    }

    /// Live: 时长 choices in minutes (`l18TemplateDurations`), loaded by the page.
    static var durations: [Int] = []
    static func minutes(_ count: Int) -> CheinCopy { CheinCopy(zh: "\(count) 分钟", en: cheinCount(count, "minute", "minutes")) }

    static func choice(_ kind: String, draft: EditorDraft) -> EditorChoice {
        switch kind {
        case "minutes":
            return EditorChoice(title: CheinCopy(zh: "时长", en: "Duration"), value: draft.minutes.map { (value: Int) -> String in String(value) } ?? "",
                                options: durations.map { (value: Int) -> EditorChoiceOption in EditorChoiceOption(key: String(value), title: minutes(value)) })
        case "present":
            return EditorChoice(title: CheinCopy(zh: "呈现方式", en: "Display style"), value: draft.present, options: [
                EditorChoiceOption(key: "inline", title: CheinCopy(zh: "内嵌故事流", en: "Embedded story feed")),
                EditorChoiceOption(key: "fullscreen", title: CheinCopy(zh: "整屏", en: "Full screen"))
            ])
        case "join":
            return EditorChoice(title: CheinCopy(zh: "参与方式", en: "How to participate"), value: draft.join, options: [
                EditorChoiceOption(key: "direct", title: CheinCopy(zh: "直接参与", en: "Join directly"), sub: CheinCopy(zh: "直接开始", en: "Start now")),
                EditorChoiceOption(key: "gps", title: CheinCopy(zh: "定位到达", en: "Arrive by location"), sub: CheinCopy(zh: "到达节点后开始", en: "Starts after reaching the stop")),
                EditorChoiceOption(key: "scan", title: CheinCopy(zh: "扫码参与", en: "Scan to join"), sub: CheinCopy(zh: "扫现场码后开始", en: "Starts after scanning the on-site code"))
            ])
        case "roll":
            return EditorChoice(title: CheinCopy(zh: "掷骰方式", en: "Dice method"), value: draft.roll, options: [
                EditorChoiceOption(key: "normal", title: CheinCopy(zh: "普通 · 掷一颗", en: "Normal · Roll one")),
                EditorChoiceOption(key: "advantage", title: CheinCopy(zh: "优势 · 两颗取高", en: "Advantage · Keep the higher of two dice")),
                EditorChoiceOption(key: "disadvantage", title: CheinCopy(zh: "劣势 · 两颗取低", en: "Disadvantage · Take lower of two"))
            ])
        case "tries":
            return EditorChoice(title: CheinCopy(zh: "次数上限", en: "Usage limit"), value: String(draft.tries), options: [
                EditorChoiceOption(key: "0", title: CheinCopy(zh: "不限次数", en: "Unlimited")),
                EditorChoiceOption(key: "1", title: CheinCopy(zh: "1 次", en: "1 time")),
                EditorChoiceOption(key: "2", title: CheinCopy(zh: "2 次", en: "2 times")),
                EditorChoiceOption(key: "3", title: CheinCopy(zh: "3 次", en: "3 times")),
                EditorChoiceOption(key: "5", title: CheinCopy(zh: "5 次", en: "5 times")),
                EditorChoiceOption(key: "10", title: CheinCopy(zh: "10 次", en: "10 times"))
            ])
        case "reveal":
            return EditorChoice(title: CheinCopy(zh: "次数用完后", en: "After uses run out"), value: draft.reveal, options: [
                EditorChoiceOption(key: "no", title: CheinCopy(zh: "不亮出答案", en: "Don't reveal the answer")),
                EditorChoiceOption(key: "yes", title: CheinCopy(zh: "亮出正确答案", en: "Reveal the correct answer"))
            ])
        case "medalStyle":
            return EditorChoice(title: CheinCopy(zh: "勋章样式", en: "Badge style"), value: draft.medalStyle, options: [
                EditorChoiceOption(key: "glow", title: CheinCopy(zh: "二维发光", en: "2D glow")),
                EditorChoiceOption(key: "enamel", title: CheinCopy(zh: "3D 珐琅", en: "3D enamel"))
            ])
        default:
            return EditorChoice(title: CheinCopy(zh: "选择优惠券", en: "Choose a coupon"), value: draft.coupon, options: ["c1", "c2", "c3"].compactMap { key in
                guard let item = coupon(key) else { return nil }
                return EditorChoiceOption(key: key, title: item.title, sub: item.sub)
            })
        }
    }

    private static let ordered: [EditorGame] = {
        func game(_ key: String, _ zh: String, _ en: String, _ szh: String, _ sen: String, _ group: String, _ gen: String, _ symbol: String) -> EditorGame {
            EditorGame(key: key, title: CheinCopy(zh: zh, en: en), sub: CheinCopy(zh: szh, en: sen), group: CheinCopy(zh: group, en: gen), symbol: symbol)
        }
        return [
            game("qaPick", "选项问答", "Multiple-choice quiz", "2-4 个选项里选一个", "Pick one of 2–4 options", "问答", "Q&A", "checkmark"),
            game("qaText", "文字问答", "Text Q&A", "出一道题，玩家打字作答", "Ask a question; players type their answers", "问答", "Q&A", "pencil"),
            game("pricePair", "图片选项", "Image options", "几张图里挑出正确的那张", "Pick the right one from several images", "问答", "Q&A", "photo"),
            game("blindTaste", "闭眼盲品", "Blind tasting", "闭眼尝一口，从几个选项里猜是什么", "Close your eyes, take a bite, and guess from a few options", "问答", "Q&A", "checkmark"),
            game("predict", "到期揭晓", "Revealed at expiry", "今天选一个，到期商家给答案", "Pick one today; the merchant gives the answer when it expires", "问答", "Q&A", "flag.fill"),
            game("branch", "分支剧情", "Branching story", "选一个选择，走向它的结局", "Pick a choice and reach its ending", "问答", "Q&A", "arrow.triangle.branch"),
            game("qaShot", "拍照打卡", "Photo check-in", "给一句提示词，玩家拍一张交上来", "Give a prompt; players take a photo and submit it", "问答", "Q&A", "camera.fill"),
            game("photoCheck", "拍照审核", "Photo review", "拍一张，写清要拍到什么，提交后等待判定", "Take a photo. Say what it should show, then wait for the verdict after submitting", "问答", "Q&A", "camera.fill"),
            game("objectCard", "拍物成卡", "Turn objects into cards", "拍下一件东西，生成一张能转着看的藏品卡", "Photograph an object to create a collectible card you can spin", "问答", "Q&A", "camera.fill"),
            game("coin", "抛硬币", "Coin flip", "正反面各配一句，抛完照做", "One line each for heads and tails. Do it after the flip", "互动", "Social", "circle.lefthalf.filled"),
            game("dice", "掷骰子", "Roll the dice", "掷到几就做第几件事", "Do whatever number you roll", "互动", "Social", "dice"),
            game("random", "翻卡", "Flip card", "一副卡池抽一张，翻开就是这一关的任务", "Draw one card from the deck; the card you flip is this stage's task", "互动", "Social", "rectangle.stack"),
            game("check", "D20 三档难度", "D20 three difficulty levels", "选简单、中等或困难，按角色属性加值", "Pick easy, medium, or hard; bonus by role stats", "挑战", "Challenge", "star"),
            game("d20", "D20 自定难度", "D20 custom difficulty", "自己定难度 DC 和加值，成败各写一句", "Set your own DC and bonus, with one line each for success and failure", "挑战", "Challenge", "star.circle"),
            game("sort", "排序", "Sort", "把几条按正确顺序排好", "Put several in the correct order", "推理", "Deduction", "list.number"),
            game("match", "连线", "Connect", "两列里一一配对", "Match them one-to-one across the two columns", "推理", "Deduction", "arrow.left.and.right"),
            game("classify", "分类", "Category", "每条归到对的那一类", "Put each into the right category", "推理", "Deduction", "square.grid.2x2"),
            game("barter", "以物换物", "Barter", "用手上的东西一步步换到目标", "Trade up step by step to the goal with what you have", "推理", "Deduction", "arrow.triangle.2.circlepath"),
            game("estimate", "猜数字", "Number guess", "猜一个数，按接近程度分档给分", "Guess a number; points are tiered by how close you are", "互动", "Social", "number"),
            game("hidden", "找东西", "Find things", "在你上传的图上点中藏起来的目标", "Tap the hidden target in the image you uploaded", "互动", "Social", "magnifyingglass"),
            game("profile", "角色建档", "Create role file", "设置问题，填写角色资料", "Set questions and fill in the role profile", "互动", "Social", "person"),
            game("mixer", "调音台", "Mixing console", "听出被静音的那一轨", "Hear the muted track", "互动", "Social", "slider.horizontal.3"),
            game("note", "一句留言", "A short message", "写一句话，留给下一个来这里的人", "Write a line for the next person who comes here", "互动", "Social", "text.bubble"),
            game("dailySign", "今日城市签", "Today's city fortune", "每天领一支签，领到就算完成", "Draw one fortune daily. Drawing it counts as done", "互动", "Social", "calendar"),
            game("album", "相册", "Photo library", "上传照片，翻阅一段回忆", "Upload photos and flip through a memory", "互动", "Social", "photo.on.rectangle"),
            game("steps", "计步挑战", "Step challenge", "以微信运动同步的步数为准", "Based on steps synced from WeChat Motion", "挑战", "Challenge", "figure.walk"),
            game("react", "变色就点", "Tap when it changes color", "屏幕一变色就点，比谁快", "Tap when the screen changes color. Fastest wins", "挑战", "Challenge", "hand.tap"),
            game("shake", "弹球", "Pinball", "倾斜手机，让球撞够手机边缘的次数", "Tilt your phone so the ball hits the phone's edge enough times", "挑战", "Challenge", "circle.circle"),
            game("quiet", "安静挑战", "Quiet challenge", "一直安静到时间到，响一下从头再来", "Silent until time is up, then rings once and starts over", "挑战", "Challenge", "speaker.slash"),
            game("compass", "罗盘指向", "Compass points", "把手机转向目标方位，对准保持几秒", "Turn your phone toward the target bearing and hold steady for a few seconds", "挑战", "Challenge", "location.north"),
            game("shout", "喊一嗓子", "Give a shout", "让这儿的声音够大，连续喊满几秒", "Make it loud here: keep shouting for several seconds", "挑战", "Challenge", "megaphone"),
            game("countdown", "倒计时", "Countdown", "一钟油，时间走它就退", "A pot of oil: as time burns, it recedes", "挑战", "Challenge", "timer"),
            game("stopwatch", "精准停表", "Precision stopwatch", "盲停在目标秒数上，差多少算多少", "Stop blind on the target seconds; the closer the better", "挑战", "Challenge", "stopwatch"),
            game("typeIn", "输入挑战", "Enter a challenge", "照着一行字打，超时或打错不算", "Type exactly what’s shown; timing out or typos don’t count", "挑战", "Challenge", "keyboard")
        ]
    }()
}

/// One lifted card in a long-press drag (prototype dnd.js `drag`).
private struct L18TplLift: Equatable {
    /// The bin is 86 pt tall, 14 pt off the bottom; the finger counts as over it 10 pt early.
    static let binHeight: CGFloat = CheinSpace.rowHeight + CheinSpace.titleToContent
    static let band: CGFloat = binHeight + CheinRadius.s + 2 + CheinRadius.xs + 2

    var group: String
    var key: String
    var from: Int
    var to: Int
    var dx: CGFloat = 0
    var dy: CGFloat = 0
    var hot = false
}

private struct L18TplSizeKey: PreferenceKey {
    static let defaultValue: [String: CGSize] = [:]
    static func reduce(value: inout [String: CGSize], nextValue: () -> [String: CGSize]) {
        value.merge(nextValue()) { _, latest in latest }
    }
}

/// A draggable slot: reports its size, follows the finger when lifted (scale 1.03, deep shadow, no animation),
/// and springs aside (prototype `.tt5-shift`, 0.32 s overshoot) when the lifted card passes it.
private struct L18TplSlotModifier: ViewModifier {
    var key: String
    var lifted: Bool
    var lift: L18TplLift?
    var shift: CGFloat

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { geo in
                    Color.clear.preference(key: L18TplSizeKey.self, value: [key: geo.size])
                }
            )
            .overlay {
                if lifted {
                    CheinRadius.continuous(CheinRadius.m)
                        .strokeBorder(CheinColor.textTertiary.opacity(0.5), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
            .scaleEffect(lifted ? 1.03 : 1)
            .shadow(color: CheinColor.ground.opacity(lifted ? 0.55 : 0), radius: lifted ? 22 : 0, y: lifted ? 18 : 0)
            .offset(x: lifted ? (lift?.dx ?? 0) : 0, y: lifted ? (lift?.dy ?? 0) : shift)
            .transaction { transaction in
                if lifted { transaction.animation = nil }
            }
            .animation(lifted ? nil : CheinMotion.pop, value: shift)
            .zIndex(lifted ? 1 : 0)
    }
}

private extension View {
    func l18TplSlot(key: String, lifted: Bool, lift: L18TplLift?, shift: CGFloat) -> some View {
        modifier(L18TplSlotModifier(key: key, lifted: lifted, lift: lift, shift: shift))
    }
}

/// Prototype `topic-template-in`: rise 10 pt from 0.97 scale and fade in on a spring.
private struct L18TplRise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .scaleEffect(shown || reduceMotion ? 1 : 0.97)
            .offset(y: shown || reduceMotion ? 0 : CheinRadius.xs + 2)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(CheinMotion.pop) { shown = true }
            }
    }
}

private extension AnyTransition {
    /// Insert: `topic-template-insert` (rise + 0.97 → 1). Remove: `topic-template-out` (slide 24 pt left and fade).
    static var l18TplInsert: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.97)).combined(with: .offset(y: CheinRadius.xs + 2)),
            removal: .opacity.combined(with: .offset(x: -CheinSpace.titleToContent))
        )
    }
}

fileprivate extension View {
    @ViewBuilder
    func l18TENumberPad() -> some View {
        #if os(iOS)
        keyboardType(.decimalPad)
        #else
        self
        #endif
    }
}

/// Bottom-bar button: white pill for the primary, grey for the rest; busy keeps the label and adds the spinner.
private struct L18TplBarButton: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    var title: CheinCopy
    var primary: Bool
    var busy: Bool
    var enabled: Bool
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy, enabled else { return }
            taps += 1
            action()
        } label: {
            HStack(spacing: 6) {
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if busy {
                    ProgressView()
                        .controlSize(.small)
                        .tint(primary ? CheinColor.primaryText : CheinColor.textPrimary)
                }
            }
            .foregroundStyle(primary ? CheinColor.primaryText : CheinColor.textPrimary)
            .padding(.horizontal, primary ? CheinRadius.xs : CheinSpace.side)
            .frame(maxWidth: primary || typeSize > .large ? .infinity : nil, minHeight: CheinSpace.cta)
            .background(primary ? CheinColor.primaryFill : CheinColor.secondaryFill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(L18PressStyle())
        .opacity(enabled ? 1 : 0.4)
        .disabled(!enabled)
        .cheinHaptic(.medium, trigger: taps)
        .accessibilityLabel(Text(title.text(lang)))
        .accessibilityValue(Text(busy ? CheinCopy(zh: "处理中", en: "In progress").text(lang) : ""))
    }
}

// MARK: - 玩法信息 (forms-1219g kit)

/// forms-1219g `W('template-editor')`: 玩法信息 for one station — name, type, rules, answer, points / hints — on the
/// form kit (f-empty · f-focused · f-filled · f-error · f-loading). Validation runs after each field's first blur;
/// 保存 stays disabled until the form is valid, then spins while it saves and hands the values back to the editor.
struct TemplateBasicsForm: View {
    struct Values: Equatable {
        var name = ""
        var kind: String?
        var rule = ""
        var answer = ""
        var points = ""
        var hints = ""
    }

    var state: String
    var station: CheinCopy
    var onSave: (Values) async -> Void
    @Environment(\.cheinLang) private var lang
    @State private var values: Values
    @State private var saving: Bool
    @State private var kindPicking = false
    @State private var saveTick = 0
    @FocusState private var nameFocused: Bool

    static let kinds: [CheinCopy] = [
        CheinCopy(zh: "解谜", en: "Puzzle"),
        CheinCopy(zh: "拍照", en: "Photo"),
        CheinCopy(zh: "AR 显形", en: "AR reveal"),
        CheinCopy(zh: "问答", en: "Quiz"),
        CheinCopy(zh: "D20 检定", en: "D20 check")
    ]

    static let nameRule = CheinFieldRule(minLength: 2, maxLength: 20)
    static let ruleRule = CheinFieldRule(minLength: 10, maxLength: 300, message: CheinCopy(zh: "至少 10 个字，玩家要能看懂怎么玩", en: "At least 10 characters so players can tell how to play"))
    static let answerRule = CheinFieldRule(maxLength: 20)
    static let digitsRule = CheinFieldRule(required: false, pattern: .digits)

    /// The prototype's per-state values (`st.v(filled, focused)`); f-error shortens 规则说明 to 找灯.
    static func seed(_ state: String) -> Values {
        switch state {
        case "f-focused":
            return Values(name: "信号塔")
        case "f-filled", "f-error", "f-loading":
            return Values(
                name: "信号塔灯谜",
                kind: "解谜",
                rule: state == "f-error" ? "找灯" : "找到塔下第三盏灯，把灯上的编号倒过来读，就是下一站的密码。",
                answer: "8031",
                points: "20",
                hints: "2"
            )
        default:
            return Values()
        }
    }

    init(state: String, station: CheinCopy, onSave: @escaping (Values) async -> Void) {
        self.state = state
        self.station = station
        self.onSave = onSave
        _values = State(initialValue: Self.seed(state))
        _saving = State(initialValue: state == "f-loading")
    }

    private var valid: Bool {
        Self.nameRule.isValid(values.name) && values.kind != nil && Self.ruleRule.isValid(values.rule)
            && Self.answerRule.isValid(values.answer) && Self.digitsRule.isValid(values.points) && Self.digitsRule.isValid(values.hints)
    }

    /// f-error opens with the 规则说明 message already showing; it clears once the text passes.
    private var ruleError: String? {
        guard state == "f-error" else { return nil }
        return Self.ruleRule.error(for: values.rule)?.text(lang)
    }

    private var kindLabel: String? {
        guard let kind = values.kind else { return nil }
        return Self.kinds.first { $0.zh == kind }?.text(lang) ?? kind
    }

    var body: some View {
        CheinFormPage(CheinCopy(zh: "玩法信息", en: "Game details").text(lang), subtitle: station.text(lang)) {
            CheinTextField(CheinCopy(zh: "玩法名称", en: "Game name").text(lang), text: $values.name, limit: 20, rule: Self.nameRule, focus: $nameFocused)
            CheinPickerField(CheinCopy(zh: "玩法类型", en: "Game type").text(lang), value: kindLabel) { kindPicking = true }
            CheinTextField(CheinCopy(zh: "规则说明", en: "How to play").text(lang), text: $values.rule, limit: 300, rule: Self.ruleRule, error: ruleError, multiline: true, submitLabel: .return)
            CheinTextField(
                CheinCopy(zh: "答案", en: "Answer").text(lang),
                text: $values.answer,
                helper: CheinCopy(zh: "玩家输入后自动核对，不区分大小写", en: "Checked as players type it, any letter case").text(lang),
                limit: 20,
                rule: Self.answerRule
            )
            CheinSplitFields {
                CheinTextField(CheinCopy(zh: "奖励分", en: "Points").text(lang), text: $values.points, rule: Self.digitsRule, keyboard: .number, compact: true)
                CheinTextField(CheinCopy(zh: "提示次数", en: "Hints").text(lang), text: $values.hints, rule: Self.digitsRule, keyboard: .number, compact: true)
            }
        } dock: {
            CheinCapsuleButton(CheinCopy(zh: "保存", en: "Save").text(lang), isLoading: saving, haptic: .success) { save() }
                .disabled(!valid)
        }
        .sheet(isPresented: $kindPicking) {
            CheinSearchSheet(
                title: CheinCopy(zh: "玩法类型", en: "Game type").text(lang),
                options: Self.kinds.map { CheinPickerOption(id: $0.zh, title: $0.text(lang)) },
                selectedID: values.kind,
                searchable: false
            ) { option in
                values.kind = option.id
            }
        }
        .task {
            // f-focused: the first field takes focus once the page has settled (retried while the bar animates).
            guard state == "f-focused" else { return }
            for _ in 0..<3 where !nameFocused {
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard !Task.isCancelled else { return }
                nameFocused = true
            }
        }
        .task(id: saveTick) {
            // The seeded f-loading only shows the spinner; a tap on 保存 runs the save.
            guard saveTick > 0, saving else { return }
            await onSave(values)
            saving = false
        }
    }

    private func save() {
        guard valid, !saving else { return }
        nameFocused = false
        saving = true
        saveTick += 1
    }
}

#Preview("template-editor") {
    TemplateEditorScreen(state: "normal")
}

#Preview("template-editor · f-empty") {
    NavigationStack { TemplateEditorScreen(state: "f-empty") }
}

#Preview("template-editor · f-focused") {
    NavigationStack { TemplateEditorScreen(state: "f-focused") }
}

#Preview("template-editor · f-filled") {
    NavigationStack { TemplateEditorScreen(state: "f-filled") }
}

#Preview("template-editor · f-error") {
    NavigationStack { TemplateEditorScreen(state: "f-error") }
}

#Preview("template-editor · f-loading") {
    NavigationStack { TemplateEditorScreen(state: "f-loading") }
}

#Preview("template-editor · load-access") {
    NavigationStack { TemplateEditorScreen(state: "load-access") }
}

#Preview("template-editor · load-invalid") {
    NavigationStack { TemplateEditorScreen(state: "load-invalid") }
}

#Preview("template-editor · load-op") {
    NavigationStack { TemplateEditorScreen(state: "load-op") }
}

private extension L18TemplateDraft {
    func locked(_ on: Bool, gameTitle: String) -> L18TemplateDraft {
        var copy = self
        copy.gameLocked = on
        copy.gameTitle = gameTitle
        return copy
    }

    func timed(_ minutes: Int?) -> L18TemplateDraft {
        var copy = self
        copy.minutes = minutes
        return copy
    }

    /// 分支剧情 parts, sent only with that game.
    func branched(lead: String, start: String, choices: [L18TemplateBranchChoice]) -> L18TemplateDraft {
        guard game == "branch" else { return self }
        var copy = self
        copy.branchLead = lead
        copy.branchStart = start
        copy.branch = choices
        return copy
    }
}
