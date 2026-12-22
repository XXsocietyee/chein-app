import SwiftUI
import CheinDesign

/// Passed only by the normal session host. No closure starts a request by construction.
@MainActor struct IMExpandedNavigationContext {
    let coordinator: (Int) -> IMExpandedCoordinator?
    let uploadCoordinator: (Int) -> IMImageUploadCoordinator?
    let starter: () -> IMConversationStarter?
    let topicReader: any TopicReading
    var attachmentPreview: ((MessagingMessage) -> NativeChannelAttachmentPreviewFlow?)? = nil
    var videoCoordinator: ((Int) -> IMVideoCoordinator?)? = nil
    var fileCoordinator: ((Int) -> IMFileCoordinator?)? = nil
    var voiceCoordinator: ((Int) -> IMVoiceCoordinator?)? = nil
    var pollCoordinator: ((Int, GroupPollReference?) -> GroupPollCoordinator?)? = nil
    var chainCoordinator: ((Int, NativeChannelChainReference?) -> NativeChannelChainFlow?)? = nil
    var checkinCoordinator: ((Int) -> NativeChannelCheckinFlow?)? = nil
    var channelGovernanceDestination: ((NativeChannelGovernanceNotice) -> AnyView?)? = nil
    var safetyCoordinator: ((Int) -> IMSafetyCoordinator?)? = nil
    var channelReadCoordinator: ((Int) -> NativeChannelNotificationCoordinator?)? = nil
    /// mp-nav r3: MP pages a system card opens with navigateTo (page path, `id`), pushed above the chat.
    var pageDestination: ((String, Int) -> AnyView?)? = nil
    var teamChannelDestination: ((TeamChannelReference, MessagingReadIdentity) -> AnyView?)? = nil
}
extension AppSession {
    var imExpandedNavigation: IMExpandedNavigationContext {
        .init(coordinator: { [weak self] in self?.imExpandedCoordinator(for: $0) },
              uploadCoordinator: { [weak self] in self?.imImageUploadCoordinator(for: $0) },
              starter: { [weak self] in self?.imConversationStarter() }, topicReader: topicReader,
              pollCoordinator: { [weak self] in self?.groupPollCoordinator(conversationID: $0, reference: $1) },
              channelGovernanceDestination: { [weak self] notice in
                  guard let flow = self?.makeNativeChannelAppealFlow(notice: notice) else { return nil }
                  return AnyView(NativeChannelAppealEntry(flow: flow))
              },
              safetyCoordinator: { [weak self] in self?.imSafetyCoordinator(for: $0) },
              pageDestination: { [weak self] page, id in
                  guard let self else { return nil }
                  return AnyView(MPReviewedPageScreen(page: page, query: ["id": String(id)]).environmentObject(self))
              },
              teamChannelDestination: teamCollaborationDestination())
    }

    /// 队伍协作 (city play): nil while `CityPlaySwitch` is off (Release), so the chat shows no button and no sheet.
    /// Its texts are hard-coded Chinese and stay behind the switch until they are translated.
    func teamCollaborationDestination(switchOn: Bool = CityPlaySwitch.compiledOn)
        -> ((TeamChannelReference, MessagingReadIdentity) -> AnyView?)? {
        guard CityPlaySwitch.admits(.teamCollaboration, switchOn: switchOn) else { return nil }
        return { [weak self] source, identity in
            guard let self, self.messagingReader.identity == identity else { return nil }
            return AnyView(TeamChannelLobby(session: self, source: source, identity: identity,
                                            teamVisit: self.teamViewIdentity))
        }
    }
}

// The existing page ports continue to use the original command and journals.
typealias ChannelPageActions = NativeChannelMessagePageActions<NativeChannelTextCoordinator, NativeChannelMessageCoordinator, NativeChannelTextJournal, NativeChannelMessageMutationJournal>

/// Entering a conversation never starts a game or posts location, join or team commands.
@MainActor private struct TeamChannelLobby: View {
    @ObservedObject var session: AppSession
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let teamVisit: String
    @Environment(\.dismiss) private var dismiss

    private var current: Bool {
        session.teamViewIdentity == teamVisit && session.account?.id == identity.accountID &&
            session.messagingReader.identity == identity && session.messagingReader.isConfigured
    }

