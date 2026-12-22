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

/// System compose sheet for 新建帖文 (QA-066 / QA-028) on the forms-1219g kit. Cancel leading, 发布 docked,
/// PhotosPicker for pictures, dirty-guard on cancel, live create through L06MessagesData.
/// Kit states: f-empty · f-focused · f-filled (= draft) · f-error · f-loading (= submitting); samples only in previews.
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
    @State private var visibility = 0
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
    @State private var picker: L06ComposePicker?
    /// The body was emptied after typing (or the f-error fixture): show 写点什么再发布 under it.
    @State private var emptyError = false
    @State private var bodyTouched = false
    @FocusState private var typing: Bool

    private let vis: [CheinCopy] = [
        CheinCopy(zh: "所有人", en: "Everyone"),
        CheinCopy(zh: "仅关注的人", en: "People you follow only"),
        CheinCopy(zh: "仅自己可见", en: "Only visible to you")
    ]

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
    private static let kitStates: Set<String> = ["f-empty", "f-focused", "f-filled", "f-error", "f-loading", "draft", "submitting"]

    var body: some View {
        CheinNavigationRoot {
            content
                // The editor draws the kit's large title in its content; the bar keeps Cancel only.
                .navigationTitle(showsEditor ? "" : title.text(lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) { requestCancel() }
                            .tint(CheinPaper.ink)
                            .disabled(busy && !uploading)
                            .accessibilityIdentifier("post-compose.cancel")
                    }
                    // 发布 / 保存 is the kit dock pill under the form, docked above the keyboard.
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
        .confirmationDialog(
            CheinCopy(zh: "放弃这篇帖文？", en: "Discard this post?").text(lang),
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            if !editing {
                Button(CheinCopy(zh: "存草稿", en: "Save draft").text(lang)) {
                    if keepDraft() { closeComposer() }
                }
            }
            Button(CheinCopy(zh: "放弃", en: "Discard").text(lang), role: .destructive) {
                if !editing { dropDraft() }
                closeComposer()
            }
            Button(CheinCopy(zh: "继续编辑", en: "Keep editing").text(lang), role: .cancel) {}
        }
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

    /// forms-1219g `post-compose` (FORMS-REVOLUT kit): large title + subtitle, 发布到 picker, the body area with
    /// counter and inline error, three equal media tiles, 谁可以看 picker; 发布 (white, spinner while publishing) and
    /// 存草稿 docked above the keyboard. Cancel stays the system leading toolbar item.
    private var editor: some View {
        CheinFormPage(title.text(lang), subtitle: editing ? nil : CheinCopy(zh: "发到俱乐部、话题或你的主页", en: "To a club, a topic or your profile").text(lang)) {
            if let status {
                CheinFormNote(status)
                    .accessibilityIdentifier("post-compose.status")
            }
            if !editing {
                CheinPickerField(CheinCopy(zh: "发布到", en: "Post to").text(lang), value: destinationTitle) { picker = .destination }
                    .disabled(busy)
                    .accessibilityIdentifier("post-compose.destination")
            }
            CheinTextField(
                CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang),
                text: $text,
                helper: editing ? CheinCopy(zh: "只能修改正文", en: "Only the text can be edited").text(lang) : nil,
                limit: L06PostComposeRules.maxBody,
                error: bodyError,
                multiline: true,
                submitLabel: .return,
                focus: $typing
            )
            .disabled(busy)
            .accessibilityIdentifier("post-compose.body")
            if !editing {
                mediaTiles
                CheinPickerField(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang), value: vis[visibility].text(lang)) { picker = .visibility }
                    .disabled(busy)
                    .accessibilityIdentifier("post-compose.visibility")
            }
        } dock: {
            CheinCapsuleButton((editing ? CheinCopy(zh: "保存", en: "Save") : CheinCopy(zh: "发布", en: "Publish")).text(lang), isLoading: busy, haptic: .success) { publish() }
                .disabled(!canPublish)
                .accessibilityIdentifier("post-compose.publish")
            if !editing {
                CheinCapsuleButton(CheinCopy(zh: "存草稿", en: "Save draft").text(lang), kind: .secondary, haptic: .light) { saveDraft() }
                    .accessibilityIdentifier("post-compose.save-draft")
            }
        }
        .sheet(item: $picker) { item in
            pickerSheet(item)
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

    /// Inline body error: empty after the first blur (or the f-error fixture), or over the limit.
    private var bodyError: String? {
        if emptyError, L06PostComposeRules.trimmed(text).isEmpty {
            return CheinCopy(zh: "写点什么再发布", en: "Write something before posting").text(lang)
        }
        return nil
    }

    private var destinationTitle: String { CheinCopy(zh: "我的主页", en: "My profile").text(lang) }

    @ViewBuilder
    private func pickerSheet(_ item: L06ComposePicker) -> some View {
        switch item {
        case .destination:
            CheinSearchSheet(
                title: CheinCopy(zh: "发布到", en: "Post to").text(lang),
                options: [CheinPickerOption(id: "me", title: destinationTitle)],
                selectedID: "me",
                searchable: false
            ) { _ in }
        case .visibility:
            CheinSearchSheet(
                title: CheinCopy(zh: "谁可以看", en: "Who can see").text(lang),
                options: vis.indices.map { CheinPickerOption(id: String($0), title: vis[$0].text(lang)) },
                selectedID: String(visibility),
                searchable: false
            ) { option in
                visibility = Int(option.id) ?? 0
            }
        }
    }

    /// `FK.media`: three equal square tiles — picked photos first, then 照片 / GIF add tiles (all open the library).
    private var mediaTiles: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: CheinFormMetrics.fieldGap), count: 3)
        let slots = L06PostComposeRules.remainingPhotoSlots(current: photos.count)
        let adds = slots == 0 ? 0 : min(slots, max(1, 3 - photos.count))
        return LazyVGrid(columns: columns, spacing: CheinFormMetrics.fieldGap) {
            ForEach(photos) { photo in
                photoTile(photo)
            }
            ForEach(0..<adds, id: \.self) { index in
                addTile(gif: adds >= 2 && index == adds - 1)
            }
        }
    }

    private func addTile(gif: Bool) -> some View {
        let label = gif ? "GIF" : CheinCopy(zh: "照片", en: "Photo").text(lang)
        return Button {
            photoPickerPresented = true
        } label: {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    VStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.chein(.title3))
                            .foregroundStyle(CheinColor.textSecondary)
                        Text(label)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                }
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
                .contentShape(CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(L06PressStyle())
        .disabled(busy)
        .accessibilityLabel(Text(CheinCopy(zh: "添加\(label)", en: "Add \(label)").text(lang)))
        .accessibilityIdentifier("post-compose.photos")
    }

    private func photoTile(_ photo: L06ComposePickedPhoto) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                photo.image
                    .resizable()
                    .scaledToFill()
            }
            .overlay(alignment: .bottomLeading) {
                Text(CheinCopy(zh: "照片", en: "Photo").text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                    .padding(.leading, 10)
                    .padding(.bottom, 8)
                    .accessibilityHidden(true)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .overlay(alignment: .topTrailing) {
                Button {
                    photos.removeAll { $0.id == photo.id }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.55))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(busy)
                .accessibilityLabel(Text(CheinCopy(zh: "删除这张图片", en: "Delete this image").text(lang)))
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(CheinCopy(zh: "已选图片", en: "Selected photo").text(lang)))
    }

    private func saveDraft() {
        guard !busy else { return }
        guard dirty else {
            session.bump(.warning)
            return
        }
        if keepDraft() { session.toast("已存草稿", "Draft saved") }
    }

    /// False, with the reason on the page, when the draft could not be written.
    private func keepDraft() -> Bool {
        if let owner, L06PostComposeDraftStore.save(text: text, images: photos.map(\.upload), account: owner) { return true }
        status = CheinCopy(zh: "草稿保存失败", en: "Couldn't save the draft").text(lang)
        session.bump(.warning)
        return false
    }

    private func dropDraft() {
        if let owner { L06PostComposeDraftStore.clear(account: owner) }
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
        visibility = 0
        guideline = nil
        return true
    }

    /// V17: a saved draft comes back in a fresh composer (never into an edit).
    private func restoreDraft() {
        guard !editing, phase == "normal", text.isEmpty, photos.isEmpty, let owner,
              let draft = L06PostComposeDraftStore.load(account: owner) else { return }
        text = draft.text
        photos = draft.images.map { L06ComposePickedPhoto(upload: $0) }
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
        if editing { return CheinCopy(zh: "编辑帖文", en: "Edit post") }
        return CheinCopy(zh: "新建帖文", en: "New post")
    }

    private var guidelineMessage: String {
        guard let guideline else { return "" }
        if guideline.text.isEmpty {
            return CheinCopy(zh: "发布前请阅读并同意社区公约（第 \(guideline.id) 版）。", en: "Read and agree to the community guidelines (version \(guideline.id)) before posting.").text(lang)
        }
        return guideline.text
    }

    private var liveVisibility: L06PostComposeVisibility {
        switch visibility {
        case 1: return .followers
        case 2: return .onlyMe
        default: return .everyone
        }
    }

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
        let filled = ["f-filled", "draft", "f-loading", "submitting"].contains(state)
        if samples {
            if state == "f-focused" {
                text = CheinCopy(zh: "今晚老码头", en: "Tonight at the Old Dock").text(lang)
            } else if filled {
                text = CheinCopy(zh: "今晚老码头的灯谜终于解开了，第 3 站的提示藏在路灯编号里。", en: "Finally cracked tonight's lantern riddle at the Old Dock: the stop 3 hint hides in the lamp-post numbers.").text(lang)
                if let sample = L06ComposePickedPhoto.sample("fe-night.jpg") { photos = [sample] }
            }
            if state == "f-loading" || state == "submitting" { phase = "submitting" }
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
        let editID: Int? = editing ? route.params["edit"].flatMap { Int($0) } : nil
        let images = photos.map(\.upload)
        let audience = liveVisibility
        submission?.cancel()
        uploading = !images.isEmpty
        submission = Task { @MainActor in
            let prepared = await data.preparePost(body: body, visibility: audience, editingPostID: editID, images: images) { started, total in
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
                // V17: the real reason when the lane has one (e.g. which picture failed to upload); the draft stays.
                status = message.isEmpty ? CheinCopy(zh: "发布失败，内容已保留，请重试", en: "Couldn't publish. Your post is still here; try again.").text(lang) : message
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
                // V17: the real reason when the lane has one (e.g. which picture failed to upload); the draft stays.
                status = message.isEmpty ? CheinCopy(zh: "发布失败，内容已保留，请重试", en: "Couldn't publish. Your post is still here; try again.").text(lang) : message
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

private enum L06ComposePicker: String, Identifiable {
    case destination, visibility
    var id: String { rawValue }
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
        return Draft(text: stored.text, images: Array(images))
    }

    static func clear(account: Int, root: URL? = nil) {
        guard let url = file(account, root) else { return }
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }
}
