import SwiftUI
import PhotosUI
import CheinDesign
import CheinRoute
import CheinAssets
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// System compose sheet for 新建帖文 (QA-066 / QA-028), drawn as the approved post editor (UI-3 12-22, threads.js
/// `th2-cmp`, views in U3PostEditor.swift). Cancel leading, 草稿箱 trailing, 发布 in the foot above the keyboard,
/// PhotosPicker for pictures, dirty-guard on cancel, live create through L06MessagesData.
/// Kit states: f-empty · f-focused · f-filled (= draft) · f-error · f-loading (= submitting) · failed · edit · drafts · drafts-empty;
/// samples only in previews.
@MainActor
struct PostComposeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cheinMe) private var me
    @Environment(\.cheinRootTab) private var rootTab
    @Environment(\.l06Presentation) private var presentation
    @EnvironmentObject private var session: L06Session
    let route: L06Route

    @State private var text = ""
    @State private var photos: [L06ComposePickedPhoto] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var audience: U3PostAudience = .everyone
    @State private var editing = false
    @State private var phase = "normal"
    @State private var signInResume: String?
    /// Whose text and pictures these are. A draft is saved, read and removed for this account only.
    @State private var owner: Int?
    @State private var status: String?
    @State private var confirmDiscard = false
    @State private var guideline: L06PostComposeGuideline?
    @State private var showGuideline = false
    @State private var submission: Task<Void, Never>?
    @State private var photoPickerPresented = false
    /// The page was filled once: draft, sample text, the photo request of 发照片.
    @State private var seeded = false
    /// V17: pictures are uploading (the only stage 取消 may stop; the publish write itself is never interrupted).
    @State private var uploading = false
    @State private var sheet: U3PostEditorSheet?
    /// 草稿箱 is pushed inside this sheet's own stack (system back), never a second sheet on the editor.
    @State private var draftsShown = false
    @State private var audiencePicker = false
    @State private var placePicker = false
    @State private var morePicker = false
    /// The last publish failed (threads.js `failed`): the red line under the bar with 重试.
    @State private var failed = false
    /// The lane's reason for the failure, shown in the failed line itself (发布失败：<reason>).
    @State private var failReason: String?
    /// QA-541: the post did not go out and it was not the network (a refusal with the server's sentence, or another).
    @State private var failKind: L06PostComposeFailure?
    /// A publish got no answer: this editor sends no second one (it would be a new post), it points to the Plaza.
    @State private var publishUnconfirmed = false
    /// The draft this editor came from (保存草稿 updates it; 不保存 and a published post remove it, and only it).
    @State private var desk = L06PostDraftDesk()
    /// Place, activity, topic and club: previews only until the publish call sends them.
    @State private var extras = U3PostExtras()
    /// The account's drafts as 草稿箱 lists them, newest first (read when the sheet opens and after each change).
    @State private var draftEntries: [U3PostDraftEntry] = []
    /// The pictures of a restored or picked draft, read away from the main thread.
    @State private var pictureLoad: L06DraftPictureLoad?
    /// The body was emptied after typing (or the f-error fixture): show 写点什么再发布 under it.
    @State private var emptyError = false
    @State private var bodyTouched = false
    @FocusState private var typing: Bool

    init(route: L06Route) {
        self.route = route
        _phase = State(initialValue: route.state == "signed-out" ? "signed-out" : "normal")
        _editing = State(initialValue: route.state == "edit" || (Int(route.params["edit"] ?? "") ?? 0) > 0)
    }

    private var liveData: (any L06MessagesData)? { L06Live.data }
    private var liveRegistered: Bool { liveData != nil }
    private var signedIn: Bool { liveData?.isSignedIn ?? (me != nil) }
    /// 0 = the sample pages, which have no account; nil = nobody is signed in, so nothing is saved.
    private var account: Int? { liveRegistered ? liveData?.accountID : 0 }
    private var dirty: Bool { L06PostComposeRules.isDirty(text: text, photoCount: photos.count) }
    /// The body of the post being edited as it was read; nil until it is (and for a new post).
    @State private var editOriginal: String?
    private var canPublish: Bool { L06PostComposeRules.canSubmit(text: text, photoCount: photos.count, editing: editing) }
    private var busy: Bool { phase == "submitting" }
    /// The prototype's kit states seed the form with its sample copy, only in the preview presentation.
    private var samples: Bool { presentation == .preview && !liveRegistered }
    private static let kitStates: Set<String> = ["f-empty", "f-focused", "f-filled", "f-error", "f-loading", "draft", "submitting", "failed", "drafts", "drafts-empty"]
    /// Controls the live publish call does not send (社群或话题, place, activity, club, club members): previews only.
    private var showsExtras: Bool { samples }
    private var layout: U3PostEditorLayout { .make(editing: editing, extras: showsExtras, failed: failed) }

    /// post.js `cmpCancel`: 保存草稿 / 不保存. The draft stays reachable from 草稿箱. `editing` is read when the
    /// list opens, so a later change of the page cannot turn 放弃 into 不保存.
    private var discardActions: [CheinPopupAction] {
        let editingNow: Bool = editing
        var list: [CheinPopupAction] = []
        if !editingNow {
            list.append(CheinPopupAction(CheinCopy(zh: "保存草稿", en: "Save draft").text(lang)) {
                if keepDraft() { closeComposer() }
            })
        }
        let dropTitle: CheinCopy = editingNow ? CheinCopy(zh: "放弃", en: "Discard") : CheinCopy(zh: "不保存", en: "Don't save")
        list.append(CheinPopupAction(dropTitle.text(lang), role: .destructive) {
            if !editingNow { dropDraft() }
            closeComposer()
        })
        return list
    }

    var body: some View {
        CheinNavigationRoot {
            content
                .navigationTitle(title.text(lang))
                .navigationBarTitleDisplayMode(.inline)
                // Pushed: 取消 (with its question) and 完成 are the ways out, never a second back beside them.
                .navigationBarBackButtonHidden(true) // native-ok: 取消 is the way out: it asks about unsaved words, and a second back beside it would skip the question
                // As `interactiveDismissDisabled` below for the sheet: an edge swipe never drops what was typed.
                .cheinSystemSwipeBack(dirty || busy ? false : nil)
                .navigationDestination(isPresented: $draftsShown) {
                    L06PostDraftsPage(entries: draftEntries, pick: pickDraft, remove: removeDraft)
                }
                .toolbar {
                    if L06PostComposeRules.showsCancel(phase: phase) {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) { requestCancel() }
                            .tint(CheinPaper.ink)
                            .disabled(busy && !uploading)
                            .accessibilityIdentifier("post-compose.cancel")
                            // The question opens at 取消 (anchored to its button, not the middle of the page).
                            // QA-564: the kit's list, a full-width sheet at the accessibility text sizes.
                            .cheinActions(
                                (editing ? CheinCopy(zh: "放弃这篇帖文？", en: "Discard this post?")
                                         : CheinCopy(zh: "要保存为草稿吗？", en: "Save as a draft?")).text(lang),
                                isPresented: $confirmDiscard,
                                actions: discardActions,
                                cancel: CheinCopy(zh: "继续编辑", en: "Keep editing").text(lang)
                            )
                    }
                    }
                    // threads.js `.th2-cbar .r`: 草稿箱 (not while editing) and ⋯ (only where it has entries).
                    // 发布 / 保存 is the capsule of the foot, standing on the keyboard.
                    if showsEditor, layout.drafts {
                        ToolbarItem(placement: .l06Trail) {
                            L06IconButton(systemName: "doc.text", label: CheinCopy(zh: "草稿箱", en: "Drafts")) { openDrafts() }
                                .disabled(busy)
                                .accessibilityIdentifier("post-compose.drafts")
                        }
                    }
                    if showsEditor, layout.more {
                        ToolbarItem(placement: .l06Trail) {
                            L06IconButton(systemName: "ellipsis", label: CheinCopy(zh: "更多", en: "More")) { morePicker = true }
                                .disabled(busy)
                                .accessibilityIdentifier("post-compose.more")
                                .cheinActions(isPresented: $morePicker, actions: moreActions)
                        }
                    }
                    if phase == "success" || phase == "review" {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(CheinCopy(zh: "完成", en: "Done").text(lang)) { closeComposer() }
                        }
                    }
                }
        }
        // No `cheinOwnsNavigation()` here: the lane around the page has the stack, its own in a sheet and the host's
        // after a push. A second stack inside a pushed page left the page under it on screen.
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(CheinColor.ground)
        .interactiveDismissDisabled(dirty || busy)
        .alert(
            CheinCopy(zh: "社区公约", en: "Community guidelines").text(lang),
            isPresented: $showGuideline
        ) {
            Button(CheinCopy(zh: "同意并发布", en: "Agree and post").text(lang)) {
                liveConfirm(accept: true)
            }
            Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) {
                liveData?.cancelPost()
                phase = "normal"
            }
        } message: {
            Text(guidelineMessage)
        }
        .photosPicker(
            isPresented: $photoPickerPresented,
            selection: $pickerItems,
            maxSelectionCount: max(1, L06PostComposeRules.remainingPhotoSlots(current: photos.count)),
            matching: .images
        )
        .onAppear {
            // Again on the way back from 草稿箱: only the account is checked then.
            if seeded { checkAccount() } else {
                seeded = true
                seed()
            }
        }
        .cheinResumesAfterSignIn($signInResume) { next in
            guard claim() else { return }
            phase = next
            restoreDraft()
        }
        .onDisappear {
            submission?.cancel()
            liveData?.cancelPost()
        }
        .onChange(of: pickerItems) { _, items in
            Task { await ingest(items) }
        }
        .onChange(of: text) { _, value in
            if value.count > L06PostComposeRules.maxBody {
                text = String(value.prefix(L06PostComposeRules.maxBody))
            }
        }
    }

    private var showsEditor: Bool { !["signed-out", "success", "review"].contains(phase) }

    @ViewBuilder
    private var content: some View {
        if phase == "signed-out" {
            // post.js signed-out: `ui.signedOut({ detail: '登录后分享你的城市故事' })` under the 取消 / 新建帖文 bar.
            ScrollView {
                L06StateBox(
                    icon: "person",
                    title: CheinCopy(zh: "登录后查看", en: "Sign in to view"),
                    detail: CheinCopy(zh: "登录后分享你的城市故事", en: "Sign in to share your city story"),
                    actionTitle: CheinCopy(zh: "登录", en: "Sign in")
                ) { session.go("login") }
                .accessibilityIdentifier("post-compose.signed-out")
            }
            // Reference post-compose@signed-out: the page ground under the box, not a black sheet.
            .background(CheinColor.ground.ignoresSafeArea())
        } else if phase == "success" || phase == "review" {
            done
        } else {
            editor
        }
    }

    /// threads.js `th2-cmp` (UI-3 12-22): the failed line under the bar; the rail (my avatar, the thread line, the
    /// small avatar) beside the column (name › 社群或话题, the growing text, pictures, chips, icon row); the foot with
    /// 帖子选项, who can see it, n/limit and 发布 stands on the keyboard. Cancel stays the system leading toolbar item.
    private var editor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if layout.failed {
                    U3PostFailedLine(reason: failReason, failure: failKind) { publish() }
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 6)
                }
                if let status {
                    Text(status)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 6)
                        .accessibilityIdentifier("post-compose.status")
                }
                HStack(alignment: .top, spacing: 10) {
                    U3PostEditorRail(avatarData: me?.avatarData, sample: samples)
                    column
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 10)
                .padding(.bottom, CheinSpace.side)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CheinColor.ground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            foot(typeSize.isAccessibilitySize ? U3PostFoot.Part.send : .all)
        }
        .cheinSheet(item: $sheet) { item in
            editorSheet(item)
        }
        .onChange(of: typing) { _, focused in
            // Inline validation after the first blur (FORMS-REVOLUT §3): an emptied body shows 写点什么再发布.
            if !focused, bodyTouched, L06PostComposeRules.trimmed(text).isEmpty { emptyError = true }
        }
        .onChange(of: text) { _, value in
            if !value.isEmpty { bodyTouched = true }
            if !L06PostComposeRules.trimmed(value).isEmpty { emptyError = false }
        }
    }

    private var column: some View {
        VStack(alignment: .leading, spacing: 0) {
            U3PostWhoRow(name: identityName, target: extras.targetTitle, showsTarget: layout.target) { sheet = .topic }
                .disabled(busy)
            TextField(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang), text: $text, prompt: Text.cheinPrompt(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang)), axis: .vertical)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textPrimary)
                .tint(CheinColor.textPrimary)
                .lineSpacing(4)
                .lineLimit(2...)
                .focused($typing)
                .frame(minHeight: CheinHit.minimum, alignment: .topLeading)
                .padding(.vertical, 2)
                .disabled(busy)
                .accessibilityLabel(Text(CheinCopy(zh: "帖文内容", en: "Post text").text(lang)))
                .accessibilityIdentifier("post-compose.body")
            if let bodyError {
                Text(bodyError)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("post-compose.body-error")
            }
            if layout.pictures, !photos.isEmpty {
                photoStrip
                    .padding(.top, CheinRadius.xs)
            }
            if showsExtras, !editing, !extras.isEmpty {
                chips
                    .padding(.top, 6)
            }
            if layout.icons {
                U3PostIconRow(
                    canAddPhoto: !busy && pictureLoad == nil && L06PostComposeRules.remainingPhotoSlots(current: photos.count) > 0,
                    showsMore: layout.moreIcon,
                    addPhoto: { photoPickerPresented = true },
                    placeShown: $placePicker,
                    placeActions: placeActions
                )
                .padding(.top, 6)
            }
            if typeSize.isAccessibilitySize, layout.options || layout.audience {
                foot(.choices)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func foot(_ part: U3PostFoot.Part) -> some View {
        U3PostFoot(
            part: part,
            layout: layout,
            audience: audience,
            count: text.count,
            canPublish: canPublish,
            busy: busy,
            audienceShown: $audiencePicker,
            audienceActions: audienceActions,
            publish: { publish() }
        )
    }

    /// The signed-in nickname; the sample 探索者 only on preview pages.
    private var identityName: String {
        let name = L06PostComposeRules.identityName(liveRegistered: liveRegistered, signedIn: signedIn, viewerName: liveData?.viewerName,
                                                    accountName: me?.nickname, preview: samples) ?? L06PostComposeRules.fallbackName
        // QA-562: an account without a name is Chein player on the English page.
        return name == L06PostComposeRules.fallbackName ? CheinCopy(zh: name, en: "Chein player").text(lang) : name
    }

    /// Inline body error: empty after the first blur (or the f-error fixture), or over the limit.
    private var bodyError: String? {
        if emptyError, L06PostComposeRules.trimmed(text).isEmpty {
            return CheinCopy(zh: "写点什么再发布", en: "Write something before posting").text(lang)
        }
        return nil
    }

    /// 谁可以看 (post.js `cmpVis`): the current choice carries ✓.
    private var audienceActions: [CheinPopupAction] {
        U3PostAudience.choices(extras: showsExtras, limited: liveData?.allowsLimitedAudience ?? true).map { choice in
            CheinPopupAction((choice == audience ? "✓ " : "") + choice.title.text(lang)) { audience = choice }
        }
    }

    /// 添加地点 (post.js `cmpPlace`), opened at the icon-row button.
    private var placeActions: [CheinPopupAction] {
        U3PostEditorSamples.places.map { place in
            CheinPopupAction(place) { extras.place = place }
        }
    }

    /// ⋯ (threads.js `asheet`): 添加地点, 关联活动, 发到俱乐部. 定时发布 is left out (nothing behind it in 1.0).
    private var moreActions: [CheinPopupAction] {
        guard showsExtras else { return [] }
        return [
            CheinPopupAction(CheinCopy(zh: "添加地点", en: "Add a place").text(lang)) {
                // The ⋯ sheet closes first; the place sheet opens after it (the kit's gate waits until it is gone).
                Task { @MainActor in
                    await CheinSystemPopupGate.closed()
                    placePicker = true
                }
            },
            // The same wait: a sheet presented while the ⋯ menu is still closing is dropped (QA-390).
            CheinPopupAction(CheinCopy(zh: "关联活动", en: "Link an event").text(lang)) {
                Task { @MainActor in
                    await CheinSystemPopupGate.closed()
                    sheet = .activity
                }
            },
            CheinPopupAction(CheinCopy(zh: "发到俱乐部", en: "Post to a club").text(lang)) {
                Task { @MainActor in
                    await CheinSystemPopupGate.closed()
                    sheet = .club
                }
            }
        ]
    }

    @ViewBuilder
    private func editorSheet(_ item: U3PostEditorSheet) -> some View {
        switch item {
        case .topic:
            U3PostTopicSheet(pick: { topic in
                extras.topic = topic
                sheet = nil
            }, close: { sheet = nil })
        case .activity:
            U3PostPickSheet(title: CheinCopy(zh: "选择活动", en: "Choose an event"), rows: U3PostPickSheet.activities(lang),
                            foot: CheinCopy(zh: "只显示你参加过或主办的活动", en: "Only events you joined or hosted"),
                            pick: { value in
                                extras.activity = value
                                sheet = nil
                            }, close: { sheet = nil })
        case .club:
            U3PostPickSheet(title: CheinCopy(zh: "发到俱乐部", en: "Post to a club"), rows: U3PostPickSheet.clubs(lang),
                            pick: { value in
                                extras.club = value
                                sheet = nil
                            }, close: { sheet = nil })
        }
    }

    // MARK: 草稿箱 (the account's drafts, newest first)

    private func openDrafts() {
        reloadDrafts()
        // QA-499: with the keyboard up, the system brings it back on the return without its height, and the foot with 发布
        // lies behind it. So it closes before the push (at once: `typing` alone only acts in the next update).
        typing = false
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
        draftsShown = true
    }

    /// The account's drafts; on preview pages without an account file, the samples (until the sample page changes them).
    private func reloadDrafts() {
        guard let owner else {
            draftEntries = []
            return
        }
        let stored = L06PostComposeDraftStore.entries(account: owner).map(U3PostDraftEntry.init(entry:))
        if samples, stored.isEmpty { return }
        draftEntries = stored
    }

    /// The draft comes into the editor. Other text in the editor is first kept as a draft of its own, so nothing is lost;
    /// when the editor already holds exactly this draft, nothing is written.
    private func pickDraft(_ id: String) {
        guard !busy, !editing else { return }
        if samples, let sample = draftEntries.first(where: { $0.id == id }), sample.sample {
            text = sample.text
            photos = []
            if sample.pictures > 0, let picture = L06ComposePickedPhoto.sample("fe-night.jpg") { photos = [picture] }
            if id == U3PostEditorSamples.drafts.first?.id { extras.place = U3PostEditorSamples.place }
            settlePick()
            return
        }
        guard let owner else { return }
        settlePictures()
        switch desk.pick(id, text: text, images: photos.map(\.upload), account: owner) {
        case .same:
            draftsShown = false
        case .open:
            guard let entry = L06PostComposeDraftStore.entry(id, account: owner) else {
                draftsShown = false
                return
            }
            text = entry.text
            photos = []
            loadPictures(of: entry, owner: owner)
            settlePick()
        case .gone:
            reloadDrafts()
        case .full:
            refuseDraft(.full)
        case .failed:
            refuseDraft(.failed)
        }
    }

    private func settlePick() {
        failed = false
        failReason = nil
        failKind = nil
        status = nil
        draftsShown = false
    }

    /// The trash button: only its own row goes.
    private func removeDraft(_ id: String) {
        // A draft that is just opening gets its pictures first, so its text never stays without them.
        settlePictures()
        if let owner, !(samples && draftEntries.first(where: { $0.id == id })?.sample == true) {
            desk.remove(id, account: owner)
        }
        withAnimation(CheinMotion.pop) { draftEntries.removeAll { $0.id == id } }
        session.bump(.light)
    }

    /// 草稿已满 or 草稿保存失败 in the status line; the text stays in the editor.
    private func refuseDraft(_ reason: L06PostComposeDraftStore.Saved) {
        status = (reason == .full ? CheinCopy(zh: "草稿已满", en: "Drafts are full")
                                  : CheinCopy(zh: "草稿保存失败", en: "Couldn't save the draft")).text(lang)
        session.bump(.warning)
        draftsShown = false
    }

    // MARK: Pictures and chips

    /// post.js `.channel-pics`: 104 × 138 pictures in a row that scrolls sideways, each with its remove button.
    private var photoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: CheinRadius.xs) {
                ForEach(photos) { photo in
                    photoTile(photo)
                }
            }
        }
        .scrollClipDisabled()
    }

    private func photoTile(_ photo: L06ComposePickedPhoto) -> some View {
        photo.image
            .resizable()
            .scaledToFill()
            .frame(width: 104, height: 138)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .overlay(alignment: .topTrailing) {
                L06ComposeRemoveButton(label: CheinCopy(zh: "删除这张图片", en: "Remove this photo"), filled: true) {
                    withAnimation(CheinMotion.pop) { photos.removeAll { $0.id == photo.id } }
                }
                .disabled(busy)
                .offset(x: 6, y: -6)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "已选图片", en: "Selected photo").text(lang)))
    }

    /// post.js `.channel-chips`: place, activity, topic and club, each with its clear button.
    private var chips: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { chipViews }
            VStack(alignment: .leading, spacing: 0) { chipViews }
        }
    }

    private var chipViews: some View {
        ForEach(U3PostExtraKind.allCases) { kind in
            let label = extraLabel(kind)
            if !label.isEmpty {
                U3PostChip(kind: kind, label: label, open: { openExtra(kind) }, clear: { clearExtra(kind) })
                    .disabled(busy)
            }
        }
    }

    private func extraLabel(_ kind: U3PostExtraKind) -> String {
        switch kind {
        case .place: return extras.place
        case .activity: return extras.activity
        case .topic: return extras.topic.replacingOccurrences(of: "#", with: "")
        case .club: return extras.club
        }
    }

    private func openExtra(_ kind: U3PostExtraKind) {
        switch kind {
        case .place: placePicker = true
        case .activity: sheet = .activity
        case .topic: sheet = .topic
        case .club: sheet = .club
        }
    }

    private func clearExtra(_ kind: U3PostExtraKind) {
        withAnimation(CheinMotion.pop) {
            switch kind {
            case .place: extras.place = ""
            case .activity: extras.activity = ""
            case .topic: extras.topic = ""
            case .club: extras.club = ""
            }
        }
    }

    /// 保存草稿: updates the draft the editor came from, else adds one. False, with the reason on the page, when it was not kept.
    private func keepDraft() -> Bool {
        settlePictures()
        guard let owner else {
            refuseDraft(.failed)
            return false
        }
        let saved = desk.keep(text: text, images: photos.map(\.upload), account: owner)
        if case .saved = saved { return true }
        refuseDraft(saved)
        return false
    }

    /// 不保存 / published: only the draft the editor came from goes.
    private func dropDraft() {
        guard let owner else { return }
        desk.leave(account: owner)
    }

    /// The signed-in account takes the page. What another account wrote is kept as that account's draft and leaves the
    /// page. False when the page closes, because it was editing the other account's post.
    private func claim() -> Bool {
        let now = account
        let before = owner
        owner = now
        guard let before, before != now else { return true }
        if editing {
            closeComposer()
            return false
        }
        settlePictures()
        desk.handOver(text: text, images: photos.map(\.upload), account: before)
        composeAgain()
        audience = .everyone
        guideline = nil
        return true
    }

    /// V17: the newest draft comes back in a fresh composer (never into an edit).
    private func restoreDraft() {
        guard !editing, phase == "normal", text.isEmpty, photos.isEmpty, let owner,
              let entry = desk.restore(account: owner) else { return }
        text = entry.text
        loadPictures(of: entry, owner: owner)
        status = CheinCopy(zh: "已恢复上次保存的草稿", en: "Restored your saved draft").text(lang)
    }

    /// The text comes at once; the pictures are read off the main thread, so typing is never held up.
    private func loadPictures(of entry: L06PostComposeDraftStore.Entry, owner: Int) {
        pictureLoad?.task.cancel()
        pictureLoad = nil
        guard entry.pictures > 0 else { return }
        let id = entry.id
        let task = Task { @MainActor in
            let images = await Task.detached(priority: .userInitiated) {
                L06PostComposeDraftStore.draft(id, account: owner)?.images ?? []
            }.value
            guard !Task.isCancelled, pictureLoad?.id == id else { return }
            pictureLoad = nil
            photos = Array((images.map { L06ComposePickedPhoto(upload: $0) } + photos).prefix(L06PostComposeRules.maxPhotos))
        }
        pictureLoad = L06DraftPictureLoad(id: id, owner: owner, task: task)
    }

    /// A save, pick, publish or 取消 before the pictures arrived reads them at once, so the editor never stores or
    /// sends the draft without them.
    private func settlePictures() {
        guard let load = pictureLoad else { return }
        load.task.cancel()
        pictureLoad = nil
        let images = L06PostComposeDraftStore.draft(load.id, account: load.owner)?.images ?? []
        photos = Array((images.map { L06ComposePickedPhoto(upload: $0) } + photos).prefix(L06PostComposeRules.maxPhotos))
    }

    private var done: some View {
        let review = phase == "review"
        let copy = L06PostComposeRules.doneCopy(underReview: review)
        return ContentUnavailableView {
            Label(copy.title.text(lang), systemImage: review ? "clock" : "checkmark.circle")
        } description: {
            Text(copy.detail.text(lang))
        } actions: {
            Button(L06PostComposeRules.visitFeed.text(lang)) { goFeed() }
                .buttonStyle(.cheinPrimary)
            Button(L06PostComposeRules.postAgain.text(lang)) { composeAgain() }
                .buttonStyle(.cheinSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CheinColor.ground.ignoresSafeArea())
    }

    private var title: CheinCopy {
        if phase == "review" { return CheinCopy(zh: "已提交", en: "Submitted") }
        if phase == "success" { return CheinCopy(zh: "已发布", en: "Published") }
        return U3PostEditorLayout.title(editing: editing)
    }

    private var guidelineMessage: String {
        guard let guideline else { return "" }
        if guideline.text.isEmpty {
            return CheinCopy(zh: "发布前请阅读并同意社区公约（第 \(guideline.id) 版）。", en: "Read and agree to the community guidelines (version \(guideline.id)) before posting.").text(lang)
        }
        return guideline.text
    }

    /// Only choices the live call sends are offered there (`U3PostAudience.choices`); club members never leave a preview.
    private var liveVisibility: L06PostComposeVisibility { audience.live }

    /// False when nobody is signed in, or the page closes with the other account's post.
    @discardableResult
    private func checkAccount() -> Bool {
        guard liveRegistered else { return true }
        guard signedIn else {
            phase = "signed-out"
            return false
        }
        return claim()
    }

    private func seed() {
        if liveRegistered {
            guard checkAccount() else { return }
            if let raw = route.params["edit"], let id = Int(raw), id > 0, let data = liveData {
                editing = true
                seedLiveEdit(id, data: data)
            }
        } else if route.state == "signed-out" {
            phase = "signed-out"
            return
        } else {
            owner = account
        }
        if samples { draftEntries = U3PostEditorSamples.drafts }
        // The prototype maps draft → f-filled and submitting → f-loading; those two only seed samples in previews.
        if Self.kitStates.contains(route.state), route.state.hasPrefix("f-") || samples {
            seedKitState(route.state)
            return
        }
        if samples, editing, text.isEmpty {
            // post.js edit: the post's own text, on the preview page only.
            text = Self.sampleBody.text(lang)
        }
        restoreDraft()
        if route.params["photo"] == "1", photos.isEmpty {
            photoPickerPresented = true
        }
        if phase == "normal" {
            typing = true
        }
    }

    /// forms-1219g post-compose spec: f-focused = "今晚老码头" with the keyboard up; f-filled / draft = the full body and
    /// one photo; f-error = the empty body with its inline error; f-loading / submitting = filled, 发布 spinning.
    private func seedKitState(_ state: String) {
        let filled = ["f-filled", "draft", "f-loading", "submitting", "failed"].contains(state)
        if samples {
            if state == "f-focused" {
                text = CheinCopy(zh: "今晚老码头", en: "Tonight at the Old Dock").text(lang)
            } else if filled {
                text = Self.sampleBody.text(lang)
                if let sample = L06ComposePickedPhoto.sample("fe-night.jpg") { photos = [sample] }
            }
            // post.js draft: the sample draft also carries its place (老码头).
            if state == "draft" { extras.place = U3PostEditorSamples.place }
            if state == "f-loading" || state == "submitting" { phase = "submitting" }
            // threads.js failed: the filled post with the failed line under the bar.
            if state == "failed" {
                failed = true
                failReason = nil
                failKind = nil
            }
            // The open 草稿箱 (picture run states `drafts`: the two sample rows; `drafts-empty`: 还没有草稿).
            if state == "drafts" || state == "drafts-empty" {
                draftEntries = state == "drafts" ? U3PostEditorSamples.drafts : []
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    draftsShown = true
                }
            }
        }
        if state == "f-error" {
            text = ""
            emptyError = true
        }
        if state == "f-focused" {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                typing = true
            }
        }
    }

    private static let sampleBody = CheinCopy(zh: "今晚老码头的灯谜终于解开了，第 3 站的提示藏在路灯编号里。", en: "Finally cracked tonight's lantern riddle at the Old Dock: the stop 3 hint hides in the lamp-post numbers.")

    private func seedLiveEdit(_ id: Int, data: any L06MessagesData) {
        Task { @MainActor in
            switch await data.editablePost(id: id) {
            case .loaded(let body):
                if text.isEmpty { text = body }
                editOriginal = body
            case .loading:
                break
            case .empty, .failed:
                status = CheinCopy(zh: "帖文加载失败", en: "Couldn't load this post").text(lang)
                closeComposer()
            }
        }
    }

    /// 再发一条: a fresh composer on the same page (proto `cmpAgain`).
    private func composeAgain() {
        pictureLoad?.task.cancel()
        pictureLoad = nil
        text = ""
        photos = []
        pickerItems = []
        emptyError = false
        bodyTouched = false
        status = nil
        failed = false
        failReason = nil
        failKind = nil
        extras = U3PostExtras()
        desk.detach()
        phase = "normal"
    }

    private func requestCancel() {
        settlePictures()
        if uploading {
            // V17: stop the picture upload; the text and pictures stay in the composer.
            submission?.cancel()
            submission = nil
            liveData?.cancelPost()
            uploading = false
            phase = "normal"
            status = CheinCopy(zh: "已取消上传，内容已保留", en: "Upload canceled. Your post is still here.").text(lang)
            return
        }
        guard !busy else { return }
        switch L06PostComposeRules.cancelDecision(dirty: dirty, editing: editing, changed: L06PostComposeRules.editChanged(text: text, original: editOriginal)) {
        case .close:
            closeComposer()
        case .confirmDiscard:
            confirmDiscard = true
        }
    }

    private func closeComposer() {
        submission?.cancel()
        liveData?.cancelPost()
        // QA-151: close exactly one level. Pushed from a club (or shown as the square's sheet) the composer is the
        // lane root: `dismiss` pops / closes it, and the old extra `session.back()` then ran `exitRoute()` and
        // popped the club page under it too. Inside the lane's own stack only the lane pops.
        if session.stack.count > 1 {
            session.back()
        } else if isPresented {
            dismiss()
        } else {
            session.back()
        }
    }

    private func ingest(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        var next = photos
        for item in items {
            guard next.count < L06PostComposeRules.maxPhotos else { break }
            let raw: Data? = try? await item.loadTransferable(type: Data.self)
            guard let raw, let upload = L06PostComposeRules.uploadImage(from: raw) else { continue }
            next.append(L06ComposePickedPhoto(upload: upload))
        }
        photos = next
        pickerItems = []
    }

    private func publish() {
        guard !busy else { return }
        settlePictures()
        guard canPublish else {
            if L06PostComposeRules.trimmed(text).isEmpty { emptyError = true }
            session.bump(.warning)
            return
        }
        if liveRegistered {
            livePublish()
            return
        }
        previewPublish()
    }

    private func previewPublish() {
        typing = false
        failed = false
        failReason = nil
        failKind = nil
        phase = "submitting"
        submission?.cancel()
        submission = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, phase == "submitting" else { return }
            submission = nil
            phase = "success"
        }
    }

    private func livePublish() {
        guard let data = liveData else { return }
        guard !publishUnconfirmed else {
            status = Self.unconfirmedLine.text(lang)
            return
        }
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        typing = false
        phase = "submitting"
        status = nil
        failed = false
        failReason = nil
        failKind = nil
        let editID: Int? = editing ? route.params["edit"].flatMap { Int($0) } : nil
        let images = photos.map(\.upload)
        let visibility = liveVisibility
        submission?.cancel()
        uploading = !images.isEmpty
        submission = Task { @MainActor in
            let prepared = await data.preparePost(body: body, visibility: visibility, editingPostID: editID, images: images) { started, total in
                // V17: per-picture progress in the status line while uploadOSS runs.
                guard phase == "submitting" else { return }
                status = CheinCopy(zh: "正在上传图片 \(started)/\(total)…", en: "Uploading photo \(started) of \(total)…").text(lang)
            }
            uploading = false
            guard !Task.isCancelled, phase == "submitting" else { return }
            submission = nil
            if case .ready = prepared { status = nil }
            switch prepared {
            case .ready(let next):
                if let next {
                    guideline = next
                    phase = "normal"
                    showGuideline = true
                } else {
                    liveConfirm(accept: true)
                }
            case .signedOut:
                signInResume = "normal"
                phase = "signed-out"
            case .unavailable:
                phase = "normal"
                status = CheinCopy(zh: "暂时无法发帖", en: "Posting isn't available right now").text(lang)
            case .invalid:
                phase = "normal"
                status = CheinCopy(zh: "帖文内容不符合发布要求", en: "This post doesn't meet the posting requirements").text(lang)
            case .failed(let message):
                phase = "normal"
                // threads.js failed line with 重试, in the page's own words (U3PostEditorLayout.failedText). The post
                // stays in the editor.
                failed = true
                failKind = L06PostComposeFailure(message: message)
                failReason = (message.isEmpty || failKind != nil) ? nil : message
                status = nil
            }
        }
    }

    private func liveConfirm(accept: Bool) {
        guard let data = liveData else { return }
        phase = "submitting"
        submission?.cancel()
        let wasEditing = editing
        submission = Task { @MainActor in
            let result = await data.confirmPost(acceptGuideline: accept)
            guard !Task.isCancelled else { return }
            submission = nil
            switch result {
            case .published, .underReview:
                if !wasEditing {
                    dropDraft()
                    // The post is out: nothing is left to keep, so the done page neither asks to save it as a draft
                    // nor blocks the swipe down.
                    text = ""
                    photos = []
                }
                if wasEditing {
                    closeComposer()
                    return
                }
                if case .underReview = result { phase = "review" } else { phase = "success" }
            case .signedOut:
                signInResume = "normal"
                phase = "signed-out"
            case .unavailable:
                phase = "normal"
                status = CheinCopy(zh: "暂时无法发帖", en: "Posting isn't available right now").text(lang)
            case .stale:
                phase = "normal"
                status = CheinCopy(zh: "内容有更新，请重新发布", en: "Something changed. Please post again.").text(lang)
            case .unconfirmed:
                // No answer is neither failed nor done: no 重试 (it would be a second post), the text stays.
                phase = "normal"
                failed = false
                failReason = nil
                failKind = nil
                publishUnconfirmed = true
                status = Self.unconfirmedLine.text(lang)
            case .failed(let message):
                phase = "normal"
                // threads.js failed line with 重试, in the page's own words (U3PostEditorLayout.failedText). The post
                // stays in the editor.
                failed = true
                failKind = L06PostComposeFailure(message: message)
                failReason = (message.isEmpty || failKind != nil) ? nil : message
                status = nil
            }
        }
    }

    private static let unconfirmedLine = CheinCopy(zh: "暂时无法确认是否已发布，请先到广场查看",
                                                   en: "We couldn't confirm the post. Check the Plaza first.")

    private func goFeed() {
        let message = L06PostComposeRules.feedArrival(phase: phase)
        closeComposer()
        if let rootTab {
            rootTab("post-feed", nil, message)
        } else {
            session.go("post-feed")
        }
    }
}

