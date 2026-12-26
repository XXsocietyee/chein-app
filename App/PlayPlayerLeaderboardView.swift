import SwiftUI

/// In-play board on the play page (`gmod__leaderboard` in `pages/play/index.wxml`).
/// Distinct from the companion and advanced-game boards. No team drill-down or reward action.
struct PlayPlayerLeaderboardView: View {
    let state: PlayPlayerLeaderboardState
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYDS.Space.x2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYDS.Space.x2))
    }

    var body: some View {
        Group {
            switch state {
            case .hidden:
                EmptyView()
            case .unconfirmed:
                Section("playerLeaderboard.title") {
                    Text("playerLeaderboard.unconfirmed").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        .accessibilityIdentifier("playerLeaderboard.unconfirmed")
                }
            case .empty:
                Section("playerLeaderboard.title") {
                    CYEmptyState(systemImage: "trophy", "playerLeaderboard.empty")
                        .accessibilityIdentifier("playerLeaderboard.empty")
                }
            case .entries(let entries):
                Section {
                    ForEach(entries) { entry in
                        rowLayout {
                            Text(verbatim: String(entry.rank))
                                .cyText(.caption, monospacedDigit: true)
                                .foregroundStyle(CYColor.textSecondary)
                                .accessibilityLabel(Text("playTools.boardRank \(entry.rank)"))
                            name(entry)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(verbatim: locale.pick("\(entry.score) 次协作", entry.score == 1 ? "1 collaboration" : "\(entry.score) collaborations"))
                                .cyText(.caption, monospacedDigit: true)
                                .foregroundStyle(CYColor.textSecondary)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("playerLeaderboard.team.\(entry.id)")
                    }
                } header: {
                    Text("playerLeaderboard.title")
                }
            }
        }.privacySensitive().accessibilityIdentifier("playerLeaderboard.readback")
    }

    @ViewBuilder private func name(_ entry: PlayPlayerLeaderboardEntry) -> some View {
        if let displayName = entry.displayName {
            Text(verbatim: displayName).cyText(.label).foregroundStyle(CYColor.textPrimary)
        } else {
            Text("playerLeaderboard.team").cyText(.label).foregroundStyle(CYColor.textPrimary)
        }
    }
}