    var body: some View {
        Group {
            if current {
                List {
                    NavigationLink {
                        TeamChannelPlay(session: session, source: source, identity: identity, teamVisit: teamVisit)
                    } label: {
                        Label("进入本队当前场次", systemImage: "gamecontroller")
                    }
                    .accessibilityIdentifier("channel.teamPlay.current")
                    NavigationLink {
                        SessionTeamDetailView(lookup: .id(source.teamID)).environmentObject(session)
                    } label: {
                        Label("队伍详情", systemImage: "person.2")
                    }
                    .accessibilityIdentifier("channel.teamPlay.members")
                    #if DEBUG
                    if let api = StudioRemoteAPI(session) {
                        NavigationLink {
                            StudioChannelEntryView(session: session, api: api, source: source,
                                                   identity: identity, teamVisit: teamVisit)
                        } label: {
                            Label("TEST 频道试局", systemImage: "person.2.wave.2")
                        }
                        .accessibilityIdentifier("channel.teamPlay.studio")
                    }
                    #endif
                }.cheinListSkin()
            } else { ContentUnavailableView("队伍信息已变化", systemImage: "person.2") }
        }
        .navigationTitle("队伍协作")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
        }
    }
}

@MainActor private struct TeamChannelPlay: View {
    @ObservedObject var session: AppSession
    let source: TeamChannelReference
    let identity: MessagingReadIdentity
    let teamVisit: String
    @Environment(\.scenePhase) private var scenePhase
    @State private var admission: ChannelPlayerSession?
    @State private var player: PlayPlayerGameCoordinator?
    @State private var loading = true
    @State private var retry = 0

    private var current: Bool {
        session.teamViewIdentity == teamVisit && session.account?.id == identity.accountID &&
            session.messagingReader.identity == identity && session.messagingReader.isConfigured
    }

    var body: some View {
        Group {
            if current, let admission, let player, sameRun(admission, player) {
                let scope = PlaySessionScope.activity(admission.activityID)
                if admission.isRoute {
                    SessionPlayRuntimeView(session: session, destination: .journey(scope))
                        .environment(\.inGameChannelHost, session.inGameChannelHost)
                } else {
                    PlayPlayerSessionView(model: player)
                }
            } else if loading && current {
                ProgressView("正在核对本队场次")
            } else {
                ContentUnavailableView {
                    Label("本队暂无可进入的场次", systemImage: "gamecontroller")
                } description: {
                    Text("请确认你仍在本队，且本场已开放。")
                } actions: {
                    if current { Button("重新检查") { retry += 1 } }
                }
            }
        }
        .privacySensitive()
        .task(id: retry) { await open() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { admission = nil; player = nil }
            if phase == .active && admission == nil { retry += 1 }
        }
    }

    private func sameRun(_ run: ChannelPlayerSession, _ player: PlayPlayerGameCoordinator) -> Bool {
        guard player.activityID == run.activityID, run.teamID == source.teamID else { return false }
        if run.isRoute { return true }
        guard let projection = player.projection, player.hasCurrentProjection else { return false }
        return projection.activityID == run.activityID && projection.teamID == run.teamID &&
            projection.sessionID == run.sessionID && projection.status != "CANCELLED"
    }

    private func open() async {
        let request = retry
        admission = nil
        player = nil
        loading = true
        defer { if retry == request { loading = false } }
        guard current, scenePhase == .active,
              let rows = try? await session.messagingReader.messagingConversations(),
              TeamChannelReference.lookup(source.conversationID, in: rows) == source,
              !Task.isCancelled, current else { return }
        let team = session.makeTeamCoordinator()
        await team.loadDetail(.id(source.teamID), requireMembership: true)
        guard !Task.isCancelled, current, team.pending == nil, team.readFailure == nil,
              let detail = team.detail, let activity = source.activity(detail: detail, actorID: identity.accountID),
              let model = session.playPlayer(scope: .activity(activity)),
              let run = try? await model.channelSession(teamID: source.teamID),
              !Task.isCancelled, current, scenePhase == .active else { return }
        if run.isRoute {
            guard session.playExperience(for: .activity(activity)) != nil else { return }
        } else {
            // The retained coordinator reconciles an existing request by its original receipt.
            // Never retry a write, replace an in-flight attempt or display a different team.
            guard model.phase != "submitting", model.phase != "loading" else { return }
            await model.load()
            guard model.phase == "ready", sameRun(run, model) else { return }
        }
        guard !Task.isCancelled, request == retry, current, scenePhase == .active else { return }
        player = model
        admission = run
    }
}