/// 草稿箱 (audit 5), pushed inside the editor's own `NavigationStack`: the system back returns to the editor. The rows
/// and the empty box are those of the approved drafts sheet (post.js `drafts`).
struct L06PostDraftsPage: View {
    let entries: [U3PostDraftEntry]
    let pick: (String) -> Void
    let remove: (String) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView {
            Group {
                if entries.isEmpty {
                    L06StateBox(icon: "tray", title: CheinCopy(zh: "还没有草稿", en: "No drafts yet"))
                        .frame(maxWidth: .infinity)
                        .transition(.opacity)
                } else {
                    VStack(spacing: 0) {
                        ForEach(entries) { entry in
                            row(entry)
                                .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .leading).combined(with: .opacity)))
                        }
                    }
                }
            }
            .padding(.bottom, CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(CheinColor.sheet.ignoresSafeArea())
        .navigationTitle(CheinCopy(zh: "草稿箱", en: "Drafts").text(lang))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("post-compose.drafts-sheet")
    }

    private func row(_ entry: U3PostDraftEntry) -> some View {
        HStack(spacing: CheinRadius.s) {
            Button { pick(entry.id) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.text)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    let detail = entry.detail(lang)
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(L06PressStyle())
            .accessibilityIdentifier("post-compose.draft-row")
            L06IconButton(systemName: "trash", label: CheinCopy(zh: "删除草稿", en: "Delete draft"), glass: true) { remove(entry.id) }
                .accessibilityIdentifier("post-compose.draft-delete")
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 10)
    }
}

