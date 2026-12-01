import SwiftUI

/// Associated-play rows. A positive public template id plus a destination opens
/// the public template detail. Without either, the row stays a label.
struct ActivityAssociatedPlaysSection: View {
    let plays: [ActivityAssociatedPlay]
    var templateDestination: ((Int) -> AnyView)? = nil
    var body: some View {
        if !plays.isEmpty {
            Section("activityAssociated.title") {
                // Preserve returned order/repetitions. The public id never merges rows.
                ForEach(Array(plays.enumerated()), id: \.offset) { index, play in
                    row(index: index, play: play)
                }
            }.accessibilityIdentifier("activityAssociated.section")
        }
    }
    @ViewBuilder private func row(index: Int, play: ActivityAssociatedPlay) -> some View {
        if let id = play.publicTemplateID, let templateDestination {
            NavigationLink { templateDestination(id) } label: {
                ActivityAssociatedPlayRow(play: play).questifyCardListRow()
            }
            .accessibilityIdentifier("activityAssociated.row.\(index)")
        } else {
            ActivityAssociatedPlayRow(play: play)
                .questifyCardListRow()
                .accessibilityIdentifier("activityAssociated.row.\(index)")
        }
    }
}

struct ActivityAssociatedPlayRow: View {
    let play: ActivityAssociatedPlay
    var body: some View {
        // MP scene-play-activity-detail/index.wxml:72 + index.js:274: title, then one `N人 · M 分钟` meta line;
        // a missing player count or a zero/missing duration is left out (j1 F11), never 「— · 0 分钟」.
        VStack(alignment: .leading, spacing: 4) {
            if let title = play.title { Text(verbatim: title).font(.headline) }
            else { Text("activityAssociated.untitled").font(.headline) }
            if let meta { meta.font(.subheadline).foregroundStyle(.secondary) }
        }.fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .questifyCardSurface()
    }
    private var meta: Text? {
        var parts: [Text] = []
        if let players = play.players {
            parts.append(players.hasSuffix("人") ? Text(verbatim: players) : Text("activityAssociated.meta.players \(players)"))
        }
        if let minutes = play.durationMinutes, minutes > 0 {
            parts.append(Text("activityAssociated.meta.minutes \(minutes.formatted(.number))"))
        }
        guard var line = parts.first else { return nil }
        for part in parts.dropFirst() { line = line + Text(verbatim: " · ") + part }
        return line
    }
}
