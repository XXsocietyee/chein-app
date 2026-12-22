import CheinDesign
import SwiftUI

// r17 L15 team social layer (mini-program cy-team-social + director takeover). Hidden unless the shipped
// China composition built the player grant (`playerGapService`) and the server says this player is in a team.

private struct TeamSocialKey: EnvironmentKey { static let defaultValue: TeamSocialCoordinator? = nil }
extension EnvironmentValues {
    /// Set by `TeamSocialHostModifier` only while the player is in a team; the accusation kit reads it for 全队投票.
    var teamSocial: TeamSocialCoordinator? {
        get { self[TeamSocialKey.self] }
        set { self[TeamSocialKey.self] = newValue }
    }
}

/// Polls `GET /api/team/social/state` every 6 s while the scene is active and opens the read-only team sheet.
/// With the sheet open the poll asks for the teammates' progress (`progress=1`).
@MainActor struct TeamSocialHostModifier: ViewModifier {
    let activityID: Int?
    let nodeID: Int?
    @Environment(\.playerGapService) private var service
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: TeamSocialCoordinator?
    @State private var panel = false
    /// Bumped when a stop opens after polling stopped for a lone player.
    @State private var round = 0

    private var live: TeamSocialCoordinator? { model?.state.available == true ? model : nil }

    /// The chip names the open vote (mini-program 「队伍 · 全队指认」) or just 队伍.
    static func chipKey(_ state: TeamSocialState) -> String {
        guard let vote = state.vote, !vote.closed else { return "teamSocial.title" }
        return vote.kind == .imposter ? "teamSocial.vote.imposter" : "teamSocial.vote.accuse"
    }

    func body(content: Content) -> some View {
        content
            .environment(\.teamSocial, live)
            .safeAreaInset(edge: .top, spacing: 0) {
                if let live {
                    HStack(spacing: CYSpacing.sm) {
                        Spacer(minLength: 0)
                        let voting = live.state.vote.map { !$0.closed } == true
                        Button { panel = true } label: {
                            Label(LocalizedStringKey(Self.chipKey(live.state)), systemImage: "person.3")
                        }
                        .buttonStyle(CYPillButtonStyle(style: voting ? .primary : .tertiary, fullWidth: false))
                        .accessibilityIdentifier("teamSocial.open")
                    }
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.vertical, CYSpacing.xs)
                }
            }
            .sheet(isPresented: $panel) { if let model { TeamSocialPanel(model: model) } }
            .task(id: "\(activityID ?? 0)|\(scenePhase == .active)|\(round)|\(panel)") {
                guard let activityID, activityID > 0, let service, scenePhase == .active else { return }
                let coordinator = model?.activityID == activityID ? model! : TeamSocialCoordinator(service: service, activityID: activityID)
                model = coordinator
                while !Task.isCancelled {
                    await coordinator.refresh(progress: panel)
                    if coordinator.alone { return }
                    try? await Task.sleep(nanoseconds: PlayerGapService.teamSocialPollSeconds * 1_000_000_000)
                }
            }
            .onChange(of: nodeID) { _, id in
                if id != nil, model?.alone == true { round += 1 }
            }
    }
}

/// r17 L15 on the launch line's play screen (CheinUI `L19LivePlay`, via `L19GamesData.l19TeamEntry`): the 队伍 button
/// on that screen's tokens and the same read-only team sheet. Polls every 6 s while the scene is active; with the sheet
/// open it asks for the teammates' progress. Draws nothing until the server says this player is in a team.
@MainActor struct TeamSocialL19Entry: View {
    let model: TeamSocialCoordinator
    @Environment(\.scenePhase) private var scenePhase
    @State private var panel = false

