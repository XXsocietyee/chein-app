import SwiftUI

/// S6/S7 team lobby for one orienteering session (Find My people list + Settings › Family).
///
/// - 加入队伍: the same `GET /api/orient/team/lobby` read as `OrientLobbyTeamsView`; full teams stay hidden (MP B3)
///   and a row opens the same team on the nearby map, where 申请加入 uses the existing apply request.
///   Teams the player already joined (`/api/team/my`, MP `_joinedIds`) read 已加入 and open the team page (进入队伍).
/// - 我的队伍: the existing `TeamCoordinator` reads (`/api/team/my`, `/api/team/info`). Writes (移出, 公开招募)
///   go through the existing review sheet and command lease. Nothing here sends a new request.
@MainActor struct CityOrientationTeamLobbyView: View {
    let ownerType: Int
    let ownerID: Int
    var scopeTitle: String? = nil
    @EnvironmentObject private var session: AppSession
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Signed out 登录: the sign-in sheet over the lobby (nil = no dead button).
    private var signInAction: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    @State private var role: Role = .join
    @State private var phase: Phase = .loading
    @State private var query = ""
    /// MP my-teams `_joinedIds()`: teams from `/api/team/my`; empty when that read is unavailable (rows stay 申请加入).
    @State private var joinedTeamIDs: Set<Int> = []
    enum Role: Hashable { case join, mine }
    private enum Phase { case loading, signedOut, failed, loaded([OrientSessionTeam]) }

    var body: some View {
        Group {
            switch role {
            case .join: joinList
            case .mine:
                CityOrientationMyTeamList(ownerType: ownerType, ownerID: ownerID,
                                          makeCoordinator: { session.makeTeamCoordinator() },
                                          onBrowse: { role = .join })
                    .id(session.teamViewIdentity)
            }
        }
        // std-refs Liquid Dark: both lists float on the black canvas + ambient glow.
        .scrollContentBackground(.hidden)
        .cyLiquidCanvas()
        .navigationTitle(Text("orientLobby.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                // MP my-teams segment order: 我的 first, then 本场招募 · n (lobby entry opens on 本场招募, MP tab=open).
                Picker("nativeR2.city.lobby.role", selection: $role) {
                    Text("nativeR2.city.lobby.mine").tag(Role.mine)
                    joinSegmentLabel.tag(Role.join)
                }
                .cyAdaptiveSegmented()
                .accessibilityIdentifier("nativeR2.city.lobby.role")
            }
        }
        .accessibilityIdentifier("orientLobby.screen")
    }

    // MARK: 加入队伍 (session lobby)

