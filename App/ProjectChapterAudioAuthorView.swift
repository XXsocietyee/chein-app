import SwiftUI

@MainActor struct ProjectChapterAudioAuthorView: View {
    let original: ProjectChapterAudioPresentation.Presentation
    let close: () -> Void
    @Environment(\.rootSignIn) private var rootSignIn
    @StateObject private var model: ProjectStoryAudioAuthorModel
    init(original: ProjectChapterAudioPresentation.Presentation, picker: (any ProjectStoryAudioSelecting)? = nil,
         apply: @escaping (ProjectChapterAudioPresentation.Presentation) -> Void, close: @escaping () -> Void) {
        self.original = original; self.close = close
        _model = StateObject(wrappedValue: .init(flow: original.flow, picker: picker,
            permitsPicker: { original.opening.source.permitsPicker(session: original.opening.lease.session) }, apply: { apply(original) }))
    }
    var body: some View {
        let flow = model.flow, review = flow.review
        NavigationStack {
            DiscoverLiquidForm {
                Section {
                    Text(verbatim: original.opening.chapterName)
                    Text("projectChapterAudio.selectionScope", tableName: "ProjectChapterAudio")
                    Text(verbatim: original.opening.savedReference).textSelection(.enabled)
                    Button { Task { await model.choose() } } label: { Text("projectStoryAudio.choose") }
                        .disabled(!flow.canPick).accessibilityIdentifier("projectChapterAudio.choose")
                    if !flow.matchesCapturedDraft && !flow.alreadyApplied { Text("projectChapterAudio.changed", tableName: "ProjectChapterAudio") }
                    if model.selectionFailed { Text("projectStoryAudio.selectionFailed") }
                }
                if let review {
                    Section {
                        Text(verbatim: review.audio.filename)
                        LabeledContent("projectStoryAudio.bytes", value: Int64(review.audio.bytes.count).formatted(.byteCount(style: .file)))
                        Text("projectStoryAudio.inspection")
                        Button { model.upload(review) } label: { Text("projectStoryAudio.upload") }.disabled(!flow.canUpload(review))
                            .accessibilityIdentifier("projectChapterAudio.upload")
                        Button(role: .cancel) { model.cancel(review) } label: { Text("projectStoryAudio.cancelLocal") }.disabled(flow.busy)
                    }
                }
                if flow.hasUnstoredReceipt {
                    Section {
                        Text("projectStoryAudio.unstored")
                        Button { model.persistReceipt() } label: { Text("projectStoryAudio.saveReceipt") }.disabled(!flow.canPersistReceipt)
                    }
                }
                if let receipt = flow.receipt {
                    Section {
                        Text(verbatim: receipt.filename)
                        Text(verbatim: receipt.reference).textSelection(.enabled)
                        Text("projectStoryAudio.referenceScope")
                        if !flow.referenceFitsTarget { Text("projectChapterAudio.receiptTooLong", tableName: "ProjectChapterAudio") }
                        Button { model.apply() } label: { Text("projectChapterAudio.apply", tableName: "ProjectChapterAudio") }
                            .disabled(!flow.canApply).accessibilityIdentifier("projectChapterAudio.apply")
                    }
                }
                if flow.unresolvedUploadCount > 0 && !flow.hasUnstoredReceipt { Text("projectStoryAudio.unknown") }
                if flow.state == .localSaveFailed { Text("projectStoryAudio.localFailed") }
                if flow.state == .failed { Text("projectStoryAudio.failed") }
                if flow.state == .unauthorized {
                    Section {
                        Text("projectStoryAudio.unauthorized")
                        if rootSignIn.isAvailable {
                            Button { signInFromSheet() } label: { Text("mp.common.signIn") }
                                .buttonStyle(.cy(.primary))
                                .accessibilityIdentifier("projectChapterAudio.signIn")
                        }
                    }
                }
                if flow.state == .uploading { ProgressView() }
            }
            .navigationTitle(Text("projectChapterAudio.title", tableName: "ProjectChapterAudio")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("projectStoryAudio.close") { model.close(); close() }
            } }
        }
        .background(RetainedImagePresenterHost(host: model.pickerHost).frame(width: 0, height: 0))
        .onAppear { model.load() }
        .onDisappear { model.close(); close() }
    }

    /// k60-states #623 (F21 in a sheet, as #417): close this sheet first, then open the root sign-in sheet over
    /// the chapter page, so the player is never left on a text-only 请重新登录 line.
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
