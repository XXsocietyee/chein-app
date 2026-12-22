import CheinDesign
import CheinRoute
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

/// Polls `GET /api/team/social/state` every 6 s while the scene is active (once a minute while the server says
/// there is no team, stopped after a 401 until the screen opens again), reports the leader's open stop,
/// covers members while the leader pauses, offers "follow the leader" and opens the team panel.
/// The pause cover lifts after `TeamSocialState.pauseCoverFailedReadLimit` failed reads in a row.
@MainActor struct TeamSocialHostModifier: ViewModifier {
    let activityID: Int?
    let nodeID: Int?
    let onFollow: (Int) -> Void
    /// The play screen's own way out (the same as its back button). Leaving never ends the run or the team.
    let onLeave: () -> Void
    @Environment(\.playerGapService) private var service
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: TeamSocialCoordinator?
    @State private var panel = false
    /// Set when the member chose 离开本局 so the cover goes before the play screen closes.
    @State private var left = false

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
                        if let follow = live.state.follow(currentNodeID: nodeID) {
                            Button { onFollow(follow) } label: {
                                Group {
                                    if let name = live.state.leaderNodeName { Text("teamSocial.follow \(name)") } else { Text("teamSocial.followUnknown") }
                                }
                                .lineLimit(1)
                            }
                            .buttonStyle(CYPillButtonStyle(style: .secondary))
                            .accessibilityIdentifier("teamSocial.follow")
                        }
                        Spacer(minLength: 0)
                        let voting = live.state.vote.map { !$0.closed } == true
                        Button { panel = true } label: {
                            Label(LocalizedStringKey(Self.chipKey(live.state)), systemImage: "person.3")
                        }
                        .buttonStyle(CYPillButtonStyle(style: voting ? .primary : .tertiary))
                        .accessibilityIdentifier("teamSocial.open")
                    }
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.vertical, CYSpacing.xs)
                }
            }
            .sheet(isPresented: $panel) {
                if let model {
                    // Self-check: a sheet blocks the pause cover below it, so a member with the panel open sees the pause here.
                    TeamSocialPanel(model: model, nodeID: nodeID, onFollow: { id in panel = false; onFollow(id) })
                        .overlay {
                            if model.coversMember && !left {
                                TeamSocialPauseCover(state: model.state, onLeave: { panel = false; leave() })
                            }
                        }
                }
            }
            .fullScreenCover(isPresented: Binding(get: { model?.coversMember == true && !left }, set: { _ in })) {
                if let model { TeamSocialPauseCover(state: model.state, onLeave: leave) }
            }
            .task(id: "\(activityID ?? 0)|\(scenePhase == .active)") {
                // 1.0: the team social layer is not served (`api/team/social/*`, CheinUnservedFeature.playExtras): no poll,
                // so no model, and the pills, panel, cover and vote buttons are not drawn.
                guard CheinUnservedFeature.playExtras.isShown else { return }
                guard let activityID, activityID > 0, let service, scenePhase == .active else { return }
                let coordinator = model?.activityID == activityID ? model! : TeamSocialCoordinator(service: service, activityID: activityID)
                model = coordinator
                // A 401 stops polling until the screen opens again (a new screen builds a new coordinator).
                while !Task.isCancelled, !coordinator.unauthorized {
                    await coordinator.refresh()
                    await coordinator.reportLeaderNode(nodeID)
                    guard let seconds = coordinator.nextPollSeconds else { break }
                    try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                }
            }
            .onChange(of: nodeID) { _, id in Task { await model?.reportLeaderNode(id) } }
    }

    /// The cover goes first, then the play screen closes the way its back button does. Nothing is sent to the server.
    private func leave() {
        left = true
        onLeave()
    }
}