    private var joinList: some View {
        List {
            if let scopeTitle, !scopeTitle.isEmpty {
                Section {
                    Text(verbatim: scopeTitle).foregroundStyle(.secondary)
                        .accessibilityIdentifier("orientLobby.scope")
                }
            }
            switch phase {
            case .loading:
                Section {
                    CYSkeleton(variant: .row, label: "orientLobby.loading")
                        .listRowBackground(Color.clear)
                }
            case .signedOut:
                // mp-states r3: MP pages/team/join guests hit ensureLoginFor (登录 before any team read or write).
                OrientLobbySignedOutState(signIn: signInAction, actionID: "orientLobby.signIn.action")
                    .accessibilityIdentifier("orientLobby.signIn")
            case .failed:
                // MP lobby openError: one row, 加载失败 · 轻点重试. The row is the retry.
                Button { Task { await load() } } label: {
                    Text("orientLobby.failed")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("orientLobby.failed")
            case .loaded(let teams):
                let open = filtered(teams)
                if open.isEmpty, !openTeams(teams).isEmpty {
                    ContentUnavailableView.search(text: query).listRowBackground(Color.clear)
                } else if open.isEmpty {
                    CYEmptyState(systemImage: "person.3", "orientLobby.empty",
                                 actionTitle: "nativeR2.city.lobby.mine", action: { role = .mine })
                    .accessibilityIdentifier("orientLobby.empty").listRowBackground(Color.clear)
                } else {
                    Section {
                        ForEach(open, id: \.teamID) { team in
                            if joinedTeamIDs.contains(team.teamID) {
                                NavigationLink {
                                    SessionTeamDetailView(lookup: .id(team.teamID))
                                } label: { row(team, joined: true) }
                                .accessibilityIdentifier("orientLobby.team.\(team.teamID)")
                            } else {
                                NavigationLink {
                                    SessionRoamNearbyTeamsView(focusTeamID: NearbyTeamID(team.teamID))
                                } label: { row(team, joined: false) }
                                .accessibilityIdentifier("orientLobby.team.\(team.teamID)")
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: Text("nativeR2.city.lobby.search"))
        .task { await load() }
        .refreshable { await load() }
    }

    /// MP lobby segment label 本场招募 · n: n = teams still recruiting (full ones hidden); no count before the read.
    private var joinSegmentLabel: Text {
        if case .loaded(let teams) = phase {
            let count = openTeams(teams).count
            if count > 0 { return Text("orientLobby.segment.openCount \(count)") }
        }
        return Text("orientLobby.segment.open")
    }

    /// MP B3: full teams are not listed.
    private func openTeams(_ teams: [OrientSessionTeam]) -> [OrientSessionTeam] {
        teams.filter { team in
            guard let max = team.maxMembers, max > 0, let joined = team.joinedCount else { return true }
            return joined < max
        }
    }

    private func filtered(_ teams: [OrientSessionTeam]) -> [OrientSessionTeam] {
        let open = openTeams(teams)
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return open }
        return open.filter { ($0.name ?? $0.title ?? "").localizedCaseInsensitiveContains(needle) }
    }

    /// MP lobby row: badge 已加入 / 可申请, go 进入队伍 / 申请加入.
    /// P52: name (2 lines) · one metadata line · compact trailing action that never squeezes the text;
    /// at accessibility sizes the action moves under the text.
    private func row(_ team: OrientSessionTeam, joined: Bool) -> some View {
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.sm))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.md))) {
            facePile(team)
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    if let name = team.name ?? team.title, !name.isEmpty { Text(verbatim: name) } else { Text("orientLobby.unnamed \(team.teamID)") }
                }
                .font(.body)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(spacing: 4))) {
                    Group {
                        if let leader = team.leaderName, !leader.isEmpty { Text("orientLobby.leader \(leader)") } else { Text("orientLobby.leaderUnknown") }
                    }
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                    Text(verbatim: (typeSize.isAccessibilitySize ? "" : "· ") + membersText(team))
                        .monospacedDigit()
                        .lineLimit(1)
                        .layoutPriority(1)
                        .accessibilityLabel(CYFractionSpeech.label(membersText(team)))
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                if joined {
                    Label("nearby.status.joined", systemImage: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                        .accessibilityIdentifier("orientLobby.joined.\(team.teamID)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if joined {
                    Text("nearby.enter")
                } else {
                    Text("orientLobby.apply")
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.tint)
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    /// MP `mt-av` face pile (`avatarsOf([t.leaderAvatar], t.joinedCount)`), P46 faces first: the leader's avatar,
    /// then "+n" for the other joined members (no stock faces). Hidden from VoiceOver: the leader and n/max lines say it.
    private func facePile(_ team: OrientSessionTeam) -> some View {
        let leader = CYFacePile.Person(id: "leader.\(team.teamID)", name: team.leaderName ?? "",
                                       url: team.leaderAvatar.flatMap(URL.init(string:)))
        return CYFacePile(people: [leader], total: max(team.joinedCount ?? 1, 1), size: .sm)
            .accessibilityHidden(true)
    }

    private func membersText(_ team: OrientSessionTeam) -> String {
        let joined = team.joinedCount.map(String.init) ?? "—"
        guard let max = team.maxMembers, max > 0 else { return joined }
        return "\(joined)/\(max)"
    }

    /// Same read and failure mapping as `OrientLobbyTeamsView.load()`.
    private func load() async {
        guard let configuration = session.regionalConfiguration?.apiConfiguration else { phase = .failed; return }
        guard let token = session.token else { phase = .signedOut; return }
        if case .loaded = phase {} else { phase = .loading }
        let service = OrientSessionService(configuration: configuration, transport: session.runtimeHTTPTransport, contract: .currentC6)
        do {
            let teams = try await service.lobby(ownerType: ownerType, ownerID: ownerID, token: token)
            phase = .loaded(teams)
            await loadJoinedTeamIDs()
        }
        catch is CancellationError { return }
        catch APIError.unauthorized { phase = .signedOut }
        catch { phase = .failed }
    }

    /// MP `loadLobby` marks rows from `_joinedIds()` (`/api/team/my`). Read-only; a failed read keeps 申请加入.
    private func loadJoinedTeamIDs() async {
        let coordinator = session.makeTeamCoordinator()
        await coordinator.loadTeams()
        guard coordinator.hasCurrentTeamsRead else { return }
        let live = coordinator.currentTeams.filter { $0.status != .disbanded && $0.status != .ended }
        joinedTeamIDs = Set(live.map { $0.id })
    }
}

/// 我的队伍 for this session: members with their role, captain tools, the public-recruiting switch and the invite.
@MainActor struct CityOrientationMyTeamList: View {
    let ownerType: Int
    let ownerID: Int
    let onBrowse: () -> Void
    @Environment(\.rootSignIn) private var rootSignIn
    @Environment(\.rootTabSwitch) private var rootTabSwitch
    /// Signed out 登录: the sign-in sheet over the lobby (nil = no dead button).
    private var signInAction: (() -> Void)? { rootSignIn.signedOutAction(fallback: rootTabSwitch) }
    @StateObject private var model: TeamScreenModel
    @State private var loadedTeamID: Int?
    @State private var readDone = false

    init(ownerType: Int, ownerID: Int, makeCoordinator: @escaping () -> TeamCoordinator, onBrowse: @escaping () -> Void) {
        self.ownerType = ownerType; self.ownerID = ownerID; self.onBrowse = onBrowse
        _model = StateObject(wrappedValue: TeamScreenModel(makeCoordinator()))
    }

    private var myTeam: OwnedTeam? {
        let key = TeamOwnerKey(type: ownerType, id: ownerID)
        return model.coordinator.currentTeams.first { $0.ownerKey == key && $0.status != .disbanded && $0.status != .ended }
    }
    private var detail: TeamDetail? {
        guard let detail = model.coordinator.detail, detail.team.id == loadedTeamID else { return nil }
        return detail
    }
    /// The server answered the read of the player's own team and refused it: not a failed read, so no retry.
    private var refused: Bool {
        loadedTeamID != nil && detail == nil
            && Self.wasRefused(failure: model.coordinator.readFailure, refused: model.coordinator.readRefused)
    }
    static func wasRefused(failure: TeamReadFailureKind?, refused: Bool) -> Bool { refused || failure == .forbidden }

    var body: some View {
        List {
            // Its line for a refused read is "try again later"; the state below says what happened.
            if !refused { TeamNotice(coordinator: model.coordinator) }
            if !model.coordinator.authenticated {
                OrientLobbySignedOutState(signIn: signInAction, actionID: "nativeR2.city.lobby.signIn")
                    .accessibilityIdentifier("nativeR2.city.lobby.signedOut")
            } else if let detail {
                content(detail)
            } else if model.running || !readDone {
                Section {
                    CYSkeleton(variant: .card, label: "team.loading")
                        .listRowBackground(Color.clear)
                }
            } else if refused {
                CYEmptyState(systemImage: "person.3", "g8jj.team.refused", tableName: G8JJ.table)
                    .accessibilityIdentifier("nativeR2.city.lobby.refused").listRowBackground(Color.clear)
            } else if !model.coordinator.hasCurrentTeamsRead || myTeam != nil {
                // The team list, or the player's own team, could not be read: that is not "no team".
                CYEmptyState(systemImage: "exclamationmark.triangle", "mp.common.loadFailed",
                             actionTitle: "action.retry", action: { Task { await load() } })
                .accessibilityIdentifier("nativeR2.city.lobby.failed").listRowBackground(Color.clear)
            } else {
                CYEmptyState(systemImage: "person.3", "nativeR2.city.lobby.noTeam",
                             actionTitle: "nativeR2.city.lobby.join", action: onBrowse)
                .accessibilityIdentifier("nativeR2.city.lobby.noTeam").listRowBackground(Color.clear)
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .toolbar {
            if let detail, let code = inviteCode(detail) {
                ToolbarItem(placement: .bottomBar) {
                    // MP pages/team/detail onShareAppMessage path `/pages/team/join/index?code=` (same link as TeamInvitePreview).
                    ShareLink(item: PublicContentShareLink.teamInvite(code: code)?.absoluteString ?? code,
                              preview: SharePreview(detail.team.title)) {
                        Label("nativeR2.city.lobby.invite", systemImage: "person.badge.plus")
                    }
                    .buttonStyle(.cy(.primary, fullWidth: false))
                    .controlSize(.large)
                    .accessibilityIdentifier("nativeR2.city.lobby.invite")
                }
            }
        }
        .cySheet(item: model.reviewBinding) { review in TeamReviewSheet(model: model, review: review) }
        .onDisappear { model.leave() }
    }

    @ViewBuilder private func content(_ detail: TeamDetail) -> some View {
        Section {
            LabeledContent("nativeR2.city.lobby.status") { Text(LocalizedStringKey(detail.team.status.key)) }
            if let max = detail.team.maxMembers, max > 0 {
                LabeledContent("nativeR2.city.lobby.members") {
                    Text(verbatim: "\(detail.members.count)/\(max)").monospacedDigit().accessibilityLabel(Text("a11y.value.ofTotalText \(String(describing: detail.members.count)) \(String(describing: max))"))
                }
                Gauge(value: Double(min(detail.members.count, max)), in: 0...Double(max)) {
                    Text("nativeR2.city.lobby.members")
                }
                .gaugeStyle(.accessoryLinearCapacity)
                .accessibilityIdentifier("nativeR2.city.lobby.seats")
            }
            if let code = inviteCode(detail) {
                LabeledContent("nativeR2.city.lobby.code") { Text(verbatim: code).monospaced().textSelection(.enabled) }
            }
        } header: {
            Text(verbatim: detail.team.title)
        }
        Section("nativeR2.city.lobby.membersHeader") {
            ForEach(detail.members) { member in
                let remove = TeamAction.remove(teamID: detail.team.id, memberID: member.id)
                let canRemove = remove.isAllowed(detail: detail)
                LabeledContent {
                    HStack(spacing: CYSpacing.xs) {
                        Text(member.isCaptain ? "team.member.captain" : member.role == 0 ? "team.member.player" : "team.member.unknownRole")
                        // The swipe's action in sight; both open the same review question.
                        if canRemove { memberMenu(member, remove: remove) }
                    }
                } label: {
                    Label {
                        if member.name.isEmpty { Text("playx.player.unnamed") } else { Text(verbatim: member.name) }
                    } icon: {
                        Image(systemName: member.isCaptain ? "crown" : "person.crop.circle")
                    }
                }
                .swipeActions(edge: .trailing) {
                    if canRemove, !model.actionLocked {
                        Button("team.remove", role: .destructive) { model.prepare(remove) }
                    }
                }
                .accessibilityIdentifier("nativeR2.city.lobby.member.\(member.id)")
            }
        }
        if detail.leader == true, detail.team.status == .recruiting, detail.team.joinMode != .unknown {
            Section {
                Toggle("nativeR2.city.lobby.public", isOn: publicBinding(detail))
                    .disabled(model.actionLocked)
                    .accessibilityIdentifier("nativeR2.city.lobby.public")
            } footer: {
                Text("nativeR2.city.lobby.publicFooter")
            }
        }
    }

    private func memberMenu(_ member: TeamMember, remove: TeamAction) -> some View {
        Menu {
            Button(role: .destructive) { model.prepare(remove) } label: { Label("team.remove", systemImage: "person.badge.minus") }
                .accessibilityIdentifier("nativeR2.city.lobby.member.\(member.id).remove")
        } label: {
            Image(systemName: "ellipsis")
                .foregroundStyle(.secondary)
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .contentShape(Rectangle())
        }
        .disabled(model.actionLocked)
        .accessibilityLabel(member.name.isEmpty ? Text("nativeR2.city.lobby.memberActions.unnamed")
                                                : Text("nativeR2.city.lobby.memberActions \(member.name)"))
        .accessibilityIdentifier("nativeR2.city.lobby.member.\(member.id).actions")
    }

    /// The switch shows the confirmed mode; flipping it opens the existing review, never a direct write.
    private func publicBinding(_ detail: TeamDetail) -> Binding<Bool> {
        Binding(
            get: { (model.coordinator.confirmedJoinMode ?? detail.team.joinMode) == .publicApplication },
            set: { isPublic in
                let action = TeamAction.changeJoinMode(teamID: detail.team.id, mode: isPublic ? .publicApplication : .invitation)
                if action.isAllowed(detail: detail) { model.prepare(action) }
            })
    }

    private func inviteCode(_ detail: TeamDetail) -> String? {
        guard detail.joined == true, detail.team.status == .recruiting,
              let code = detail.team.inviteCode, TeamLookup.validInvite(code) else { return nil }
        return code
    }

    private func load() async {
        await model.run { await model.coordinator.loadTeams() }
        if let team = myTeam {
            loadedTeamID = team.id
            await model.run { await model.coordinator.loadDetail(.id(team.id), requireMembership: true) }
        } else {
            loadedTeamID = nil
        }
        readDone = true
    }
}

/// Signed-out lobby: MP global 登录 (cy-empty no-permission · cta 登录); no button when sign-in cannot open here.
struct OrientLobbySignedOutState: View {
    let signIn: (() -> Void)?
    let actionID: String

    var body: some View {
        // Liquid Dark empty state (std-refs 1685): outlined card + capsule action.
        CYEmptyState(systemImage: "person.crop.circle", "orientLobby.signIn",
                     actionTitle: signIn == nil ? nil : "mp.common.signIn",
                     actionIdentifier: actionID,
                     action: signIn)
    }
}
