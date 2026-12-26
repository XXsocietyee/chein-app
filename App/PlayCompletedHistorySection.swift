import SwiftUI

/// `_loadCompletedHistory`: after the route loads, `GET api/play/history` returns the run's already-earned
/// chapters. Chapters the live route no longer lists are appended to the chapter cards as read-only
/// 「已完成章节」 cards (`play-history.js project()`); this renders those cards. A failed or mismatched read
/// shows nothing — never a partial history.
@MainActor struct PlayCompletedHistorySection: View {
    let routeSessionID: Int?
    let liveChapterIDs: Set<Int>
    @Environment(\.playRuntimeGap) private var binding
    /// The last answered read and the run it belongs to; `history` is nil when that read failed or did not match.
    @State private var answer: (scope: PlayHistoryScope, history: PlayHistoryProjection?)?

    /// nil while there is no run to read: then nothing is drawn and nothing is read.
    private var scope: PlayHistoryScope? {
        guard let binding, let owner = binding.ownerID else { return nil }
        return PlayHistoryScope(owner: owner, activityID: binding.activityID, topicID: binding.topicID, routeSessionID: routeSessionID)
    }

    private func missing(_ history: PlayHistoryProjection?) -> [PlayHistoryProjection.Chapter] {
        (history?.chapters ?? []).filter { !liveChapterIDs.contains($0.id) && !$0.lines.isEmpty }
    }

    var body: some View {
        if let scope {
            if let answer, answer.scope == scope {
                chapters(missing(answer.history))
            } else {
                // The read hangs on this row: SwiftUI runs no `.task` on a view that draws nothing.
                Section {
                    chapterLabel
                        .redacted(reason: .placeholder)
                        .cySkeletonShimmer()
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("playx.loading"))
                        .accessibilityIdentifier("playHistory.loading")
                        .task(id: scope) { await load(scope) }
                }
            }
        }
    }

    private var chapterLabel: some View {
        Label { Text("playHistory.chapter") } icon: { Image(systemName: "book.closed").accessibilityHidden(true) }
    }

    @ViewBuilder private func chapters(_ missing: [PlayHistoryProjection.Chapter]) -> some View {
        if !missing.isEmpty {
            Section("playHistory.title") {
                ForEach(Array(missing.enumerated()), id: \.element.id) { index, chapter in
                    DisclosureGroup {
                        ForEach(Array(chapter.lines.enumerated()), id: \.offset) { _, line in
                            Text(verbatim: line).cyText(.body).foregroundStyle(CYColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                        }
                    } label: {
                        chapterLabel
                            .accessibilityLabel(Text("playHistory.chapter") + Text(verbatim: ", ") + Text("a11y.value.ofTotal \(index + 1) \(missing.count)"))
                    }
                    .accessibilityIdentifier("playHistory.chapter.\(chapter.id)")
                }
            }
        }
    }

    private func load(_ scope: PlayHistoryScope) async {
        guard let binding, let client = binding.client() else { answer = (scope, nil); return }
        let read = await PlayHistoryProjection.read(client: client, scope: scope, configVersion: nil)
        guard !Task.isCancelled, binding.ownerID == scope.owner else { return }
        answer = (scope, read)
    }
}
