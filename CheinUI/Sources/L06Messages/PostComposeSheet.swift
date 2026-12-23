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
/// Kit states: f-empty · f-focused · f-filled (= draft) · f-error · f-loading (= submitting) · failed · edit · drafts;
/// samples only in previews.
@MainActor
struct PostComposeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented
    @Environment(\.cheinLang) private var lang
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
    /// V17: pictures are uploading (the only stage 取消 may stop; the publish write itself is never interrupted).
    @State private var uploading = false
    @State private var sheet: U3PostEditorSheet?
    @State private var audiencePicker = false
    @State private var placePicker = false
    @State private var morePicker = false
    /// The last publish failed (threads.js `failed`): the red line under the bar with 重试.
    @State private var failed = false
    /// The lane's reason for the failure, shown in the failed line itself (发布失败：<reason>).
    @State private var failReason: String?
    /// Whether the stored draft is the text in this editor (only then 不保存 / a published post remove it).
    @State private var draftLink = U3PostDraftLink()
    /// Place, activity, topic and club: previews only until the publish call sends them.
    @State private var extras = U3PostExtras()
    /// The sample draft of the preview 草稿箱 (removed with its trash button).
    @State private var sampleDraftShown = true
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
    private var canPublish: Bool { L06PostComposeRules.canSubmit(text: text, photoCount: photos.count, editing: editing) }
    private var busy: Bool { phase == "submitting" }
    /// The prototype's kit states seed the form with its sample copy, only in the preview presentation.
    private var samples: Bool { presentation == .preview && !liveRegistered }
    private static let kitStates: Set<String> = ["f-empty", "f-focused", "f-filled", "f-error", "f-loading", "draft", "submitting", "failed", "drafts"]
    /// Controls the live publish call does not send (社群或话题, place, activity, club, club members): previews only.
    private var showsExtras: Bool { samples }
    private var layout: U3PostEditorLayout { .make(editing: editing, extras: showsExtras, failed: failed) }

    var body: some View {
        CheinNavigationRoot {
            content
                .navigationTitle(title.text(lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) { requestCancel() }
                            .tint(CheinPaper.ink)
                            .disabled(busy && !uploading)
                            .accessibilityIdentifier("post-compose.cancel")
                            // The question opens at 取消 (anchored to its button, not the middle of the page).
                            .confirmationDialog(
                                (editing ? CheinCopy(zh: "放弃这篇帖文？", en: "Discard this post?")
                                         : CheinCopy(zh: "要保存为草稿吗？", en: "Save as a draft?")).text(lang),
                                isPresented: $confirmDiscard,
                                titleVisibility: .visible
                            ) {
                                // post.js `cmpCancel`: 保存草稿 / 不保存. The draft stays reachable from 草稿箱.
                                if !editing {
                                    Button(CheinCopy(zh: "保存草稿", en: "Save draft").text(lang)) {
                                        if keepDraft() { closeComposer() }
                                    }
                                    .accessibilityIdentifier("post-compose.save-draft")
                                }
                                Button((editing ? CheinCopy(zh: "放弃", en: "Discard") : CheinCopy(zh: "不保存", en: "Don't save")).text(lang), role: .destructive) {
                                    if !editing { dropDraft() }
                                    closeComposer()
                                }
                                Button(CheinCopy(zh: "继续编辑", en: "Keep editing").text(lang), role: .cancel) {}
                            }
                    }
                    // threads.js `.th2-cbar .r`: 草稿箱 (not while editing) and ⋯ (only where it has entries).
                    // 发布 / 保存 is the capsule of the foot, standing on the keyboard.
                    if showsEditor, layout.drafts {
                        ToolbarItem(placement: .l06Trail) {
                            L06IconButton(systemName: "tray", label: CheinCopy(zh: "草稿箱", en: "Drafts")) { sheet = .drafts }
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
        .cheinOwnsNavigation()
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
        .onAppear(perform: seed)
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
                    U3PostFailedLine(reason: failReason) { publish() }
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
            U3PostFoot(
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
            TextField(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang), text: $text, axis: .vertical)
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
            if layout.editNote {
                Text(CheinCopy(zh: "只能修改正文", en: "Only the text can be edited").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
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
                    canAddPhoto: !busy && L06PostComposeRules.remainingPhotoSlots(current: photos.count) > 0,
                    showsMore: layout.moreIcon,
                    addPhoto: { photoPickerPresented = true },
                    placeShown: $placePicker,
                    placeActions: placeActions
                )
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The signed-in nickname; the sample 探索者 only on preview pages.
    private var identityName: String {
        L06PostComposeRules.identityName(liveRegistered: liveRegistered, signedIn: signedIn, viewerName: liveData?.viewerName,
                                         accountName: me?.nickname, preview: samples) ?? L06PostComposeRules.fallbackName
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
        U3PostAudience.choices(extras: showsExtras).map { choice in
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
                // The ⋯ sheet closes first; the place sheet opens after it.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    placePicker = true
                }
            },
            CheinPopupAction(CheinCopy(zh: "关联活动", en: "Link an activity").text(lang)) { sheet = .activity },
            CheinPopupAction(CheinCopy(zh: "发到俱乐部", en: "Post to a club").text(lang)) { sheet = .club }
        ]
    }

    @ViewBuilder
    private func editorSheet(_ item: U3PostEditorSheet) -> some View {
        switch item {
        case .drafts:
            U3PostDraftsSheet(entry: draftEntry, pick: pickDraft, remove: removeDraft) { sheet = nil }
        case .topic:
            U3PostTopicSheet(pick: { topic in
                extras.topic = topic
                sheet = nil
            }, close: { sheet = nil })
        case .activity:
            U3PostPickSheet(title: CheinCopy(zh: "选择活动", en: "Choose an activity"), rows: U3PostPickSheet.activities(lang),
                            foot: CheinCopy(zh: "只显示你参加过或主办的活动", en: "Only activities you joined or hosted"),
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

    // MARK: 草稿箱 (one draft per account)

    /// The account's saved draft, or on preview pages the sample one.
    private var draftEntry: U3PostDraftEntry? {
        if let owner, let draft = L06PostComposeDraftStore.load(account: owner) {
            return U3PostDraftEntry(text: draft.text, pictures: draft.images.count, savedAt: draft.savedAt)
        }
        if samples, sampleDraftShown { return U3PostEditorSamples.draft }
        return nil
    }

    /// The draft comes into the editor. What the editor held is kept as the draft in its place, so nothing is lost.
    private func pickDraft() {
        guard !busy, !editing else { return }
        if let owner, let draft = L06PostComposeDraftStore.load(account: owner) {
            // The stored draft is what the editor already holds (it was restored on opening): nothing is written, the
            // sheet closes and the draft counts as this editor's own.
            if U3PostDraftLink.holdsSame(storedText: draft.text, storedImages: draft.images.map(\.data),
                                         editorText: text, editorImages: photos.map(\.upload.data)) {
                draftLink.picked(swapped: false)
                sheet = nil
                return
            }
            // Into an empty editor the file stays (as `restoreDraft`); with other text, the editor's text is kept as the draft.
            let swapped = dirty
            if swapped {
                guard L06PostComposeDraftStore.save(text: text, images: photos.map(\.upload), account: owner) else {
                    status = CheinCopy(zh: "草稿保存失败", en: "Couldn't save the draft").text(lang)
                    session.bump(.warning)
                    return
                }
            }
            draftLink.picked(swapped: swapped)
            text = draft.text
            photos = draft.images.map { L06ComposePickedPhoto(upload: $0) }
        } else if samples, let sample = U3PostEditorSamples.draft {
            text = sample.text
            if let picture = L06ComposePickedPhoto.sample("fe-night.jpg") { photos = [picture] }
            extras.place = U3PostEditorSamples.place
            sampleDraftShown = false
        }
        failed = false
        failReason = nil
        status = nil
        sheet = nil
    }

    private func removeDraft() {
        if let owner, L06PostComposeDraftStore.load(account: owner) != nil {
            L06PostComposeDraftStore.clear(account: owner)
            draftLink.detached()
        } else {
            sampleDraftShown = false
        }
        session.bump(.light)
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

    /// False, with the reason on the page, when the draft could not be written.
    private func keepDraft() -> Bool {
        if let owner, L06PostComposeDraftStore.save(text: text, images: photos.map(\.upload), account: owner) {
            draftLink.kept()
            return true
        }
        status = CheinCopy(zh: "草稿保存失败", en: "Couldn't save the draft").text(lang)
        session.bump(.warning)
        return false
    }

    /// 不保存 / published: the stored draft goes only when it is this editor's text (`U3PostDraftLink`).
    private func dropDraft() {
        guard draftLink.clearsOnLeave, let owner else { return }
        L06PostComposeDraftStore.clear(account: owner)
        draftLink.detached()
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
        if dirty { _ = L06PostComposeDraftStore.save(text: text, images: photos.map(\.upload), account: before) }
        composeAgain()
        audience = .everyone
        guideline = nil
        return true
    }

    /// V17: a saved draft comes back in a fresh composer (never into an edit).
    private func restoreDraft() {
        guard !editing, phase == "normal", text.isEmpty, photos.isEmpty, let owner,
              let draft = L06PostComposeDraftStore.load(account: owner) else { return }
        text = draft.text
        photos = draft.images.map { L06ComposePickedPhoto(upload: $0) }
        draftLink.restored()
        status = CheinCopy(zh: "已恢复上次保存的草稿", en: "Restored your saved draft").text(lang)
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

    private func seed() {
        if liveRegistered {
            guard signedIn else {
                phase = "signed-out"
                return
            }
            guard claim() else { return }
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
            // threads.js failed: the filled post with 发布失败：网络开小差了 under the bar.
            if state == "failed" {
                failed = true
                failReason = nil
            }
            // The open 草稿箱 (picture run state `drafts`).
            if state == "drafts" {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    sheet = .drafts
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
            case .loading:
                break
            case .empty, .failed:
                status = CheinCopy(zh: "没能读取这条帖文", en: "Couldn't load this post").text(lang)
                closeComposer()
            }
        }
    }

    /// 再发一条: a fresh composer on the same page (proto `cmpAgain`).
    private func composeAgain() {
        text = ""
        photos = []
        pickerItems = []
        emptyError = false
        bodyTouched = false
        status = nil
        failed = false
        failReason = nil
        extras = U3PostExtras()
        draftLink.detached()
        phase = "normal"
    }

    private func requestCancel() {
        if uploading {
            // V17: stop the picture upload; the text and pictures stay in the composer.
            submission?.cancel()
            submission = nil
            liveData?.cancelPost()
            uploading = false
            phase = "normal"
            status = CheinCopy(zh: "已取消上传，内容已保留", en: "Upload cancelled. Your post is still here.").text(lang)
            return
        }
        guard !busy else { return }
        switch L06PostComposeRules.cancelDecision(dirty: dirty) {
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
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        typing = false
        phase = "submitting"
        status = nil
        failed = false
        failReason = nil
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
                // threads.js failed line with 重试: 发布失败：<the lane's reason> (e.g. which picture failed to upload),
                // or 网络开小差了 without one. The post stays in the editor.
                failed = true
                failReason = message.isEmpty ? nil : message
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
                if !wasEditing { dropDraft() }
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
            case .failed(let message):
                phase = "normal"
                // threads.js failed line with 重试: 发布失败：<the lane's reason> (e.g. which picture failed to upload),
                // or 网络开小差了 without one. The post stays in the editor.
                failed = true
                failReason = message.isEmpty ? nil : message
                status = nil
            }
        }
    }

    private func goFeed() {
        let message = CheinCopy(zh: "已发布到 帖文", en: "Published to Posts")
        closeComposer()
        if let rootTab {
            rootTab("post-feed", nil, message)
        } else {
            session.go("post-feed")
        }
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

/// V17: one saved composer draft (text + picked pictures) per account, kept in Application Support until it is
/// published, discarded, or replaced by the next 存草稿. `PostComposeDrafts/<account id>/draft.json` is the layout
/// `DeletedAccountLocalData` removes for a deleted account.
enum L06PostComposeDraftStore {
    static let folder = "PostComposeDrafts"
    /// The file of earlier builds held one draft for the whole phone and does not say whose it is. It is removed, never read.
    static let sharedFile = "chein-post-compose-draft.json"

    private struct Stored: Codable {
        var text: String
        var images: [Picture]
        struct Picture: Codable { var data: Data; var mimeType: String }
    }

    struct Draft {
        let text: String
        let images: [L06PostComposeImage]
        /// When it was saved (the file's date), for the 草稿箱 row; nil when the phone does not say.
        var savedAt: Date? = nil
    }

    /// `root`: tests only. nil = Application Support.
    private static func base(_ root: URL?) -> URL? {
        guard let base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.removeItem(at: base.appendingPathComponent(sharedFile))
        return base
    }

    private static func file(_ account: Int, _ root: URL?) -> URL? {
        base(root)?.appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(String(account), isDirectory: true)
            .appendingPathComponent("draft.json")
    }

    /// False when the draft is not on the phone.
    static func save(text: String, images: [L06PostComposeImage], account: Int, root: URL? = nil) -> Bool {
        guard let url = file(account, root) else { return false }
        let stored = Stored(text: text, images: images.map { Stored.Picture(data: $0.data, mimeType: $0.mimeType) })
        do {
            let data = try JSONEncoder().encode(stored)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            #if os(iOS)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            #else
            try data.write(to: url, options: [.atomic])
            #endif
            return true
        } catch {
            return false
        }
    }

    static func load(account: Int, root: URL? = nil) -> Draft? {
        guard let url = file(account, root), let data = try? Data(contentsOf: url),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return nil }
        let images = stored.images.prefix(L06PostComposeRules.maxPhotos).map { L06PostComposeImage(data: $0.data, mimeType: $0.mimeType) }
        guard !stored.text.isEmpty || !images.isEmpty else { return nil }
        let savedAt = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        return Draft(text: stored.text, images: Array(images), savedAt: savedAt)
    }

    static func clear(account: Int, root: URL? = nil) {
        guard let url = file(account, root) else { return }
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
}