    var body: some View {
        // A zero-size anchor keeps the poll alive while the chip is hidden (an empty Group never appears, so its task
        // would never start). The anchor takes no space and VoiceOver skips it.
        ZStack(alignment: .trailing) {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            if model.state.available {
                let voting = model.state.vote.map { !$0.closed } == true
                Button { panel = true } label: {
                    Label(LocalizedStringKey(TeamSocialHostModifier.chipKey(model.state)), systemImage: "person.3")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(voting ? CheinColor.primaryText : CheinColor.textPrimary)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(voting ? CheinColor.primaryFill : CheinColor.surface, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("teamSocial.open")
            }
        }
        .sheet(isPresented: $panel) { TeamSocialPanel(model: model) }
        // A lone player stops polling; the play read asks again when a stop is opened (`L19GamesLive.l19Play`).
        .task(id: "\(scenePhase == .active)|\(panel)|\(model.alone)") {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                await model.refresh(progress: panel)
                if model.alone { return }
                try? await Task.sleep(nanoseconds: PlayerGapService.teamSocialPollSeconds * 1_000_000_000)
            }
        }
    }
}

/// The team sheet: each teammate's progress (read-only), the secret role and its meeting when the route turned
/// imposter mode on, and the vote with its recap.
@MainActor struct TeamSocialPanel: View {
    @Bindable var model: TeamSocialCoordinator
    @State private var peek = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let state = model.state
                if let members = state.members, !members.isEmpty {
                    Section { ForEach(members) { TeamSocialMemberRow(member: $0) } }
                }
                if state.imposterOn {
                    Section {
                        Button { peek.toggle() } label: {
                            Group {
                                if !peek { Text("teamSocial.imposter.peek") }
                                else if state.imposterRole == .imposter { Text("teamSocial.imposter.you \(state.imposterGoal ?? "")") }
                                else { Text("teamSocial.imposter.crew") }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .foregroundStyle(.primary)
                        .privacySensitive()
                        .accessibilityIdentifier("teamSocial.secret")
                        if state.canOpenImposterVote {
                            Button("teamSocial.imposter.meeting") { Task { await model.openImposterVote() } }
                                .disabled(model.busy)
                                .accessibilityIdentifier("teamSocial.meeting")
                        }
                    }
                }
                if let vote = state.vote { voteSection(vote, state: state) }
            }
            .navigationTitle(Text("teamSocial.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("teamSocial.done") { dismiss() } } }
            .alert(Text("teamSocial.failed"), isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.clearMessage() } })) {
                Button("teamSocial.done", role: .cancel) { model.clearMessage() }
            } message: { if let text = model.message { Text(verbatim: text) } }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder private func voteSection(_ vote: TeamSocialState.Vote, state: TeamSocialState) -> some View {
        Section {
            if !vote.closed {
                ForEach(vote.options) { option in
                    Button { Task { await model.cast(option.id) } } label: {
                        HStack {
                            Text(verbatim: option.label)
                            Spacer(minLength: 0)
                            if vote.myChoice == option.id { Image(systemName: "checkmark").accessibilityHidden(true) }
                        }
                    }
                    .foregroundStyle(.primary)
                    .disabled(model.busy)
                    .accessibilityAddTraits(vote.myChoice == option.id ? .isSelected : [])
                    .accessibilityIdentifier("teamSocial.option.\(option.id)")
                }
                Text("teamSocial.vote.progress \(vote.voted) \(vote.total)").font(.footnote).foregroundStyle(.secondary)
                if state.canCloseVote {
                    Button("teamSocial.vote.close") { Task { await model.closeVote() } }
                        .disabled(model.busy)
                        .accessibilityIdentifier("teamSocial.closeVote")
                }
            } else if let result = vote.result {
                Group {
                    if result.tie || result.label == nil { Text("teamSocial.vote.tie") } else { Text("teamSocial.vote.picked \(result.label ?? "")") }
                }
                .font(.headline)
                if let reveal = result.imposter {
                    Group {
                        if reveal.caught { Text("teamSocial.reveal.caught \(reveal.name) \(reveal.goal)") }
                        else { Text("teamSocial.reveal.escaped \(reveal.name) \(reveal.goal)") }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("teamSocial.reveal")
                }
                ForEach(result.tally) { row in Text("teamSocial.vote.count \(row.label) \(row.count)").font(.footnote) }
                ForEach(result.ballots) { row in Text("teamSocial.vote.ballot \(row.name) \(row.label)").font(.footnote).foregroundStyle(.secondary) }
            }
        } header: {
            Text(vote.kind == .imposter ? "teamSocial.vote.imposter" : "teamSocial.vote.accuse")
        }
    }
}

/// One teammate (mini-program `.ts-m`): avatar with a status dot, name and 队长, status · chapter · station, N 站.
@MainActor struct TeamSocialMemberRow: View {
    let member: TeamSocialState.Member

    private var tone: Color {
        switch member.status {
        case .arrived, .done: CYDS.Tone.success
        case .moving: CYDS.Tone.warning
        case .notStarted: CYDS.Tone.neutral
        }
    }
    private var statusKey: LocalizedStringKey {
        switch member.status {
        case .arrived: "teamSocial.status.arrived"
        case .moving: "teamSocial.status.moving"
        case .notStarted: "teamSocial.status.notStarted"
        case .done: "teamSocial.status.done"
        }
    }

    var body: some View {
        HStack(spacing: CYSpacing.md) {
            ZStack(alignment: .bottomTrailing) {
                CYAvatarView(url: member.avatar, name: member.name ?? "", size: .md)
                Circle().fill(tone).frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(CYColor.bgSurface, lineWidth: 1.5))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                HStack(spacing: CYSpacing.sm) {
                    Group { if let name = member.name { Text(verbatim: name) } else { Text("teamSocial.teammate") } }
                        .cyText(.body).lineLimit(1)
                    if member.leader {
                        Text("teamSocial.leader").cyText(.caption).foregroundStyle(CYColor.textSecondary)
                            .padding(.horizontal, CYSpacing.sm).padding(.vertical, 2)
                            .background(CYColor.bgRaised, in: Capsule())
                    }
                }
                HStack(spacing: 0) {
                    Text(statusKey).foregroundStyle(tone)
                    ForEach([member.chapter, member.station].compactMap { $0 }, id: \.self) { part in
                        Text(verbatim: " · " + part).foregroundStyle(CYColor.textSecondary)
                    }
                }
                .cyText(.meta).lineLimit(1)
            }
            Spacer(minLength: 0)
            Text("teamSocial.stations \(member.done)").cyText(.cardTitle, monospacedDigit: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("teamSocial.member.\(member.id)")
    }
}

/// Director takeover (MP club/topic-detail 组队内鬼): switch, assign, rewrite the goal, hold / reveal the vote.
/// The server checks club EVENT_OPERATE for this activity; a refusal hides the section.
@MainActor struct TeamSocialDirectorSection: View {
    let clubID: Int
    let activityID: Int
    /// Read and held by `ClubTopicDirectorEmbeddedMount` (`load`); this section only draws when it is not empty, so it
    /// cannot host its own first read (an empty view never appears).
    @Binding var teams: [TeamSocialDirectorTeam]
    @Environment(\.playerGapService) private var service
    @State private var goalTeam: Int?
    @State private var goalText = ""
    @State private var message: String?

