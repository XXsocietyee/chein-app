import SwiftUI

@MainActor final class ProjectStoryAudioAuthorModel: ObservableObject {
    let flow: ProjectStoryAudioFlow
    let pickerHost = RetainedImagePickerHost()
    @Published private(set) var revision = 0
    @Published private(set) var selectionFailed = false
    private let injectedPicker: (any ProjectStoryAudioSelecting)?
    private let applyDraft: () -> Void
    private let permitsPicker: () -> Bool
    private lazy var nativePicker = pickerHost.makeStoryAudioPicker(selectionAllowed: { [weak self] in
        guard let self else { return false }
        return self.flow.isCurrent && self.flow.matchesCapturedDraft && self.permitsPicker()
    })
    private var picker: any ProjectStoryAudioSelecting { injectedPicker ?? nativePicker }
    private var pickerTask: Task<Void, Never>?
    private var pickerID: UUID?
    convenience init(original: ProjectStoryAudioPresentation.Presentation, picker: (any ProjectStoryAudioSelecting)? = nil,
         apply: @escaping (ProjectStoryAudioPresentation.Presentation) -> Void) {
        self.init(flow: original.flow, picker: picker, permitsPicker: {
            original.opening.source.permitsPicker(session: original.opening.block.lease.session)
        }, apply: { apply(original) })
    }
    init(flow: ProjectStoryAudioFlow, picker: (any ProjectStoryAudioSelecting)? = nil,
         permitsPicker: @escaping () -> Bool, apply: @escaping () -> Void) {
        self.flow = flow; injectedPicker = picker; self.permitsPicker = permitsPicker; applyDraft = apply
    }
    func load() { flow.load(); revision += 1 }
    func choose() async {
        guard pickerTask == nil, let id = flow.beginPicking() else { return }
        pickerID = id; selectionFailed = false; revision += 1
        let selected = picker
        let task = Task { [weak self] in
            guard let self else { return }
            defer { if self.pickerID == id { self.pickerID = nil; self.pickerTask = nil; self.revision += 1 } }
            do {
                let audio = try await selected.select()
                guard self.pickerID == id, !Task.isCancelled, self.flow.isCurrent else { return }
                self.flow.finishPicking(audio, original: id)
            } catch {
                guard self.pickerID == id else { return }
                self.flow.finishPicking(nil, original: id); self.selectionFailed = !(error is CancellationError)
            }
        }
        pickerTask = task
        await withTaskCancellationHandler(operation: { await task.value }, onCancel: { task.cancel() })
    }
    func cancel(_ original: ProjectStoryAudioFlow.Review) { flow.cancelReview(original); revision += 1 }
    func upload(_ original: ProjectStoryAudioFlow.Review) {
        guard pickerTask == nil, let claim = flow.claimUpload(original) else { return }; revision += 1
        Task { [weak self, flow] in await flow.upload(claim); self?.revision += 1 }
    }
    func persistReceipt() { flow.persistReceipt(); revision += 1 }
    func apply() { guard flow.canApply else { return }; applyDraft(); revision += 1 }
    func close() { pickerTask?.cancel(); pickerTask = nil; pickerID = nil; picker.cancel(); flow.close(); revision += 1 }
}

