import CheinRoute
import SwiftUI

/// RTEAMS-1 (MP pages/topic/index wxml:264-279, js `_loadTeams` / `openTeamLobby`): under the brands, the 组队 card —
/// 已组 N 支队伍 · 还差 M 人, up to five of this topic's teams near the first stop with coordinates
/// (`GET /api/team/nearby`, 20 km, filtered by topicId). Signed-out, no stop coordinates, a failed read or no team
/// hides the whole block. A joined city-orienteering topic (`is_join == 1`, productType 1) taps into
/// 我的队伍 · 本场招募 (`OrientLobbyTeamsView`, by activity when a team has one, else by topic).
struct TopicTeamsSource {
    let read: @MainActor (_ latitude: Double, _ longitude: Double) async -> [NearbyTeam]?
    let lobby: @MainActor (_ ownerType: Int, _ ownerID: Int, _ scope: String) -> AnyView
}

private struct TopicTeamsSourceKey: EnvironmentKey { static let defaultValue: TopicTeamsSource? = nil }
extension EnvironmentValues {
    var topicTeamsSource: TopicTeamsSource? {
        get { self[TopicTeamsSourceKey.self] }
        set { self[TopicTeamsSourceKey.self] = newValue }
    }
}

@MainActor struct TopicTeamsCard: View {
    @Environment(\.locale) private var locale
    /// a11y-dt r3: team name and meeting place wrap to 2 lines at AX sizes instead of truncating.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let topic: TopicDetail
    @Environment(\.topicTeamsSource) private var source
    @State private var teams: [NearbyTeam] = []
    @State private var loadedTopic: Int?
    /// QA-1226 F21: the topic whose first read has ended (teams, none, or a failed read).
    @State private var readTopic: Int?

    private var rows: [NearbyTeam] { loadedTopic == topic.id ? Array(teams.prefix(5)) : [] }
    private var canOpen: Bool { topic.isSignUp && topic.productType == 1 && source != nil }
    /// A lifecycle modifier on an empty group never fires: until the first read ends, an invisible line keeps the
    /// group drawn so `.task` runs. Afterwards no team (or no read) hides the whole block, as before.
    private var waiting: Bool { source != nil && readTopic != topic.id }

    var body: some View {
        Group {
            if !rows.isEmpty {
                Section("topic.teams.title") {
                    // A NavigationLink, not a destination modifier: this card sits inside the topic List (lazy container).
                    if canOpen {
                        NavigationLink { lobbyDestination } label: { card }
                            .accessibilityIdentifier("topic.teams.card")
                    } else {
                        card.accessibilityElement(children: .combine).accessibilityIdentifier("topic.teams.card")
                    }
                }
            } else if waiting {
                Color.clear
                    .frame(height: 0)
                    .accessibilityHidden(true)
            }
        }
        .task(id: topic.id) { await load() }
    }

    private var card: some View {
        let need = rows.reduce(0) { $0 + missing($1) }
        return VStack(alignment: .leading, spacing: CYSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("topic.teams.count \(rows.count)").font(.headline)
                Spacer(minLength: CYSpacing.sm)
                if need > 0 { Text("topic.teams.need \(need)").font(.subheadline).monospacedDigit().foregroundStyle(.tint) }
            }
            ForEach(rows) { team in
                HStack(spacing: CYSpacing.sm) {
                    NearbyTeamFaces(count: max(1, min(3, team.memberAvatars.count)))
                    VStack(alignment: .leading, spacing: CYSpacing.xxs) {
                        Text(verbatim: title(team)).foregroundStyle(.primary).lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                        if !subLine(team).isEmpty {
                            Text(verbatim: subLine(team)).font(.subheadline).foregroundStyle(.secondary).lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                        }
                    }
                    Spacer(minLength: CYSpacing.sm)
                    VStack(alignment: .trailing, spacing: CYSpacing.xxs) {
                        Text(verbatim: team.maxMembers > 0 ? "\(team.joinedCount)/\(team.maxMembers)" : "\(team.joinedCount)")
                            .monospacedDigit().foregroundStyle(.primary)
                        if missing(team) > 0 {
                            Text("topic.teams.need \(missing(team))").font(.subheadline).monospacedDigit().foregroundStyle(.tint)
                        }
                    }
                }
            }
            if canOpen {
                Text("topic.teams.viewAll").foregroundStyle(.tint)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var lobbyDestination: some View {
        if let source {
            let row = rows.first { ($0.activityID ?? 0) > 0 }
            if let activity = row?.activityID { source.lobby(2, activity, scope(row)) } else { source.lobby(1, topic.id, topic.name) }
        }
    }

    private func title(_ team: NearbyTeam) -> String {
        if !team.title.isEmpty { return team.title }
        if !team.activityName.isEmpty { return team.activityName }
        return String(localized: LocalizedStringResource("topic.teams.untitled", locale: locale))
    }

    /// MP `buildTeams` sub: start time (read as China time, as the server writes it; shown by the
    /// event rule, `CheinZone.place`) · meeting place; either may be missing.
    private func subLine(_ team: NearbyTeam) -> String {
        [startText(team), team.addressName].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func startText(_ team: NearbyTeam) -> String {
        let china = TimeZone(identifier: "Asia/Shanghai") ?? .current
        guard let date = team.startDate?.date(timeZone: china) else { return "" }
        let style = Date.FormatStyle(locale: locale, timeZone: PlaceTimeLive.teamZone(topic) ?? CheinZone.fixed(CheinZone.place(nil))).month(.defaultDigits).day().hour().minute()
        return date.formatted(style) + PlaceTimeLive.teamSuffix(topic, at: date)
    }

    /// MP `openTeamLobby` scope: 主题名 · 那一场的开始时间 场 (topic name only when the team has no start time).
    private func scope(_ row: NearbyTeam?) -> String {
        guard let row, !startText(row).isEmpty else { return topic.name }
        return String(localized: LocalizedStringResource("topic.teams.scope \(topic.name) \(startText(row))", locale: locale))
    }

    private func missing(_ team: NearbyTeam) -> Int { team.maxMembers > team.joinedCount ? team.maxMembers - team.joinedCount : 0 }

    private func load() async {
        teams = []; loadedTopic = nil
        let captured = topic.id
        guard let source else { readTopic = captured; return }
        let point = topic.chapters.lazy.flatMap(\.nodes).first { node in
            guard let lat = node.latitude, let lng = node.longitude else { return false }
            return lat.isFinite && lng.isFinite && (lat != 0 || lng != 0)
        }
        guard let latitude = point?.latitude, let longitude = point?.longitude else { readTopic = captured; return }
        let result: [NearbyTeam]? = await source.read(latitude, longitude)
        guard !Task.isCancelled, captured == topic.id else { return }
        if let result {
            teams = result.filter { $0.topicID == captured }
            loadedTopic = captured
        }
        readTopic = captured
    }
}
