import CheinDesign
import L19Games
import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 新生活总结 on the live play page: the player's saved tags of this route with 撤回此标签, and what the server wrote for
/// them. The page is the app's existing `PlayOperatingSummaryView` on the coordinator `AppSession` already makes.
/// Saving a tag and changing its value stay on the stop's own result: only that answer names the purpose, the recipient
/// and the other values.
@MainActor @Observable final class PlayLiveTagRun {
    /// The server has answered with a summary that holds something. Remembered, so a later failed read keeps the row and
    /// the page says so, and so this never reads while the page is open.
    private(set) var hasSummary = false
    private(set) var hasTags = false
    @ObservationIgnored private var answered = false
    @ObservationIgnored private var looked: PlayInteractionContext?

    /// Once per read of the play, until there is something to show. A route without a preference stop saves no new tag, so
    /// one empty answer is enough for it. Called while a view draws: nothing observed is written before the task runs.
    func look(session: AppSession, runtime: PlayExperienceCoordinator) {
        guard !hasSummary, let snapshot = runtime.snapshot, let context = runtime.interactionContext, context != looked,
              !answered || snapshot.result.nodes.contains(where: { $0.validationMethod == 6 }),
              let topicID = snapshot.result.topicID, let model = session.playOperatingSummary(topicID: topicID) else { return }
        looked = context
        Task {
            await model.load()
            guard model.issue == nil, let summary = model.summary else { return }
            answered = true
            hasTags = !summary.tags.isEmpty
            if !summary.isEmpty { hasSummary = true }
        }
    }
}

@MainActor enum PlayLiveTags {
    /// The tool's page. A finished run has no tools sheet: there it is one row that opens the same page, and nil while the
    /// server has nothing for this player.
    static func page(session: AppSession, tags: PlayLiveTagRun, runtime: PlayExperienceCoordinator, topicID: Int?) -> AnyView? {
        guard let topicID = topicID ?? runtime.snapshot?.result.topicID else { return nil }
        let page = PlayLiveTagsPage(runtime: runtime) { [weak session] in session?.playOperatingSummary(topicID: topicID) }
        guard runtime.snapshot?.availability == .completed else { return AnyView(page) }
        tags.look(session: session, runtime: runtime)
        return tags.hasSummary ? AnyView(PlayLiveTagsRow(page: page)) : nil
    }
}

/// `PlayOperatingSummaryView` for the play as it is read now. The view keeps the read it was opened with, so a new read of
/// the play (back from the background) opens it anew instead of leaving it on 账号已变化.
@MainActor struct PlayLiveTagsPage: View {
    let runtime: PlayExperienceCoordinator
    let find: () -> PlayOperatingSummaryCoordinator?

    var body: some View {
        Group {
            if let read = runtime.makeInteractionLifetime()?.identity, let summary = find(),
               let source = PlayOperatingSummarySource(runtime: runtime, summary: summary) {
                PlayOperatingSummaryView(model: summary, sourceIsCurrent: { source.accepts(runtime, summary: summary, currentSummary: find) })
                    .id(read)
            } else if runtime.phase == .loading {
                CYSkeleton(variant: .row, label: "playx.loading")
                    .padding(CYSpacing.pageHorizontal)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                CYEmptyState(systemImage: "tag", "mp.common.loadFailed", actionTitle: "mp.common.reload",
                             actionIdentifier: "play.live.tags.reload", action: reload)
            }
        }
        .navigationTitle(Text("playx.os.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func reload() {
        guard runtime.phase != .submitting else { return }
        Task { await runtime.load() }
    }
}

/// The way in on the finish page.
@MainActor private struct PlayLiveTagsRow: View {
    let page: PlayLiveTagsPage
    @Environment(\.locale) private var locale
    @State private var open = false

    var body: some View {
        CheinRow(appLocalized("playx.os.title", locale: locale), subtitle: appLocalized("playx.os.private", locale: locale)) { open = true }
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .accessibilityIdentifier("play.finish.tags")
            .sheet(isPresented: $open) {
                NavigationStack {
                    page.toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("action.close") { open = false }
                                .accessibilityIdentifier("play.finish.tags.close")
                        }
                    }
                }
            }
    }
}