    var body: some View {
        Section {
            ForEach(teams) { team in row(team) }
        } header: { Text("teamSocial.director.title") }
        .alert(Text("teamSocial.director.goal"), isPresented: Binding(get: { goalTeam != nil }, set: { if !$0 { goalTeam = nil } })) {
            TextField("teamSocial.director.goalPlaceholder", text: $goalText)
            Button("teamSocial.director.cancel", role: .cancel) { goalTeam = nil }
            Button("teamSocial.director.save") {
                let text = goalText.trimmingCharacters(in: .whitespacesAndNewlines)
                if let team = goalTeam, !text.isEmpty, text.count <= 60 { act(team, .goal, goal: text) }
                goalTeam = nil
            }
        }
        .alert(Text("teamSocial.failed"), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("teamSocial.done", role: .cancel) { message = nil }
        } message: { if let message { Text(verbatim: message) } }
    }

    @ViewBuilder private func row(_ team: TeamSocialDirectorTeam) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text(verbatim: team.title.isEmpty ? "—" : team.title).font(.headline)
            HStack(spacing: CYSpacing.sm) {
                Text("teamSocial.director.members \(team.memberCount)")
                if team.imposterOn { Text("teamSocial.director.imposter \(team.imposterName ?? "—")") } else { Text("teamSocial.director.imposterOff") }
                if team.revealed { Text("teamSocial.director.revealed") }
                if team.voteOpen { Text("teamSocial.director.vote \(team.voted) \(team.voteTotal)") }
            }
            .font(.footnote).foregroundStyle(.secondary)
            if team.imposterOn, let goal = team.goal { Text("teamSocial.director.goalLine \(goal)").font(.footnote).foregroundStyle(.secondary) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.sm) {
                    Button(team.imposterOn ? "teamSocial.director.off" : "teamSocial.director.on") { act(team.id, team.imposterOn ? .off : .on) }
                    if team.imposterOn { Button("teamSocial.director.goal") { goalText = team.goal ?? ""; goalTeam = team.id } }
                    if team.imposterOn && !team.voteOpen { Button("teamSocial.director.openVote") { act(team.id, .openVote) } }
                    if team.voteOpen { Button("teamSocial.director.closeVote") { act(team.id, .closeVote) } }
                }
                .buttonStyle(CYPillButtonStyle(style: .secondary))
            }
            if team.imposterOn {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: CYSpacing.sm) {
                        ForEach(team.members) { member in
                            Button { act(team.id, .assign, memberID: member.id) } label: {
                                Label { Text(verbatim: member.name.isEmpty ? "—" : member.name) } icon: {
                                    Image(systemName: team.imposterMemberID == member.id ? "theatermasks.fill" : "person")
                                }
                            }
                            .buttonStyle(CYPillButtonStyle(style: team.imposterMemberID == member.id ? .primary : .tertiary))
                            .disabled(team.imposterMemberID == member.id)
                            .accessibilityLabel(Text("teamSocial.director.assign \(member.name)"))
                        }
                    }
                }
            }
        }
        .padding(.vertical, CYSpacing.xs)
        .accessibilityIdentifier("teamSocial.director.team.\(team.id)")
    }

    /// The director's team list; empty on a refusal (no EVENT_OPERATE), a failure or without the player grant.
    static func load(service: PlayerGapService?, clubID: Int, activityID: Int) async -> [TeamSocialDirectorTeam] {
        guard let service, clubID > 0, activityID > 0 else { return [] }
        if case .ok(let data, _) = await service.teamSocialDirector(clubID: clubID, activityID: activityID) {
            return TeamSocialDirectorTeam.list(data)
        }
        return []
    }

    private func act(_ teamID: Int, _ action: TeamSocialDirectorAction, memberID: Int? = nil, goal: String? = nil) {
        guard let service else { return }
        Task {
            switch await service.teamSocialDirectorAct(clubID: clubID, activityID: activityID, teamID: teamID, action: action, memberID: memberID, goal: goal) {
            case .ok(let data, _): teams = TeamSocialDirectorTeam.list(data)
            case .refused(_, let text): message = text ?? ""
            case .retryable(let text): message = text
            default: message = ""
            }
        }
    }
}