/// Members wait here while the leader pauses; it closes by itself when the leader resumes, or after
/// `TeamSocialState.pauseCoverFailedReadLimit` failed state reads in a row. 离开本局 closes the play screen the way its
/// back button does (the run and the team stay as they are); 求助 opens the play screen's emergency help sheet.
@MainActor struct TeamSocialPauseCover: View {
    let state: TeamSocialState
    let onLeave: () -> Void
    @State private var help = false
    var body: some View {
        VStack(spacing: CYSpacing.lg) {
            VStack(spacing: CYSpacing.lg) {
                Image(systemName: "pause.circle").font(.largeTitle).foregroundStyle(.secondary).accessibilityHidden(true)
                Group {
                    if let name = state.leaderName { Text("teamSocial.paused \(name)") } else { Text("teamSocial.pausedNoName") }
                }
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            // Only the text is combined, so VoiceOver still reaches the two buttons below.
            .accessibilityElement(children: .combine)
            VStack(spacing: CYSpacing.sm) {
                Button { help = true } label: {
                    Text("teamSocial.pause.help").lineLimit(1).frame(minHeight: CYSpacing.minTouchTarget)
                }
                .buttonStyle(CYPillButtonStyle(style: .secondary))
                .accessibilityIdentifier("teamSocial.pause.help")
                Button(action: onLeave) {
                    Text("teamSocial.pause.leave").lineLimit(1).frame(minHeight: CYSpacing.minTouchTarget)
                }
                .buttonStyle(CYPillButtonStyle(style: .tertiary))
                .accessibilityIdentifier("teamSocial.pause.leave")
            }
        }
        .padding(CYSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .interactiveDismissDisabled()
        .accessibilityIdentifier("teamSocial.pausedCover")
        .sheet(isPresented: $help) {
            PlayEmergencyHelpSheet()
                .cyPlayerSheetGlass()
                .cyDomainSheet(detents: [.half, .full])
        }
    }
}

/// The team panel: pause / resume (leader), the secret role, imposter switch and meeting, the vote and its recap.
@MainActor struct TeamSocialPanel: View {
    @Bindable var model: TeamSocialCoordinator
    let nodeID: Int?
    let onFollow: (Int) -> Void
    @State private var peek = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let state = model.state
                if let follow = state.follow(currentNodeID: nodeID) {
                    Section {
                        Button { onFollow(follow) } label: {
                            if let name = state.leaderNodeName { Text("teamSocial.follow \(name)") } else { Text("teamSocial.followUnknown") }
                        }
                    }
                }
                if state.isLeader || state.imposterOn || state.canToggleImposter {
                    Section {
                        if state.isLeader {
                            Button(state.paused ? "teamSocial.resume" : "teamSocial.pause") { Task { await model.togglePause() } }
                                .disabled(model.busy)
                                .accessibilityIdentifier("teamSocial.pause")
                        }
                        if state.imposterOn {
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
                        }
                        if state.canToggleImposter {
                            Button(state.imposterOn ? "teamSocial.imposter.off" : "teamSocial.imposter.on") { Task { await model.toggleImposter() } }
                                .disabled(model.busy)
                                .accessibilityIdentifier("teamSocial.imposterToggle")
                        }
                        if state.canOpenImposterVote {
                            Button("teamSocial.imposter.meeting") { Task { await model.openImposterVote() } }
                                .disabled(model.busy)
                                .accessibilityIdentifier("teamSocial.meeting")
                        }
                    }
                }
                if let vote = state.vote { voteSection(vote, state: state) }
            }
            .cheinListSkin()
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

/// Director takeover (MP club/topic-detail 组队内鬼): switch, assign, rewrite the goal, hold / reveal the vote, unpause.
/// The server checks club EVENT_OPERATE for this activity; a refusal hides the section.
@MainActor struct TeamSocialDirectorSection: View {
    let clubID: Int
    let activityID: Int
    @Environment(\.playerGapService) private var service
    @State private var teams: [TeamSocialDirectorTeam] = []
    @State private var goalTeam: Int?
    @State private var goalText = ""
    @State private var message: String?

    var body: some View {
        Group {
            if !teams.isEmpty {
                Section {
                    ForEach(teams) { team in row(team) }
                } header: { Text("teamSocial.director.title") }
            }
        }
        .task(id: "\(clubID):\(activityID)") { await load() }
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
                if team.paused { Text("teamSocial.director.paused") }
            }
            .font(.footnote).foregroundStyle(.secondary)
            if team.imposterOn, let goal = team.goal { Text("teamSocial.director.goalLine \(goal)").font(.footnote).foregroundStyle(.secondary) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.sm) {
                    Button(team.imposterOn ? "teamSocial.director.off" : "teamSocial.director.on") { act(team.id, team.imposterOn ? .off : .on) }
                    if team.imposterOn { Button("teamSocial.director.goal") { goalText = team.goal ?? ""; goalTeam = team.id } }
                    if team.imposterOn && !team.voteOpen { Button("teamSocial.director.openVote") { act(team.id, .openVote) } }
                    if team.voteOpen { Button("teamSocial.director.closeVote") { act(team.id, .closeVote) } }
                    if team.paused { Button("teamSocial.director.resume") { act(team.id, .resume) } }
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

    private func load() async {
        guard let service else { teams = []; return }
        if case .ok(let data, _) = await service.teamSocialDirector(clubID: clubID, activityID: activityID) {
            teams = TeamSocialDirectorTeam.list(data)
        } else { teams = [] }
    }

    private func act(_ teamID: Int, _ action: TeamSocialDirectorAction, memberID: Int? = nil, goal: String? = nil) {
        guard let service else { return }
        Task {
            switch await service.teamSocialDirectorAct(clubID: clubID, activityID: activityID, teamID: teamID, action: action, memberID: memberID, goal: goal) {
            case .ok(let data, _): teams = TeamSocialDirectorTeam.list(data)
            case .refused(_, let text): message = text ?? ""
            default: message = ""
            }
        }
    }
}
