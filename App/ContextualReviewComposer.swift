import PhotosUI
import SwiftUI

@MainActor struct ContextualReviewComposer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let target: ContextualReviewTarget
    let owner: ContextualReviewCoordinator?
    let onAcknowledged: () -> Void
    @State private var draft = ContextualReviewDraft()
    @State private var captured: ContextualReviewSession?
    @State private var busy = false
    @State private var revision = 0
    @State private var confirmDiscard = false
    @FocusState private var typing: Bool
    /// R7-PC-B1-7 / R7-PC-C1-6: MP review sheets add ≤9 photos through `app.chooseImage` and send them in `img_arr`
    /// (pages/topic/index/index.wxml:441-460, index.js:1256; scene-play-activity-detail/index.wxml:138-139, index.js:590-605, 644).
    @Environment(\.playerContentImageUploader) private var imageUploader
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var uploadingPhotos = false
    @State private var photoUploadFailure: String?
    private static let maximumPhotos = 9
    /// MP topic / activity review textarea maxlength (300, a JS length = UTF-16 units); Core uses the same cap.
    static let maximumContents = ContextualReviewDraft.maximumContents
    /// Round 4 copy (MP topic/index.wxml:438/448): the topic sheet is 评价路线 with 请输入您的评价内容...
    private var isTopic: Bool { if case .topic = target { return true } else { return false } }
    @ScaledMetric(relativeTo: .body) private var photoSide: CGFloat = 72
    /// R9-PC-BN-3 / R9-PC-CN-3: the MP star size follows Dynamic Type.
    @ScaledMetric(relativeTo: .title2) private var starSide: CGFloat = 32
    /// Whole characters only, up to the MP 300 UTF-16 limit (no split surrogate pair).
    static func clipped(_ value: String) -> String {
        var out = ""
        for character in value {
            if out.utf16.count + String(character).utf16.count > maximumContents { break }
            out.append(character)
        }
        return out
    }
    private func uploadPhotos(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        guard let imageUploader, !uploadingPhotos else { photoItems = []; return }
        let batch = Array(items.prefix(max(0, Self.maximumPhotos - draft.imageURLs.count)))
        guard !batch.isEmpty else { photoItems = []; return }
        uploadingPhotos = true; photoUploadFailure = nil
        Task { @MainActor in
            let result = await imageUploader.upload(items: batch)
            draft.imageURLs = Array((draft.imageURLs + result.urls).prefix(Self.maximumPhotos))
            if result.failed > 0 { photoUploadFailure = result.message ?? appLocalized("merchantApply.pic.uploadFailed", locale: .current) }
            uploadingPhotos = false; photoItems = []
        }
    }
    private var state: ContextualReviewState { let _ = revision; return owner?.state ?? .idle }
    private var isFormLocked: Bool { busy || state == .unknown || state == .acknowledged }
    private var contentsErrorMessage: String? {
        switch state {
        case .rejected: return appLocalized("context.review.rejected", locale: locale)
        case .notSent: return appLocalized("context.review.notSent", locale: locale)
        default: return nil
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                ratingCard
                reviewTextArea
                if imageUploader != nil {
                    photosCard
                }
                if owner?.writer.isConfigured != true {
                    CYGroupedSectionCard {
                        Text("context.review.disabled")
                            .cyText(.bodyCompact)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
                if state != .idle {
                    CYGroupedSectionCard {
                        statusContent
                    }
                }
            }
            .padding(.vertical, CYDS.Space.x4)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CYDS.Tone.bg)
        .cyFloatingPrimary {
            publishButton
        }
        .navigationTitle(Text(LocalizedStringKey(isTopic ? "context.review.topicTitle" : "context.review.activityTitle")))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("action.cancel") {
                    if draft != ContextualReviewDraft(), state != .acknowledged { confirmDiscard = true } else { dismiss() }
                }
                .disabled(busy)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("action.done") { typing = false }
            }
        }
        .interactiveDismissDisabled(busy || draft != ContextualReviewDraft())
        .cyModalConfirm(
            isPresented: confirmDiscard,
            title: appLocalized("context.review.discard", locale: .current),
            cancelTitle: appLocalized("action.cancel", locale: .current),
            confirmTitle: appLocalized("context.review.discard", locale: .current),
            isDestructive: true,
            onCancel: { confirmDiscard = false },
            onConfirm: { confirmDiscard = false; draft = .init(); dismiss() }
        )
        .cyDomainScreen(.player)
        .onChange(of: owner?.writer.session) { _, _ in draft = .init(); captured = nil; busy = false; revision += 1 }
    }

    private var ratingCard: some View {
        CYGroupedSectionCard("context.review.rating") {
            // mp-home r3 (MP scene-play-activity-detail/index.wxml:131-132): the activity form states the points rule before the stars.
            if !isTopic {
                Label("context.review.activityHint", systemImage: "info.circle")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("context.review.activityHint")
            }
            // R7-PC-B1-7 / R7-PC-C1-6 + round 4 (MP topic/index.wxml:441-446): five MP stars, icon_star2 filled / icon_star1 empty; text cap is the MP 300.
            HStack(spacing: CYDS.Space.x3) {
                ForEach(1...5, id: \.self) { star in
                    let isSelected = star <= draft.rating
                    Button { draft.rating = star } label: {
                        (isSelected ? MPAsset.FeatureIcon.iconStar2 : MPAsset.FeatureIcon.iconStar1)
                            .resizable().scaledToFit()
                            .accessibilityHidden(true)
                            .frame(width: starSide, height: starSide)
                            .scaleEffect(isSelected ? 1.0 : 0.92)
                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("context.review.starLabel \(star)"))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity)
            .animation(reduceMotion ? nil : CYMotion.snappy, value: draft.rating)
            .sensoryFeedback(.selection, trigger: draft.rating)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("context.review.rating"))
            .accessibilityIdentifier("context.review.rating")
        }
        .disabled(isFormLocked)
    }

    private var reviewTextArea: some View {
        CYRevolutTextArea(
            label: appLocalized(isTopic ? "context.review.topicTitle" : "context.review.activityTitle", locale: locale),
            text: $draft.contents,
            placeholder: appLocalized(isTopic ? "context.review.topicContents" : "context.review.contents", locale: locale),
            errorMessage: contentsErrorMessage,
            maxLength: Self.maximumContents,
            minHeight: 132
        )
        .focused($typing)
        .accessibilityIdentifier("context.review.contents")
        .onChange(of: draft.contents) { _, value in
            if value.utf16.count > Self.maximumContents { draft.contents = Self.clipped(value) }
        }
        .disabled(isFormLocked)
        .padding(.horizontal, CYDS.Space.pageX)
    }

    private var photosCard: some View {
        CYGroupedSectionCard("context.review.photos") {
            if !draft.imageURLs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYDS.Space.x2) {
                        ForEach(Array(draft.imageURLs.enumerated()), id: \.offset) { index, url in
                            ZStack(alignment: .topTrailing) {
                                CYCachedAsyncImage(url, role: .shelf)
                                    .frame(width: photoSide, height: photoSide)
                                    .clipShape(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                                    .accessibilityLabel(Text("context.review.photo \(index + 1)"))
                                Button {
                                    if draft.imageURLs.indices.contains(index) { draft.imageURLs.remove(at: index) }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .symbolRenderingMode(.hierarchical)
                                        .foregroundStyle(CYDS.Tone.text)
                                        .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("context.review.removePhoto \(index + 1)"))
                            }
                        }
                    }
                }
            }
            HStack {
                PhotosPicker(
                    selection: $photoItems,
                    maxSelectionCount: max(1, Self.maximumPhotos - draft.imageURLs.count),
                    matching: .images
                ) {
                    Label("context.review.addPhotos", systemImage: "photo.on.rectangle.angled")
                        .cyText(.bodyMedium)
                        .foregroundStyle(CYDS.Tone.link)
                        .frame(minHeight: CYDS.Size.touch)
                }
                .disabled(uploadingPhotos || draft.imageURLs.count >= Self.maximumPhotos)
                .onChange(of: photoItems) { _, items in uploadPhotos(items) }
                Spacer(minLength: 0)
                Text(verbatim: "\(draft.imageURLs.count)/\(Self.maximumPhotos)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityLabel(Text("a11y.value.ofTotal \(Int(draft.imageURLs.count)) \(Int(Self.maximumPhotos))"))
            }
            if uploadingPhotos {
                ProgressView("merchantApply.pic.uploading")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
            if let photoUploadFailure {
                Text(verbatim: photoUploadFailure)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
            }
        }
        .disabled(isFormLocked)
    }

    @ViewBuilder private var statusContent: some View {
        switch state {
        case .submitting:
            ProgressView("context.review.submitting")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
                .frame(maxWidth: .infinity)
        case .acknowledged:
            Text("context.review.acknowledged")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.success)
        case .unknown:
            Text("context.review.unknown")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
        case .rejected:
            submitFailure("context.review.rejected")
        case .notSent:
            submitFailure("context.review.notSent")
        case .idle:
            EmptyView()
        }
    }

    private var publishButton: some View {
        // mp-home r3 (MP topic/index.wxml:493, scene-play-activity-detail/index.wxml:144): one primary 发布评价, no extra preview sheet.
        Button { publish() } label: {
            CYBusyLabel(busy: busy) { Text("context.review.publish").frame(maxWidth: .infinity) }
        }
        .buttonStyle(.cy(.primary, fullWidth: true))
        .disabled(!draft.isValid || busy || uploadingPhotos || owner?.canSubmit != true)
        .accessibilityIdentifier("context.review.submit")
    }

    /// MP `scene-play-activity-detail/index.wxml:143`: cy-error 评价没有发布 · sub commentError · 重试 (submitComment again).
    private func submitFailure(_ reason: LocalizedStringKey) -> some View {
        ContentUnavailableView {
            Label { Text("context.review.failedTitle") } icon: { Image(systemName: "exclamationmark.triangle") }
        } description: {
            Text(reason)
        } actions: { CYStateActions {
            Button { publish() } label: { Text("action.retry") }
                .buttonStyle(.cy(.secondary, fullWidth: false))
                .disabled(!draft.isValid || busy || uploadingPhotos || owner?.canSubmit != true)
                .accessibilityIdentifier("context.review.retry")
        } }
    }
    private func publish() {
        guard !busy else { return }
        typing = false
        let session = owner?.writer.session
        guard let owner, let session, owner.target == target else { return }
        captured = session
        busy = true
        let value = draft
        Task { await submit(value, expected: session) }
    }
    private func submit(_ value: ContextualReviewDraft, expected: ContextualReviewSession) async {
        defer { busy = false; revision += 1 }
        guard let owner, owner.target == target, owner.writer.session == expected else { return }
        await owner.submit(value, expected: expected)
        guard owner.writer.session == expected else { draft = .init(); return }
        if owner.state == .acknowledged { draft = .init(); onAcknowledged(); dismiss() }
    }
}
