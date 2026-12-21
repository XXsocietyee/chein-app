import SwiftUI
import PhotosUI
import CheinDesign
import CheinRoute
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// System compose sheet for 新建帖文 (QA-066 / QA-028). Cancel leading, 发布 trailing,
/// PhotosPicker for pictures, dirty-guard on cancel, live create through L06MessagesData.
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
    @State private var status: String?
    @State private var confirmDiscard = false
    @State private var guideline: L06PostComposeGuideline?
    @State private var showGuideline = false
    @State private var submission: Task<Void, Never>?
    @State private var photoPickerPresented = false
    /// V17: pictures are uploading (the only stage 取消 may stop; the publish write itself is never interrupted).
    @State private var uploading = false
    @FocusState private var typing: Bool

    private let vis: [CheinCopy] = [
        CheinCopy(zh: "公开", en: "Public"),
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
    private var dirty: Bool { L06PostComposeRules.isDirty(text: text, photoCount: photos.count) }
    private var canPublish: Bool { L06PostComposeRules.canSubmit(text: text, photoCount: photos.count, editing: editing) }
    private var busy: Bool { phase == "submitting" }
    private var identity: String? {
        L06PostComposeRules.identityName(
            liveRegistered: liveRegistered,
            signedIn: signedIn,
            viewerName: liveData?.viewerName,
            accountName: me?.nickname,
            preview: presentation == .preview
        )
    }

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
                    }
                    // 发布 / 保存 is the footer pill (`.th2-cfoot .channel-pub`), docked above the keyboard.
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
        .presentationBackground(CheinPaper.card)
        .interactiveDismissDisabled(dirty || busy)
        .confirmationDialog(
            CheinCopy(zh: "放弃这篇帖文？", en: "Discard this post?").text(lang),
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            if !editing {
                Button(CheinCopy(zh: "存草稿", en: "Save draft").text(lang)) {
                    L06PostComposeDraftStore.save(text: text, images: photos.map(\.upload))
                    closeComposer()
                }
            }
            Button(CheinCopy(zh: "放弃", en: "Discard").text(lang), role: .destructive) {
                if !editing { L06PostComposeDraftStore.clear() }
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

    /// `th2-cmp` (proto channel/threads.js post-compose): the avatar rail with its thread line, the name, the text,
    /// picked photos, the tool row; the footer carries 帖子选项, the 公开 visibility pill and the 0/8000 counter.
    /// Cancel / 发布 stay system toolbar items (NATIVE-RULES R3).
    private var editor: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let status {
                    Text(status)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CheinPaper.raised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.bottom, 12)
                        .accessibilityIdentifier("post-compose.status")
                }
                HStack(alignment: .top, spacing: 10) {
                    VStack(spacing: 6) {
                        identityAvatar
                        Capsule()
                            .fill(CheinPaper.ink.opacity(0.14))
                            .frame(width: 2)
                            .frame(minHeight: 40, maxHeight: .infinity)
                            .accessibilityHidden(true)
                        identityAvatar
                            .scaleEffect(0.5)
                            .frame(width: 18, height: 18)
                            .opacity(0.45)
                            .accessibilityHidden(true)
                    }
                    .frame(width: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        if let identity {
                            Text(identity)
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .accessibilityIdentifier("post-compose.identity")
                        }
                        TextField(
                            "",
                            text: $text,
                            prompt: Text(CheinCopy(zh: "有什么新鲜事？", en: "What's new?").text(lang)).foregroundStyle(CheinPaper.ink3),
                            axis: .vertical
                        )
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink)
                        .tint(CheinPaper.accent)
                        .lineLimit(2...)
                        .focused($typing)
                        .disabled(busy)
                        .accessibilityLabel(Text(CheinCopy(zh: "帖文内容", en: "Post content").text(lang)))
                        .accessibilityIdentifier("post-compose.body")
                        if editing {
                            Text(CheinCopy(zh: "只能修改正文", en: "Only the text can be edited").text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinPaper.ink3)
                                .padding(.top, 4)
                        } else {
                            photoRow
                                .padding(.top, photos.isEmpty ? 0 : 8)
                            HStack(spacing: 4) {
                                Button {
                                    photoPickerPresented = true
                                } label: {
                                    Image(systemName: "photo")
                                        .font(.chein(.title3))
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(CheinPaper.ink3)
                                .disabled(busy || photos.count >= L06PostComposeRules.maxPhotos)
                                .accessibilityLabel(Text(CheinCopy(zh: "图片", en: "Photos").text(lang)))
                                .accessibilityIdentifier("post-compose.photos")
                            }
                            .padding(.leading, -10)
                            .padding(.top, 2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .background(CheinPaper.card.ignoresSafeArea())
    }

    /// `.th2-cfoot`: 帖子选项 (opts) · 公开 pill · counter, over a fade into the sheet colour.
    private var footer: some View {
        HStack(spacing: 10) {
            if !editing {
                Menu {
                    Picker(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang), selection: $visibility) {
                        ForEach(vis.indices, id: \.self) { index in
                            Text(vis[index].text(lang)).tag(index)
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.chein(.body))
                        Text(CheinCopy(zh: "帖子选项", en: "Post options").text(lang))
                            .font(.chein(.footnote))
                    }
                    .foregroundStyle(CheinPaper.ink3)
                    .frame(minHeight: 44)
                }
                Menu {
                    Picker(CheinCopy(zh: "谁可以看", en: "Who can see").text(lang), selection: $visibility) {
                        ForEach(vis.indices, id: \.self) { index in
                            Text(vis[index].text(lang)).tag(index)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: visibility == 2 ? "lock" : "globe")
                            .font(.chein(.caption))
                        Text(vis[visibility].text(lang))
                            .font(.chein(.footnote))
                    }
                    .foregroundStyle(CheinPaper.ink2)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .overlay { Capsule().strokeBorder(CheinPaper.ink.opacity(0.2), lineWidth: 0.5) }
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
                }
                .accessibilityLabel(Text(CheinCopy(zh: "谁可以看：\(vis[visibility].zh)", en: "Who can see: \(vis[visibility].en)").text(lang)))
            }
            Spacer(minLength: 8)
            Text("\(text.count)/\(L06PostComposeRules.maxBody)")
                .font(.chein(.caption))
                .monospacedDigit()
                .foregroundStyle(text.count >= L06PostComposeRules.maxBody ? CheinColor.destructive : CheinPaper.ink3)
                .accessibilityLabel(Text(CheinCopy(zh: "已输入 \(text.count) 字，最多 \(L06PostComposeRules.maxBody)", en: "\(text.count) of \(L06PostComposeRules.maxBody) characters").text(lang)))
            publishPill
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(alignment: .top) {
            Rectangle().fill(CheinPaper.line).frame(height: 0.5)
        }
        .background(CheinPaper.card.opacity(0.95))
    }

    /// `.channel-pub`: the 发布 / 保存 pill at the end of the footer — ink when it can publish, raised and dim when
    /// it can't (`.off`), a spinner in place of the label while publishing (no second tap).
    private var publishPill: some View {
        let label = (editing ? CheinCopy(zh: "保存", en: "Save") : CheinCopy(zh: "发布", en: "Publish")).text(lang)
        return Button { publish() } label: {
            ZStack {
                Text(label)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(canPublish ? CheinPaper.onPrimary : CheinPaper.ink3)
                    .opacity(busy ? 0 : 1)
                if busy {
                    ProgressView().tint(CheinPaper.onPrimary)
                }
            }
            .padding(.horizontal, 18)
            .frame(minWidth: 66, minHeight: 36)
            .background(canPublish || busy ? CheinPaper.primary : CheinPaper.raised, in: Capsule())
            .frame(minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(L06PressStyle())
        .disabled(!canPublish || busy)
        .animation(CheinMotion.press, value: canPublish)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier("post-compose.publish")
    }

    @ViewBuilder
    private var photoRow: some View {
        if !photos.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(photos) { photo in
                        photoThumb(photo)
                    }
                }
            }
        }
    }

    private func photoThumb(_ photo: L06ComposePickedPhoto) -> some View {
        photo.image
            .resizable()
            .scaledToFill()
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button {
                    photos.removeAll { $0.id == photo.id }
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.55))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(Text(CheinCopy(zh: "删除这张图片", en: "Delete this image").text(lang)))
            }
            .accessibilityLabel(Text(CheinCopy(zh: "已选图片", en: "Selected photo").text(lang)))
    }

    @ViewBuilder
    private var identityAvatar: some View {
        #if canImport(UIKit)
        if let data = me?.avatarData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 36, height: 36)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else {
            avatarPlaceholder
        }
        #else
        avatarPlaceholder
        #endif
    }

    private var avatarPlaceholder: some View {
        Image(systemName: "person.crop.circle.fill")
            .font(.title)
            .foregroundStyle(CheinPaper.ink3)
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
    }

    private var done: some View {
        let review = phase == "review"
        return ContentUnavailableView {
            Label(
                (review ? CheinCopy(zh: "内容审核中", en: "Content under review") : CheinCopy(zh: "帖文已发布", en: "Post published")).text(lang),
                systemImage: review ? "clock" : "checkmark.circle"
            )
        } description: {
            Text((review
                  ? CheinCopy(zh: "通过后会出现在广场。", en: "It appears in the Plaza after review.")
                  : CheinCopy(zh: "已出现在帖文最上面", en: "Now at the top of Posts")).text(lang))
        } actions: {
            Button(CheinCopy(zh: "去广场看看", en: "Visit the Plaza").text(lang)) { goFeed() }
                .buttonStyle(.cheinPrimary)
        }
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
            if let raw = route.params["edit"], let id = Int(raw), id > 0, let data = liveData {
                editing = true
                seedLiveEdit(id, data: data)
            }
        } else if route.state == "signed-out" {
            phase = "signed-out"
            return
        }
        // V17: a saved draft comes back in a fresh composer (never into an edit).
        if !editing, phase == "normal", text.isEmpty, photos.isEmpty, let draft = L06PostComposeDraftStore.load() {
            text = draft.text
            photos = draft.images.map { L06ComposePickedPhoto(upload: $0) }
            status = CheinCopy(zh: "已恢复上次保存的草稿", en: "Restored your saved draft").text(lang)
        }
        if route.params["photo"] == "1", photos.isEmpty {
            photoPickerPresented = true
        }
        if phase == "normal" {
            typing = true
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
            status = CheinCopy(zh: "写点什么再发布", en: "Write something before posting").text(lang)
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
                if !wasEditing { L06PostComposeDraftStore.clear() }
                if wasEditing {
                    closeComposer()
                    return
                }
                if case .underReview = result { phase = "review" } else { phase = "success" }
            case .signedOut:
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

private struct L06ComposePickedPhoto: Identifiable {
    let id = UUID()
    let upload: L06PostComposeImage

    var image: Image {
        #if canImport(UIKit)
        if let ui = UIImage(data: upload.data) { return Image(uiImage: ui) }
        #elseif canImport(AppKit)
        if let ns = NSImage(data: upload.data) { return Image(nsImage: ns) }
        #endif
        return Image(systemName: "photo")
    }
}

/// V17: one saved composer draft (text + picked pictures) per device, kept in Application Support until it is
/// published, discarded, or replaced by the next 存草稿.
enum L06PostComposeDraftStore {
    private struct Stored: Codable {
        var text: String
        var images: [Picture]
        struct Picture: Codable { var data: Data; var mimeType: String }
    }

    struct Draft {
        let text: String
        let images: [L06PostComposeImage]
    }

    private static var url: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return base.appendingPathComponent("chein-post-compose-draft.json")
    }

    static func save(text: String, images: [L06PostComposeImage]) {
        guard let url else { return }
        let stored = Stored(text: text, images: images.map { Stored.Picture(data: $0.data, mimeType: $0.mimeType) })
        guard let data = try? JSONEncoder().encode(stored) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        #if os(iOS)
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try? data.write(to: url, options: [.atomic])
        #endif
    }

    static func load() -> Draft? {
        guard let url, let data = try? Data(contentsOf: url), let stored = try? JSONDecoder().decode(Stored.self, from: data) else { return nil }
        let images = stored.images.prefix(L06PostComposeRules.maxPhotos).map { L06PostComposeImage(data: $0.data, mimeType: $0.mimeType) }
        guard !stored.text.isEmpty || !images.isEmpty else { return nil }
        return Draft(text: stored.text, images: Array(images))
    }

    static func clear() {
        guard let url else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