@MainActor struct ProjectStoryAudioAuthorView: View {
    let original: ProjectStoryAudioPresentation.Presentation
    let close: () -> Void
    @StateObject private var model: ProjectStoryAudioAuthorModel
    @Environment(\.locale) private var locale
    @Environment(\.rootSignIn) private var rootSignIn
    init(original: ProjectStoryAudioPresentation.Presentation, picker: (any ProjectStoryAudioSelecting)? = nil,
         apply: @escaping (ProjectStoryAudioPresentation.Presentation) -> Void, close: @escaping () -> Void) {
        self.original = original; self.close = close
        _model = StateObject(wrappedValue: .init(original: original, picker: picker, apply: apply))
    }
    private func text(_ key: StaticString, _ fallback: String.LocalizationValue) -> String {
        String(localized: LocalizedStringResource(key, defaultValue: fallback, locale: locale))
    }
    var body: some View {
        let flow = original.flow, review = flow.review
        NavigationStack {
            Form {
                Section {
                    Text(verbatim: original.opening.chapterName).accessibilityIdentifier("projectStoryAudio.chapter")
                    Text(text("projectStoryAudio.scope", "Choose an mp3, m4a or aac file up to 10 MB. Nothing is uploaded until you tap Upload. If you cancel, the current audio stays."))
                    Text(verbatim: original.opening.savedReference).textSelection(.enabled).accessibilityIdentifier("projectStoryAudio.savedReference")
                    if let name = original.opening.savedFilename { Text(verbatim: name).accessibilityIdentifier("projectStoryAudio.savedFilename") }
                    Button { Task { await model.choose() } } label: { Text(verbatim: text("projectStoryAudio.choose", "Choose an audio file")) }
                        .buttonStyle(.bordered).controlSize(.large)
                        .disabled(!flow.canPick).accessibilityIdentifier("projectStoryAudio.choose")
                    if !flow.matchesCapturedDraft && !flow.alreadyApplied {
                        Text(text("projectStoryAudio.changed", "The story changed while this was open. Finish adding any uploaded audio, then close and reopen this block to choose another file."))
                    }
                    if model.selectionFailed { Text(text("projectStoryAudio.selectionFailed", "This file couldn't be used. Choose an mp3, m4a or aac file up to 10 MB. The current audio is unchanged.")) }
                }
                if let review {
                    Section {
                        Text(verbatim: review.audio.filename).accessibilityIdentifier("projectStoryAudio.filename")
                        LabeledContent(text("projectStoryAudio.bytes", "File size"), value: Int64(review.audio.bytes.count).formatted(.byteCount(style: .file)))
                            .accessibilityIdentifier("projectStoryAudio.bytes")
                        Text(text("projectStoryAudio.inspection", "Only the filename extension and measured byte count have been checked. Playback and duration have not been verified. This file has not been uploaded."))
                            .accessibilityIdentifier("projectStoryAudio.notUploaded")
                        Button { model.upload(review) } label: { Text(verbatim: text("projectStoryAudio.upload", "Upload")) }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                            .disabled(!flow.canUpload(review)).accessibilityIdentifier("projectStoryAudio.upload")
                        Button { model.cancel(review) } label: { Text(verbatim: text("projectStoryAudio.cancelLocal", "Cancel this local selection")) }
                            .buttonStyle(.borderless).controlSize(.large)
                            .disabled(flow.busy).accessibilityIdentifier("projectStoryAudio.cancelLocal")
                    }
                }
                if flow.hasUnstoredReceipt {
                    Section {
                        Text(text("projectStoryAudio.unstored", "The upload returned a reference, but its receipt could not be saved on this device. Save that receipt before applying it. This recovery copy lasts only for the current app session."))
                        Button { model.persistReceipt() } label: { Text(verbatim: text("projectStoryAudio.saveReceipt", "Save the received audio receipt")) }
                            .buttonStyle(.bordered).controlSize(.large)
                            .disabled(!flow.canPersistReceipt).accessibilityIdentifier("projectStoryAudio.saveReceipt")
                    }
                }
                if let receipt = flow.receipt {
                    Section {
                        Text(verbatim: receipt.filename).accessibilityIdentifier("projectStoryAudio.uploadedFilename")
                        Text(verbatim: receipt.reference).textSelection(.enabled).accessibilityIdentifier("projectStoryAudio.reference")
                        Text(text("projectStoryAudio.referenceScope", "This is the existing upload API's returned reference. It does not establish playback, media ownership, an immutable asset version, or release approval."))
                        if !flow.referenceFitsStory { Text(text("projectStoryAudio.referenceTooLong", "This audio link is too long to add to the story. Choose another file.")) }
                        Button { model.apply() } label: { Text(verbatim: text("projectStoryAudio.apply", "Add to story")) }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                            .disabled(!flow.canApply).accessibilityIdentifier("projectStoryAudio.apply")
                    }
                }
                if flow.unresolvedUploadCount > 0 && !flow.hasUnstoredReceipt {
                    Text(text("projectStoryAudio.unknown", "An upload has no saved response and may have reached the server. This API has no upload-status check. A new explicitly selected upload creates another attempt; none is retried automatically."))
                        .accessibilityIdentifier("projectStoryAudio.unknown")
                }
                if flow.state == .localSaveFailed { Text(text("projectStoryAudio.localFailed", "Local saving did not complete. The received reference is retained. Retry applying it locally; no upload will be sent.")) }
                if flow.state == .failed { Text(text("projectStoryAudio.failed", "The local receipt could not be verified. Existing audio references are retained.")) }
                if flow.state == .unauthorized {
                    Section {
                        Text(text("projectStoryAudio.unauthorized", "Sign in again to upload audio."))
                        if rootSignIn.isAvailable {
                            Button { signInFromSheet() } label: { Text("mp.common.signIn") }
                                .buttonStyle(.borderedProminent)
                                .accessibilityIdentifier("projectStoryAudio.signIn")
                        }
                    }
                }
                if flow.state == .uploading { CYLoadingState(messageIdentifier: "projectStoryAudio.uploading").listRowBackground(Color.clear) }
            }
            .navigationTitle(text("projectStoryAudio.title", "Story audio")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button(text("projectStoryAudio.close", "Close")) { model.close(); close() }.accessibilityIdentifier("projectStoryAudio.close")
            } }
        }
        .background(RetainedImagePresenterHost(host: model.pickerHost).frame(width: 0, height: 0))
        .onAppear { model.load() }
        .onDisappear { model.close(); close() }
    }

    /// k60-states #622 (F21 in a sheet, as #623): close this sheet first, then open the root sign-in sheet over
    /// the story editor, so the player is never left on a text-only 请重新登录 line.
    private func signInFromSheet() {
        let signIn = rootSignIn
        model.close()
        close()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            signIn()
        }
    }
}

/// Only references already frozen in the prepared wire payload; no editable draft recomputation.
struct ProjectStoryAudioPreparedReferences: View {
    let payload: [String: ProjectEditJSON]
    private struct Row: Identifiable { let id: String, reference: String }
    private var rows: [Row] {
        (payload["chapters"]?.array ?? []).enumerated().flatMap { chapter, raw in
            (raw.object?["blocks"]?.array ?? []).enumerated().compactMap { block, raw -> Row? in
                guard raw.object?["type"]?.text == "audio", let reference = raw.object?["url"]?.text else { return nil }
                return .init(id: "\(chapter).\(block)", reference: reference)
            }
        }
    }
    var body: some View {
        if !rows.isEmpty {
            Section("projectEdit.audioReference") {
                ForEach(rows) { row in Text(verbatim: row.reference).textSelection(.enabled).accessibilityIdentifier("projectStoryAudio.prepared." + row.id) }
            }
        }
    }
}
