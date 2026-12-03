import SwiftUI

/// The roam host keeps its existing /team/my admission boundary. A failed or retired
/// private read must not be rendered as a successful empty membership list.
enum NearbyOwnedTeamsStatus: Equatable {
    case loading, loaded, failed(String)
    var isLoaded: Bool { if case .loaded = self { return true }; return false }
}
@MainActor final class NearbyOwnedTeamsReadModel: ObservableObject {
    @Published private var rows: [OwnedTeam] = []
    @Published private var status: NearbyOwnedTeamsStatus = .loading
    @Published private var owner: String?
    private var generation = UUID()
    private var coordinator: TeamCoordinator?
    func currentRows(owner: String) -> [OwnedTeam] { self.owner == owner && status.isLoaded ? rows : [] }
    func currentStatus(owner: String) -> NearbyOwnedTeamsStatus { self.owner == owner ? status : .loading }
    func cancel() {
        generation = UUID(); coordinator?.leaveScreen(); coordinator = nil
        rows = []; status = .loading; owner = nil
    }
    func load(owner: String, makeCoordinator: () -> TeamCoordinator, currentOwner: () -> String) async {
        guard !Task.isCancelled, currentOwner() == owner else { return }
        cancel(); self.owner = owner
        let ticket = generation, reader = makeCoordinator(); coordinator = reader
        await reader.loadTeams()
        guard !Task.isCancelled, generation == ticket, currentOwner() == owner else { return }
        let failureKey: String
        if let message = reader.messageKey { failureKey = message }
        else if reader.authenticated && reader.configured { rows = reader.teams; status = .loaded; return }
        else { failureKey = reader.authenticated ? "team.unconfigured" : "team.signIn" }
        status = .failed(failureKey)
    }
}

@MainActor struct SessionRoamNearbyTeamsView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var owned = NearbyOwnedTeamsReadModel()
    @State private var presented = false
    @State private var visit = UUID()
    /// Roam home entry options: 我的队伍 opens the mine tab; a recruiting row focuses that exact team.
    let initialTab: Int
    let focusTeamID: NearbyTeamID?
    let onSignIn: (() -> Void)?
    /// RNEAR-5: a host that builds the view without arguments can still supply 登录 through the environment.
    @Environment(\.nearbyTeamsSignIn) private var environmentSignIn
    init(initialTab: Int = 0, focusTeamID: NearbyTeamID? = nil, onSignIn: (() -> Void)? = nil) {
        self.initialTab = initialTab; self.focusTeamID = focusTeamID; self.onSignIn = onSignIn
    }
    var body: some View {
        let expectedVisit = visit
        let expectedOwner = session.teamViewIdentity
        Group {
            if scenePhase == .active {
                // /team/my owns only its private rows, not the independent nearby page or its push host.
                SessionNearbyTeamsView(context: session.nearbyTeamQueryContext,
                    joinedTeams: owned.currentRows(owner: expectedOwner), initialTab: initialTab,
                    focusTeamID: focusTeamID, onSignIn: onSignIn ?? environmentSignIn,
                    joinedTeamsStatus: owned.currentStatus(owner: expectedOwner),
                    retryJoinedTeams: { Task { await load(visit: expectedVisit, owner: expectedOwner) } })
            } else { CYLoadingStateView(rows: 1, label: "team.loading") }
        }
        .task(id: session.teamViewIdentity) {
            guard !Task.isCancelled else { return }
            let admission = UUID(); visit = admission; presented = true
            await load(visit: admission, owner: session.teamViewIdentity)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && presented {
                let admission = visit, owner = session.teamViewIdentity
                Task { await load(visit: admission, owner: owner) }
            } else { visit = UUID(); owned.cancel() }
        }
        .onDisappear { presented = false; visit = UUID(); owned.cancel() }
        .cyTransparentEdgeNav()
        .cyDomainScreen(.player)
    }
    private func load(visit expectedVisit: UUID, owner expectedOwner: String) async {
        guard !Task.isCancelled, presented, scenePhase == .active,
              visit == expectedVisit, session.teamViewIdentity == expectedOwner else { return }
        await owned.load(owner: expectedOwner, makeCoordinator: { session.makeTeamCoordinator() },
                         currentOwner: { session.teamViewIdentity })
    }
}

/// Harmonized OLED-dark Liquid Glass gathering card shared by nearby team / hangout surfaces.
/// Uses the same taxonomy icon + accent indicator, avatar stack, participant count, distance/time
/// metadata, and 52 pt `CYButton` affordance as `CYHangoutCard`.
struct CYNearbyTeamGatheringCard: View {
    let title: String
    let spotName: String
    let taxonomy: CYHangoutTaxonomy
    let distanceText: String?
    let timeText: String?
    let hostName: String
    let participantNames: [String]
    let joinedCount: Int
    let capacity: Int
    let isJoined: Bool
    let actionTitle: String
    let onAction: () -> Void

