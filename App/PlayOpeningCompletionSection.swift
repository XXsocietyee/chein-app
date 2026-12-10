import SwiftUI

/// Opening chapter 出发 (mini-program `continueChapterStory`). Shown only while the
/// server reports a pending opening; the write needs explicit confirmation and an
/// unknown result is settled by re-reading the route, never by resubmitting.
@MainActor struct PlayOpeningCompletionSection: View {
    @Bindable var model: PlayOpeningCompletionCoordinator

    var body: some View {
        if PlayOpeningGate.suppressesCompletion(model.route) || model.phase != .idle {
            Section {
                content
            } header: {
                Text("playx.opening.title").accessibilityIdentifier("playx.opening")
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .disabled:
            Text("playx.opening.disabled").accessibilityIdentifier("playx.opening.disabled")
        case .loading, .submitting:
            ProgressView("playx.loading")
        case .finishPlayFirst:
            Text("playx.opening.finishFirst").accessibilityIdentifier("playx.opening.finishFirst")
            departButton
        case .reviewing:
            Text("playx.opening.review").accessibilityIdentifier("playx.opening.review")
            primaryButton("playx.opening.confirm", identifier: "playx.opening.confirm") { Task { await model.confirm() } }
            Button("playx.opening.cancel", role: .cancel) { model.cancelReview() }
                .accessibilityIdentifier("playx.opening.cancel")
        case .departed:
            Text("playx.opening.departed").accessibilityIdentifier("playx.opening.departed")
        case .rejected(let message, _):
            if let message, !message.isEmpty { Text(verbatim: message).accessibilityIdentifier("playx.opening.rejected") }
            else { Text("playx.opening.saveFailed").accessibilityIdentifier("playx.opening.rejected") }
            departButton
        case .unknown:
            Text("playx.opening.unknown").accessibilityIdentifier("playx.opening.unknown")
            Button("playx.opening.readBack") { Task { await model.readBack() } }
                .accessibilityIdentifier("playx.opening.readBack")
        case .failed:
            CYSectionFailure {
                Text("playx.opening.loadFailed")
            } actions: {
                Button("playx.refresh") { Task { await model.load() } }
                    .accessibilityIdentifier("playx.opening.refresh")
            }
        case .idle:
            departButton
        }
    }

    private var departButton: some View {
        primaryButton("playx.opening.depart", identifier: "playx.opening.depart") { model.depart(chapterIsOpening: true) }
    }

    /// The section's one white primary (v3 §5): 出发 or, while reviewing, 确认出发 — the phases never show together.
    private func primaryButton(_ title: LocalizedStringKey, identifier: String, action: @escaping @MainActor () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.cy(.primary)).accessibilityIdentifier(identifier)
    }
}