/// The remove button of a picture or a chip (post.js `.channel-x` / `.cx`): a small mark in a 44 pt target.
struct L06ComposeRemoveButton: View {
    let label: CheinCopy
    /// A picture's button sits on the photo: white mark on a dark disc. A chip's is a grey mark.
    let filled: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.chein(.caption, weight: .bold))
                .imageScale(.small)
                .foregroundStyle(filled ? Color.white : CheinColor.textTertiary)
                .frame(width: 22, height: 22)
                .background {
                    if filled { Circle().fill(Color.black.opacity(0.6)) }
                }
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L06PressStyle())
        .accessibilityLabel(Text(label.text(lang)))
    }
}

/// The pictures of one draft on their way into the editor.
private struct L06DraftPictureLoad {
    let id: String
    let owner: Int
    let task: Task<Void, Never>
}

private struct L06ComposePickedPhoto: Identifiable {
    let id = UUID()
    let upload: L06PostComposeImage

    /// A bundled prototype picture as a picked photo (preview fixtures only).
    static func sample(_ path: String) -> L06ComposePickedPhoto? {
        #if canImport(UIKit)
        guard let image = CheinAssets.uiImage(path), let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        return L06ComposePickedPhoto(upload: L06PostComposeImage(data: data, mimeType: "image/jpeg"))
        #else
        return nil
        #endif
    }

    var image: Image {
        #if canImport(UIKit)
        if let ui = UIImage(data: upload.data) { return Image(uiImage: ui) }
        #elseif canImport(AppKit)
        if let ns = NSImage(data: upload.data) { return Image(nsImage: ns) }
        #endif
        return Image(systemName: "photo")
    }
}