    init(
        title: String,
        spotName: String,
        taxonomy: CYHangoutTaxonomy = .all,
        distanceText: String? = nil,
        timeText: String? = nil,
        hostName: String,
        participantNames: [String] = [],
        joinedCount: Int,
        capacity: Int,
        isJoined: Bool = false,
        actionTitle: String = "加入队伍",
        onAction: @escaping () -> Void
    ) {
        self.title = title
        self.spotName = spotName
        self.taxonomy = taxonomy
        self.distanceText = distanceText
        self.timeText = timeText
        self.hostName = hostName
        self.participantNames = participantNames
        self.joinedCount = joinedCount
        self.capacity = max(1, capacity)
        self.isJoined = isJoined
        self.actionTitle = actionTitle
        self.onAction = onAction
    }

    init(
        team: OwnedTeam,
        taxonomy: CYHangoutTaxonomy = .all,
        spotName: String = "附近集合点",
        distanceText: String? = nil,
        hostName: String = "队长",
        actionTitle: String = "查看队伍",
        onAction: @escaping () -> Void
    ) {
        let count = max(1, team.joinedCount ?? 1)
        let cap = max(count, team.maxMembers ?? count)
        self.init(
            title: team.title.isEmpty ? "附近小队" : team.title,
            spotName: spotName,
            taxonomy: taxonomy,
            distanceText: distanceText,
            timeText: team.expireTime,
            hostName: hostName,
            participantNames: [hostName],
            joinedCount: count,
            capacity: cap,
            isJoined: true,
            actionTitle: actionTitle,
            onAction: onAction
        )
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
    }

    private var spotsLeft: Int {
        max(0, capacity - joinedCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            headerRow
            titleBlock
            Divider()
            participantRow
            CYButton(variant: isJoined ? .secondary : .primary) {
                if isJoined {
                    CYHaptics.selection.play()
                } else {
                    CYHaptics.success.play()
                }
                onAction()
            } label: {
                Text(verbatim: actionTitle)
            }
        }
        .padding(CYDS.Space.x4)
        .cyGlass(in: cardShape)
        .accessibilityElement(children: .contain)
    }

    private var headerRow: some View {
        HStack(spacing: CYDS.Space.x2) {
            Circle()
                .fill(CYDS.Tone.accent)
                .frame(width: 6, height: 6)
                .accessibilityHidden(true)
            Image(systemName: taxonomy.systemImage)
                .imageScale(.small)
                .foregroundStyle(CYDS.Tone.accent)
                .accessibilityHidden(true)
            Text(verbatim: taxonomy.title)
                .cyText(.label, weight: .semibold)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            metadataStrip
        }
    }

    private var metadataStrip: some View {
        HStack(spacing: CYDS.Space.x3) {
            if let distanceText, !distanceText.isEmpty {
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "location")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                    Text(verbatim: distanceText)
                }
            }
            if let timeText, !timeText.isEmpty {
                HStack(spacing: CYDS.Space.x1) {
                    Image(systemName: "clock")
                        .imageScale(.small)
                        .accessibilityHidden(true)
                    Text(verbatim: timeText)
                }
            }
        }
        .cyText(.meta, monospacedDigit: true)
        .foregroundStyle(CYDS.Tone.text2)
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Text(verbatim: title)
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "mappin.and.ellipse")
                    .imageScale(.small)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text(verbatim: spotName)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .lineLimit(1)
            }
        }
    }

    private var participantRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            CYHangoutAvatarStack(
                hostName: hostName,
                participantNames: participantNames.isEmpty ? [hostName] : participantNames,
                capacity: capacity
            )
            Spacer(minLength: CYDS.Space.x2)
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: "\(joinedCount)/\(capacity) 人")
                    .cyText(.meta, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
                Text(verbatim: spotsLeft > 0 ? "余 \(spotsLeft) 位" : "已满员")
                    .cyText(.caption, monospacedDigit: true)
                    .foregroundStyle(spotsLeft > 0 ? CYDS.Tone.success : CYDS.Tone.text2)
            }
        }
    }
}

private struct NearbyTeamsSignInKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
extension EnvironmentValues {
    var nearbyTeamsSignIn: (() -> Void)? {
        get { self[NearbyTeamsSignInKey.self] }
        set { self[NearbyTeamsSignInKey.self] = newValue }
    }
}
