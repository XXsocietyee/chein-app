import SwiftUI

private struct TeamCommandWriterKey: EnvironmentKey { static let defaultValue: TeamCommandWriter? = nil }
extension EnvironmentValues {
    var teamCommandWriter: TeamCommandWriter? {
        get { self[TeamCommandWriterKey.self] }
        set { self[TeamCommandWriterKey.self] = newValue }
    }
}

/// Embed in an existing NavigationStack. A session-owned factory creates isolated route models.
@MainActor struct TeamHomeView: View {
    @StateObject private var model: TeamScreenModel
    @State private var readOwner = ManualMapReadTaskOwner()
    let makeCoordinator: () -> TeamCoordinator
    var onLogin: (() -> Void)?
    var nearbyDestination: (([OwnedTeam]) -> AnyView)?
    var onOpenInvitation: ((TeamInvitationRoute) -> Void)?
    init(coordinator: TeamCoordinator, makeCoordinator: @escaping () -> TeamCoordinator, onLogin: (() -> Void)? = nil, nearbyDestination: (([OwnedTeam]) -> AnyView)? = nil, onOpenInvitation: ((TeamInvitationRoute) -> Void)? = nil) {
        _model = StateObject(wrappedValue: TeamScreenModel(coordinator)); self.makeCoordinator = makeCoordinator; self.onLogin = onLogin; self.nearbyDestination = nearbyDestination; self.onOpenInvitation = onOpenInvitation
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                CYGroupedSectionCard {
                    NavigationLink {
                        TeamInvitationEntryView(makeCoordinator: makeCoordinator, onLogin: onLogin, onOpen: onOpenInvitation)
                    } label: {
                        HStack(spacing: CYDS.Space.x3) {
                            Label("nativeNav.team.open", systemImage: "person.badge.plus")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if (model.coordinator.authenticated || model.coordinator.messageKey != "team.signIn"),
                   model.coordinator.canSimulate || model.coordinator.messageKey != nil || (model.coordinator.writeState == .rejected && model.coordinator.rejectionMessage != nil) {
                    CYGroupedSectionCard {
                        TeamNotice(coordinator: model.coordinator)
                    }
                }
                if !model.coordinator.authenticated {
                    // MP login gate: one 登录后查看我的队伍 state with 登录 as its only action, not a loose text button.
                    CYGroupedSectionCard {
                        ContentUnavailableView {
                            Label { Text("team.signIn").accessibilityIdentifier("team.signedOut") } icon: { Image(systemName: "person.crop.circle") }
                        } actions: { CYStateActions {
                            if let onLogin {
                                Button("mp.common.signIn", action: onLogin)
                                    .buttonStyle(.cy(.primary))
                                    .accessibilityIdentifier("team.signInAction")
                            }
                        } }
                    }
                } else if model.running && model.coordinator.currentTeams.isEmpty {
                    CYSkeleton(variant: .row, label: "team.loading")
                        .accessibilityIdentifier("team.loading")
                        .padding(.horizontal, CYDS.Space.pageX)
                }
                else if model.coordinator.hasCurrentTeamsRead && model.coordinator.messageKey == nil && model.coordinator.currentTeams.isEmpty {
                    CYGroupedSectionCard {
                        ContentUnavailableView {
                            Label { Text("team.empty").accessibilityIdentifier("team.empty") } icon: { Image(systemName: "person.3") }
                        } description: { Text("team.empty.detail") }
                    }
                }
                if !model.coordinator.currentTeams.isEmpty {
                    CYGroupedSectionCard {
                        ForEach(Array(model.coordinator.currentTeams.enumerated()), id: \.element.id) { index, team in
                            if index > 0 {
                                Divider().overlay(CYDS.Tone.hairline)
                            }
                            NavigationLink { TeamDetailView(lookup: .id(team.id), coordinator: makeCoordinator(), makeCoordinator: makeCoordinator) } label: {
                                HStack(spacing: CYDS.Space.x3) {
                                    TeamHomeRow(team: team)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .cyText(.label)
                                        .foregroundStyle(CYDS.Tone.text3)
                                        .accessibilityHidden(true)
                                }
                                .frame(minHeight: CYDS.Size.touch)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("team.row.\(team.id)")
                        }
                    }
                }
                if model.coordinator.authenticated && model.coordinator.configured {
                    Button("team.refresh") {
                        let permit = model.captureRun()
                        readOwner.start { await reload(permit: permit) }
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(model.running)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("team.refresh")
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .cyPageTitle("team.title")
            .toolbar { if let nearbyDestination { NavigationLink("nearby.title") { nearbyDestination(model.coordinator.currentTeams) } } }
            .task {
                guard !Task.isCancelled else { return }
                readOwner.activate()
                await readOwner.run { await reload() }
            }.refreshable { await readOwner.run { await reload() } }
            .onDisappear { readOwner.deactivate(); model.leave() }
        .themeDomain(.player)
    }
    private func reload(permit: TeamScreenModel.RunPermit? = nil) async {
        await model.run(permit: permit) { await model.coordinator.loadTeams() }
    }
}
/// Settings-style team row: title over status, members and join mode (the same facts `TeamCard` showed).
private struct TeamHomeRow: View {
    let team: OwnedTeam
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Group {
                    if team.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { Text("team.untitled") }
                    else { Text(verbatim: team.title) }
                }
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
                HStack(spacing: CYDS.Space.x1) {
                    Text(LocalizedStringKey(team.status.key))
                    Text(verbatim: "·").accessibilityHidden(true)
                    if let joined = team.joinedCount, let max = team.maxMembers {
                        (Text("team.members.count") + Text(verbatim: " \(joined) / \(max)"))
                            .accessibilityLabel(Text("team.members.count") + Text(verbatim: " ") + Text("g6a11y.team.members.ofMax \(joined) \(max)"))
                    } else { Text("team.members.unknown") }
                    Text(verbatim: "·").accessibilityHidden(true)
                    Text(LocalizedStringKey(team.joinMode.key))
                }
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            }
        } icon: {
            Image(systemName: "person.3")
                .foregroundStyle(CYDS.Tone.text2)
        }
    }
}

@MainActor struct TeamDetailView: View {
    let lookup: TeamLookup
    @StateObject private var model: TeamScreenModel
    @State private var readOwner = ManualMapReadTaskOwner()
    @State private var invitationPreview = false
    let makeCoordinator: () -> TeamCoordinator
    let requiresMembership: Bool
    let readOnly: Bool
    var onLogin: (() -> Void)?
    /// Source join links that still carry the retired `?teamId=` form (邀请链接已升级).
    var legacyTeamID = false
    /// mp-nav r3 (30): pushed from a team detail's 加入队伍, so 查看队伍 goes back to it (MP join.js goDetail navigateBack).
    var returnsToTeamDetail = false
    @Environment(\.teamReformHooks) private var reformHooks
    @Environment(\.teamChannelManagementHooks) private var channelManagementHooks
    @Environment(\.teamCommandWriter) private var commandWriter
    @Environment(\.dismiss) private var dismiss
    @State private var reformSheet: TeamReformSheet?
    @State private var liftedMemberID: Int?
    init(lookup: TeamLookup, coordinator: TeamCoordinator, makeCoordinator: @escaping () -> TeamCoordinator, requiresMembership: Bool = false, readOnly: Bool = false, onLogin: (() -> Void)? = nil, legacyTeamID: Bool = false, returnsToTeamDetail: Bool = false) {
        self.lookup = lookup; self.makeCoordinator = makeCoordinator; self.requiresMembership = requiresMembership; self.readOnly = readOnly
        self.onLogin = onLogin; self.legacyTeamID = legacyTeamID; self.returnsToTeamDetail = returnsToTeamDetail
        _model = StateObject(wrappedValue: TeamScreenModel(coordinator))
    }
    private var pageKind: TeamPageKind { invitationCode == nil ? .detail : .invitation }
    private var invitationCode: String? { if case .invitation(let code) = lookup { return code.trimmingCharacters(in: .whitespacesAndNewlines) }; return nil }
    private var hasTeamNotice: Bool {
        model.coordinator.canSimulate || model.coordinator.messageKey != nil ||
            (model.coordinator.writeState == .rejected && model.coordinator.rejectionMessage != nil)
    }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: CYDS.Space.x4) {
                detailStatusBlocks
                if let detail = model.coordinator.detail, invitationCode != nil {
                    invitationContent(detail: detail)
                } else if let detail = model.coordinator.detail {
                    teamDetailContent(detail: detail)
                }
                // C-D9: 重新加载 only when the read failed; a loaded detail refreshes by pull-to-refresh.
                if lookup.isValid && model.coordinator.authenticated && model.coordinator.retiredMembershipTeamID == nil,
                   model.coordinator.readFailure != nil || model.coordinator.detail == nil {
                    Button("team.refresh") {
                        let permit = model.captureRun()
                        readOwner.start { await reload(permit: permit) }
                    }
                    .buttonStyle(.cy(.secondary))
                    .disabled(model.running)
                    .padding(.horizontal, CYDS.Space.pageX)
                    .accessibilityIdentifier("team.refresh")
                }
            }
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            if let invitationCode, let detail = model.coordinator.detail {
                VStack(spacing: CYDS.Space.x2) { invitationActions(detail: detail, invitationCode: invitationCode) }
                    .padding(.horizontal, CYDS.Space.pageX)
                    .padding(.vertical, CYDS.Space.x2)
            }
        }
        .appNavigationTitle(invitationCode == nil ? "team.detail" : "team.invitation")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                guard !Task.isCancelled else { return }
                readOwner.activate()
                await readOwner.run { await reload() }
            }.refreshable { await readOwner.run { await reload() } }
            .onDisappear { readOwner.deactivate(); model.leave() }
            .cySheet(item: nonJoinReviewBinding) { TeamReviewSheet(model: model, review: $0).cySheet() }
            .cySheet(isPresented: $invitationPreview) { Group { if let team = model.coordinator.detail?.team { TeamInvitePreview(team: team, model: model) } }.cySheet() }
            .cySheet(item: $reformSheet, onDismiss: { let permit = model.captureRun(); readOwner.start { await reload(permit: permit) } }) { sheet in Group { if let reformHooks { TeamReformSheetHost(sheet: sheet, hooks: reformHooks) } }.cySheet(detents: [.large]) }
        .modifier(TeamWriteResultHaptics(state: model.coordinator.writeState))
        .modifier(TeamConfirmedWriteFollowUp(state: model.coordinator.writeState,
                                             retired: model.coordinator.retiredMembershipTeamID != nil,
                                             onConfirmed: followUpConfirmedWrite))
        .themeDomain(.player)
    }

    @ViewBuilder private var detailStatusBlocks: some View {
        if hasTeamNotice {
            CYGroupedSectionCard {
                TeamNotice(coordinator: model.coordinator)
            }
        }
        // MP detail/join wxml:5-14: the unknown-outcome recovery card sits at the top of the page.
        if !readOnly, let pending = model.coordinator.pending {
            CYGroupedSectionCard {
                Button("team.checkOutcome") {
                    let permit = model.captureRun()
                    Task { await model.run(permit: permit) { await model.coordinator.checkOutcome() } }
                }
                .buttonStyle(.cy(.secondary))
                .disabled(model.running || !model.coordinator.canSimulate)
                .accessibilityIdentifier("team.checkOutcome")
                teamRecoveryButtons(pending: pending)
            }
        }
        if model.running && model.coordinator.detail == nil {
            CYSkeleton(variant: .detail, label: LocalizedStringKey(TeamPagePresentation.loadingKey(pageKind, hasDetail: false)))
                .accessibilityIdentifier("team.loading")
                .padding(.horizontal, CYDS.Space.pageX)
        } else if model.running {
            ProgressView { Text(LocalizedStringKey(TeamPagePresentation.loadingKey(pageKind, hasDetail: true))) }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("team.loading")
                .padding(.horizontal, CYDS.Space.pageX)
        }
        if !model.running, let state = TeamPagePresentation.blockingState(kind: pageKind, messageKey: model.coordinator.messageKey,
                                                                        hasDetail: model.coordinator.detail != nil, legacyTeamID: legacyTeamID,
                                                                        failure: model.coordinator.readFailure,
                                                                        refused: model.coordinator.readRefused) {
            CYGroupedSectionCard {
                TeamPageStateView(state: state, signIn: onLogin, reload: stateReload)
            }
        }
        // pages/team/join readout: no detail, no failure, not loading is the empty invitation, never a blank page.
        if invitationCode != nil, !model.running,
           TeamPagePresentation.invitationReadout(loading: model.running, detail: model.coordinator.detail,
                                                  messageKey: model.coordinator.messageKey, failure: model.coordinator.readFailure,
                                                  legacyTeamID: legacyTeamID) == .empty {
            CYGroupedSectionCard {
                ContentUnavailableView {
                    Label { Text("team.join.empty").accessibilityIdentifier("team.join.empty") } icon: { Image(systemName: "person.3") }
                } description: { Text("team.join.emptyDetail") }
            }
        }
        if let banner = TeamPagePresentation.staleBanner(kind: pageKind, messageKey: model.coordinator.messageKey, hasDetail: model.coordinator.detail != nil) {
            CYGroupedSectionCard {
                TeamStaleBanner(title: banner.title, detail: banner.detail)
            }
        }
        // A confirmed quit / disband shows its own result in the notice above; this label is for other retirements.
        if model.coordinator.retiredMembershipTeamID != nil, model.coordinator.writeState != .acknowledged {
            CYGroupedSectionCard {
                Label("team.changed", systemImage: "person.crop.circle.badge.xmark")
                    .foregroundStyle(CYColor.warningText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("teamMembershipRetired")
            }
        }
    }

    @ViewBuilder private func invitationContent(detail: TeamDetail) -> some View {
        // MP team/join: `.tj-head` (title), then the `.tj-card` (seats, 当前成员 / 加入方式, 邀请到期).
        // The join hint and the one action live in the bottom bar (`.tj-bar`).
        CYGroupedSectionCard {
            TeamPageHeader(detail: detail, kind: .invitation)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("team.detail.card")
        }
        CYGroupedSectionCard {
            TeamJoinSeatRow(detail: detail)
            Divider().overlay(CYDS.Tone.hairline)
            TeamPageFacts(detail: detail, kind: .invitation)
            TeamSeatFactsCard(detail: detail, invitation: true)
        }
    }

    @ViewBuilder private func teamDetailContent(detail: TeamDetail) -> some View {
        // MP `.team-head`: status, title, join mode, 当前成员 / 场次开始.
        CYGroupedSectionCard {
            TeamPageHeader(detail: detail, kind: pageKind, confirmedJoinMode: model.coordinator.confirmedJoinMode)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("team.detail.card")
        }
        // U06-01 `.tm-seats`: member seats + open seats, then the seat chips and the invitation deadline.
        CYGroupedSectionCard {
            TeamDetailSeatStrip(detail: detail)
            TeamSeatFactsCard(detail: detail)
        }
        // MP `.team-actions` (status 0): 邀请队友, then 二维码 for members or 加入队伍 for non-members.
        teamActionsCard(detail: detail)
        if detail.leader == true, detail.team.status == .recruiting {
            // Mini leader card (公开招募): shown right after the actions, before the member list.
            let currentMode = model.coordinator.confirmedJoinMode ?? detail.team.joinMode
            // C-D5 (MP index.wxml:66-75): 公开招募 is one switch. G8-J (MP index.js:436-450 `onJoinModeChange`): flipping
            // it sends the join-mode command at once, like the MP; the switch shows the confirmed mode until the
            // server answers. Without a submit authority the review sheet still explains why.
            let target: TeamJoinMode = currentMode == .publicApplication ? .invitation : .publicApplication
            let action = TeamAction.changeJoinMode(teamID: detail.team.id, mode: target)
            CYGroupedSectionCard {
                Toggle(isOn: Binding(get: { currentMode == .publicApplication },
                                     set: { _ in if !readOnly, action.isAllowed(detail: detail) { submitDirectly(action) } })) {
                    Text("team.mode.public")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .disabled(readOnly || model.actionLocked || currentMode == .unknown || !action.isAllowed(detail: detail))
                .accessibilityValue(Text(LocalizedStringKey(currentMode.key)))
                .accessibilityIdentifier("team.mode.change.\(target.rawValue)")
            }
            // r8 C-D2 (MP team/detail wxml:76-95, js:340-376): the leader sees and handles 入队申请 here.
            if !readOnly { TeamDetailApplicantsHost(teamID: detail.team.id) }
        }
        CYGroupedSectionCard("team.members.title") {
            if detail.members.isEmpty {
                ContentUnavailableView("team.page.membersEmpty", systemImage: "person.2")
            } else {
                teamMemberAvatarStack(detail.members)
            }
            ForEach(Array(detail.members.enumerated()), id: \.element.id) { index, member in
                if index > 0 { Divider().overlay(CYDS.Tone.hairline) }
                let action = TeamAction.remove(teamID: detail.team.id, memberID: member.id)
                // Borderless keeps 移出 its own tap target instead of the whole row.
                TeamMemberRow(member: member, remove: !readOnly && action.isAllowed(detail: detail) ? { model.prepare(action) } : nil)
                    .buttonStyle(.plain)
                    .disabled(model.actionLocked)
            }
        }
        // C-D6: MP order — 队伍进度 / 排名 before the destructive 退出 / 解散 (destructive last).
        if !readOnly {
            TeamReformEntries(detail: detail, hooks: reformHooks) { reformSheet = $0 }.disabled(model.actionLocked)
        }
        // G8-J (MP detail wxml:149-154): 退出 / 解散 with no caption under them; the no-refund fact is in the
        // confirmation's consequences (MP danger-actions team.quit / team.disband).
        let canLeave = !readOnly && TeamAction.leave(teamID: detail.team.id).isAllowed(detail: detail)
        let canDisband = !readOnly && TeamAction.disband(teamID: detail.team.id).isAllowed(detail: detail)
        if canLeave || canDisband {
            CYGroupedSectionCard {
                actionButton(.leave(teamID: detail.team.id), detail: detail, labelKey: TeamPagePresentation.leaveLabelKey(detail))
                if canLeave && canDisband { Divider().overlay(CYDS.Tone.hairline) }
                actionButton(.disband(teamID: detail.team.id), detail: detail)
            }
        }
        // C-D3: 举报队伍 for members who are not the leader (the entry hides itself until its access is enabled).
        if detail.leader != true {
            TeamReportEntryButton(teamID: detail.team.id)
                .padding(.horizontal, CYDS.Space.pageX)
        }
        // App-only extensions the MP page lacks, after every MP section: they render only when the
        // server sends story-role / shared-outcome facts, or when team chat management is installed.
        if detail.roleFacts != nil || detail.sharedOutcome != nil {
            TeamRoleAndSharedSection(role: detail.roleFacts, shared: detail.sharedOutcome)
        }
        if let channelManagementHooks,
           let source = NativeTeamChannelManagementSource(coordinator: model.coordinator, lookup: lookup, readOnly: readOnly) {
            NativeChannelManagementTeamEntry(destinations: channelManagementHooks.destinations, detail: source.detail, makeFlow: { selected in
                guard source.isCurrent(for: selected) else { return nil }
                return channelManagementHooks.makeFlow(selected)
            }).disabled(model.running || model.coordinator.busy)
        }
    }

    @ViewBuilder private func teamActionsCard(detail: TeamDetail) -> some View {
        let hasInvite = !readOnly && detail.team.status == .recruiting && detail.team.inviteCode.map(TeamLookup.validInvite) == true
        let hasQR = !readOnly && detail.team.status == .recruiting && (detail.joined == true || detail.leader == true)
        let joinCode = !readOnly ? TeamPagePresentation.joinRouteCode(detail) : nil
        // 队伍邀请码 pill (owner-approved 2026-12-05, mirrors the mini-program team detail): members of a recruiting team only.
        // For members it replaces the expandable invite card below (code, avatars, count and share were all repeated on
        // this page); people who reached the page through an invitation still get that card.
        let showsPill = hasInvite && (detail.joined == true || detail.leader == true)
        if showsPill, let code = detail.team.inviteCode {
            TeamInvitePill(code: code)
                .padding(.horizontal, CYDS.Space.pageX)
                .disabled(model.actionLocked)
        }
        if hasInvite || hasQR || joinCode != nil {
            CYGroupedSectionCard {
                if !readOnly, detail.team.status == .recruiting, let code = detail.team.inviteCode, TeamLookup.validInvite(code) {
                    if !showsPill {
                        TeamExpandableInviteCard(detail: detail, inviteCode: code)
                            .disabled(model.actionLocked)
                        Divider().overlay(CYDS.Tone.hairline)
                    }
                    Button { invitationPreview = true } label: {
                        HStack {
                            Text("team.page.inviteTeammates")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.actionLocked)
                    .accessibilityIdentifier("team.invitePreview")
                }
                if hasQR {
                    // l-misc: the team mini-program code and join code come only from the server reply.
                    // C-D10: 二维码 opens the 队伍二维码 sheet, which reads the code as it opens.
                    if hasInvite { Divider().overlay(CYDS.Tone.hairline) }
                    TeamInviteQRSheetButton(teamID: detail.team.id)
                }
                if let code = joinCode {
                    if hasInvite || hasQR { Divider().overlay(CYDS.Tone.hairline) }
                    NavigationLink {
                        TeamDetailView(lookup: .invitation(code), coordinator: makeCoordinator(), makeCoordinator: makeCoordinator, onLogin: onLogin,
                                       returnsToTeamDetail: true)
                    } label: {
                        HStack {
                            Text("team.page.joinTeam")
                                .cyText(.cardTitle)
                                .foregroundStyle(CYDS.Tone.text)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text3)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: CYDS.Size.touch)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.actionLocked)
                    .accessibilityIdentifier("teamPage.joinRoute")
                }
            }
        }
    }
    private func teamMemberAvatarStack(_ members: [TeamMember]) -> some View {
        let shown = Array(members.prefix(8))
        return HStack(spacing: CYDS.Space.x3) {
            CYAvatarGroup(items: shown, lifted: liftedMemberID, size: CYAvatarSize.sm.rawValue, overlap: 10) { member in
                Button {
                    CYHaptic.select()
                    liftedMemberID = liftedMemberID == member.id ? nil : member.id
                } label: {
                    CYAvatarView(url: Self.memberAvatarURL(member), name: member.name, size: .sm, showAccentRing: member.isCaptain)
                        .overlay(Circle().strokeBorder(CYDS.Tone.card, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: member.name))
            }
            Spacer(minLength: 0)
            if let lifted = shown.first(where: { $0.id == liftedMemberID }), !lifted.name.isEmpty {
                Text(verbatim: lifted.name)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, CYDS.Space.x1)
        .accessibilityIdentifier("team.members.avatarGroup")
    }
    private static func memberAvatarURL(_ member: TeamMember) -> URL? {
        guard let raw = member.memberAvatar?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }
    /// P0-8 (MP team/detail `terminal`): a confirmed quit / disband shows its result, then returns to 我的队伍, which
    /// reads `/api/team/my` again on appear. Any other confirmed command on a team page re-reads `/api/team/info`.
    private func followUpConfirmedWrite(retired: Bool) {
        guard !readOnly, invitationCode == nil else { return }
        if retired {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                if model.coordinator.retiredMembershipTeamID != nil { dismiss() }
            }
            return
        }
        let permit = model.captureRun()
        readOwner.start { await reload(permit: permit) }
    }
    /// C-J5 (MP team/join `.tj-bar`): the invitation's one action sits in the bottom bar, outside the scroll.
    @ViewBuilder private func invitationActions(detail: TeamDetail, invitationCode: String) -> some View {
        let retry = TeamPagePresentation.showsJoinRetry(model.coordinator.writeState, page: pageKind)
        let blockerCopy = TeamJoinBlockerCopy.first(detail.viewer)
        let blocker = blockerCopy?.key
        // MP join wxml:52-53: the refused-join error, else the server's join hint while not joined.
        if retry, model.coordinator.postJoinDetailID == nil, detail.joined != true, TeamPagePresentation.invitationCTA(detail) == .join {
            TeamJoinRetryNotice(reasonKey: model.coordinator.rejectionCode.map { TeamSeatPresentation.rejectionKey($0) })
        } else if detail.joined != true, model.coordinator.postJoinDetailID == nil, let blocker {
            Label { Text(LocalizedStringKey(blocker), tableName: blockerCopy?.table) } icon: { Image(systemName: "exclamationmark.circle") }
                .font(.subheadline).foregroundStyle(CYColor.warningText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("teamViewer.joinHint")
        }
        if returnsToTeamDetail, model.coordinator.postJoinDetailID != nil || detail.joined == true {
            // mp-nav r3 (30): MP join.js:229-237 goDetail — the page under this one is the team detail, so go back
            // to it (it reads again on appear) instead of stacking a second detail.
            Button { dismiss() } label: { Text("team.page.openTeam").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary)).disabled(model.running || model.coordinator.busy)
                .accessibilityLabel(G1TJ.text("g1tj.team.openJoined"))  // MP team/join aria-label 查看已加入的队伍
                .accessibilityIdentifier("team.invitation.backToDetail")
        }
        else if let teamID = model.coordinator.postJoinDetailID {
            NavigationLink {
                TeamDetailView(lookup: .id(teamID), coordinator: makeCoordinator(), makeCoordinator: makeCoordinator, requiresMembership: true, readOnly: true)
            } label: { Text("team.page.openTeam").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary)).disabled(model.running || model.coordinator.busy)
                .accessibilityLabel(G1TJ.text("g1tj.team.openJoined"))  // MP team/join aria-label 查看已加入的队伍
                .accessibilityIdentifier("team.postJoin.openDetail")
        }
        else if detail.joined == true {
            // MP join wxml:55 查看队伍 (goDetail) is the one action for a member.
            NavigationLink {
                TeamDetailView(lookup: .id(detail.team.id), coordinator: makeCoordinator(), makeCoordinator: makeCoordinator, requiresMembership: true)
            } label: { Text("team.page.openTeam").frame(maxWidth: .infinity) }
                .buttonStyle(.cy(.primary)).disabled(model.actionLocked)
                .accessibilityLabel(G1TJ.text("g1tj.team.openJoined"))  // MP team/join aria-label 查看已加入的队伍
                .accessibilityIdentifier("team.invitation.openDetail")
        }
        else if TeamPagePresentation.invitationCTA(detail) == .join {
            // C-J2 (MP team/join wxml:55, js goBuyTicket): a TICKET_REQUIRED rejection, or the `/info` join blocker
            // TICKET_REQUIRED, on an activity team (ownerType 2) makes the primary 去买这一场的票 → registration page.
            // G9-noiap (owner 2026-12-01, v1 without IAP): 去买这一场的票 is a purchase CTA; not built while payment is closed.
            if ReleaseMoneyWriteSwitch.paymentEnabled,
               TeamSeatPresentation.showsBuyTicket(errorCode: model.coordinator.rejectionCode) || blocker == "team.blocker.TICKET_REQUIRED",
               let owner = detail.team.ownerKey, owner.type == 2 {
                NavigationLink {
                    MPReviewedPageScreen(page: "pages/activity/baoming/baoming", query: ["activityId": String(owner.id)])
                } label: { Text("fixr3.team.buyTicket").frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary)).disabled(model.actionLocked)
                    .accessibilityIdentifier("teamPage.buyTicket")
            } else {
                actionButton(.join(teamID: detail.team.id, inviteCode: invitationCode), detail: detail,
                             labelKey: retry ? "team.page.retryJoin" : "mpr3.team.acceptJoin")
            }
        }
        else { TeamClosedInvitationButton(cta: TeamPagePresentation.invitationCTA(detail)) }
    }
    /// C-D12 recovery card. `checkOutcome()` stays synthetic. Query, retry, and cancel share one key and the original fields.
    @ViewBuilder private func teamRecoveryButtons(pending: TeamPendingRecord) -> some View {
        let command = model.recoveryCommand?.targetKey == pending.targetKey ? model.recoveryCommand : nil
        let key = command?.key ?? pending.targetKey
        let fields = command?.fields ?? [:]
        // Gap #6: the team command was sent with the journal's operation id; the recovery card addresses that request.
        let requestID = TeamCommandWriter.requestID(for: pending.operationID)
        Button {
            commandWriter?.adopt(key: key, requestID: requestID)
            let permit = model.captureRun()
            Task { await model.run(permit: permit) { _ = await commandWriter?.query(key: key) } }
        } label: { Text("team.recovery.query") }
            .disabled(model.running).accessibilityIdentifier("team.recovery.query")
        Button {
            guard fields["action"] != nil else { return }
            commandWriter?.adopt(key: key, requestID: requestID)
            let permit = model.captureRun()
            Task { await model.run(permit: permit) {
                if fields["action"] == "handle", AccountPublishContractLane.isInstalled,
                   let memberID = fields["memberId"], let targetID = fields["targetId"] {
                    let approved = fields["approved"] == "true" || fields["approved"] == "1"
                    _ = await AccountPublishContractLane.handleApplicant(memberID: memberID, teamID: targetID, approved: approved)
                } else {
                    _ = await commandWriter?.submit(key: key, path: "api/team/command", fields: fields)
                }
            } }
        } label: { Text("team.recovery.retry") }
            .disabled(model.running).accessibilityIdentifier("team.recovery.retry")
        Button {
            guard fields["action"] != nil else { return }
            commandWriter?.adopt(key: key, requestID: requestID)
            let permit = model.captureRun()
            Task { await model.run(permit: permit) { _ = await commandWriter?.cancel(key: key, fields: fields) } }
        } label: { Text("team.recovery.abort") }
            .disabled(model.running).accessibilityIdentifier("team.recovery.abort")
        Text("team.recovery.abortNote")
            .font(.footnote).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("team.recovery.abortNote")
    }
    @ViewBuilder private func actionButton(_ action: TeamAction, detail: TeamDetail, labelKey: String? = nil) -> some View {
        if !readOnly, action.isAllowed(detail: detail) {
            if case .join = action {
                // Mini-program 加入队伍 is the page's one primary action. C-J3 (MP join wxml:57-60): it joins
                // directly and reads 加入中… while the request runs; no review sheet in between.
                Button { submitDirectly(action) } label: {
                    Group {
                        if model.running, case .join? = model.coordinator.review?.action {
                            Text("fixr3.team.joining")
                        } else {
                            Text(LocalizedStringKey(labelKey ?? action.key))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                    .buttonStyle(.cy(.primary)).disabled(model.actionLocked)
                    .accessibilityIdentifier(action.key)
            } else {
                // 解散队伍 is the source's danger action; native destructive role keeps it red.
                if case .disband = action {
                    Button(role: .destructive) { model.prepare(action) } label: {
                        Text(LocalizedStringKey(labelKey ?? action.key))
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.danger)
                            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.actionLocked)
                    .accessibilityIdentifier(action.key)
                } else {
                    Button(role: destructiveRole(action)) { model.prepare(action) } label: {
                        Text(LocalizedStringKey(labelKey ?? action.key))
                            .cyText(.cardTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .frame(maxWidth: .infinity, minHeight: CYDS.Size.touch, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.actionLocked)
                    .accessibilityIdentifier(action.key)
                }
            }
        }
    }
    /// C-J3: prepare and confirm in one tap (加入队伍, and the 公开招募 switch). Without a submit authority the review
    /// stays and its sheet explains why.
    private func submitDirectly(_ action: TeamAction) {
        model.prepare(action)
        model.rememberRecovery(action)
        guard model.coordinator.canSubmit, let review = model.coordinator.review else { return }
        let permit = model.captureRun()
        Task {
            guard model.coordinator.review == review else { return }
            _ = await model.run(permit: permit) { await model.coordinator.confirm(review) }
        }
    }
    /// The join and join-mode reviews are confirmed in place (C-J3, MP `onJoinModeChange`); every other review keeps its sheet.
    private var nonJoinReviewBinding: Binding<TeamReview?> {
        Binding(get: {
            guard let review = model.coordinator.review else { return nil }
            if case .join = review.action, model.coordinator.canSubmit { return nil }
            if case .changeJoinMode = review.action, model.coordinator.canSubmit { return nil }
            return review
        }, set: { model.reviewBinding.wrappedValue = $0 })
    }
    private func destructiveRole(_ action: TeamAction) -> ButtonRole? {
        if case .disband = action { return .destructive }
        return nil
    }
    private var stateReload: (() -> Void)? {
        guard lookup.isValid else { return nil }
        return {
            let permit = model.captureRun()
            readOwner.start { await reload(permit: permit) }
        }
    }
    private func reload(permit: TeamScreenModel.RunPermit? = nil) async {
        await model.run(permit: permit) {
            if readOnly, case .id(let teamID) = lookup { await model.coordinator.loadPostJoinDetail(teamID: teamID) }
            else if invitationCode == nil, model.coordinator.retiredMembershipTeamID == nil,
                    TeamConfirmedWriteFollowUp.readsBack(model.coordinator.writeState) { _ = await model.coordinator.readBackConfirmedWrite() }
            else { await model.coordinator.loadDetail(lookup, requireMembership: requiresMembership) }
        }
    }
}

/// G8-J (MP pages/team/utils/team-seats.js:5-16, 48-51 `blockerText`): the first join blocker that has copy, in the
/// server's order. Besides Core's known blockers it covers INVITE_REVOKED (邀请已失效) and INVITE_EXPIRED (邀请已过期).
enum TeamJoinBlockerCopy {
    static func first(_ viewer: TeamViewerFacts?) -> (key: String, table: String?)? {
        for code in viewer?.joinBlockers ?? [] {
            if TeamSeatPresentation.knownBlockers.contains(code) { return ("team.blocker.\(code)", nil) }
            if code == "INVITE_REVOKED" { return ("team.blocker.INVITE_UNAVAILABLE", nil) }
            if code == "INVITE_EXPIRED" { return ("g8jj.team.inviteExpired", G8JJ.table) }
        }
        return nil
    }
}

/// C-D10 (MP team/detail wxml:58, 170-180): 二维码 opens the 队伍二维码 sheet with the mini-program code and 加入码.
/// Absent when no QR reader is installed, like the inline section it wraps.
struct TeamInviteQRSheetButton: View {
    @Environment(\.playerGapService) private var service
    let teamID: Int
    @State private var shown = false
    var body: some View {
        if service != nil {
            Button { shown = true } label: {
                HStack(spacing: CYDS.Space.x3) {
                    Label("fixr3.team.qr", systemImage: "qrcode")
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.text3)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CYDS.Size.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("fixr3.team.qr.a11y"))
            .accessibilityIdentifier("team.qr.open")
            .cySheet(isPresented: $shown) {
                NavigationStack {
                    ScrollView { TeamInviteQRSection(teamID: teamID, loadsOnAppear: true).padding(CYDS.Space.pageX) }
                        .background(CYDS.Tone.bg.ignoresSafeArea())
                        .navigationTitle(Text("fixr3.team.qr.title")).navigationBarTitleDisplayMode(.inline)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .themeDomain(.player)
            }
        }
    }
}

/// P0-8: runs the team page's follow-up once a write is server-confirmed (typed, so the page body type-checks in time).
private struct TeamConfirmedWriteFollowUp: ViewModifier {
    let state: TeamCoordinator.WriteState
    let retired: Bool
    let onConfirmed: (Bool) -> Void
    func body(content: Content) -> some View {
        content.onChange(of: state, changed)
    }
    private func changed(_ old: TeamCoordinator.WriteState, _ new: TeamCoordinator.WriteState) {
        if old != new, Self.readsBack(new) { onConfirmed(retired) }
    }
    /// A confirmed result whose page still shows the pre-write detail.
    static func readsBack(_ state: TeamCoordinator.WriteState) -> Bool { state == .acknowledged }
}

/// Success / warning haptics on the confirmed team command result, split out of the team page body so it type-checks in time.
private struct TeamWriteResultHaptics: ViewModifier {
    let state: TeamCoordinator.WriteState
    func body(content: Content) -> some View {
        content
            .cyHaptic(.success, trigger: state, where: Self.acknowledged)
            .cyHaptic(.warning, trigger: state, where: Self.failed)
    }
    private static func acknowledged(_ old: TeamCoordinator.WriteState, _ new: TeamCoordinator.WriteState) -> Bool {
        old != new && new == .acknowledged
    }
    private static func failed(_ old: TeamCoordinator.WriteState, _ new: TeamCoordinator.WriteState) -> Bool {
        old != new && (new == .rejected || new == .notSent || new == .blocked)
    }
}

/// ADA Track ③: expandable invite card (`ashdesignin` reference) that springs open on `CYMotion.morph` to show
/// the gathering point / invite code, teammate avatars (`CYAvatarGroup`), live capacity (`.cyNumericRoll`), and
/// in-place copy morph (`复制` → `✓ 已复制` via `.cyIconSwap` + `.cyTextSwap` + `.success` haptic).
@MainActor struct TeamExpandableInviteCard: View {
    let detail: TeamDetail
    let inviteCode: String

    @State private var inviteExpanded = false
    @State private var copied = false
    @State private var copyTick = 0
    @State private var liftedMemberID: Int?
    @State private var showShareCard = false
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.locale) private var locale

    private var copy: CoreLoopCopy { CoreLoopCopy(locale: locale) }
    private var joinedCount: Int { detail.team.joinedCount ?? detail.members.count }
    private var maxCount: Int { max(joinedCount, detail.team.maxMembers ?? max(1, detail.members.count)) }
    private var meetingTitle: String {
        let trimmed = detail.team.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? copy.t("队伍集合点", "Team gathering") : trimmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: inviteExpanded ? CYDS.Space.x3 : 0) {
            compactHeader
            if inviteExpanded {
                expandedBody
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
            }
        }
        .padding(.vertical, CYDS.Space.x2)
        .animation(CYMotion.token(.morph, reduceMotion: reduceMotion), value: inviteExpanded)
        .cyFeedback(.success, trigger: copyTick)
        .cySheet(isPresented: $showShareCard) {
            PlayerShareCardSheet(
                content: Self.shareCard(title: meetingTitle, code: inviteCode, locale: locale),
                titleKey: "playerShare.teamEyebrow",
                saveKey: "playerShare.session.save",
                backKey: "action.done",
                showsCopy: true
            )
            .cySheet()
        }
        .task(id: copyTick) {
            guard copyTick > 0 else { return }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            CYMotion.animate(.snappy, reduceMotion: reduceMotion) { copied = false }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("team.inviteCard")
    }

    private var compactHeader: some View {
        Button(action: toggleExpand) {
            HStack(spacing: CYDS.Space.x3) {
                headerIcon
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text(verbatim: copy.t("邀请队友集合", "Invite friends"))
                        .cyText(.cardTitle)
                        .foregroundStyle(CYDS.Tone.text)
                    capacityLabel
                }
                Spacer(minLength: 0)
                if !inviteExpanded && !detail.members.isEmpty {
                    compactAvatars
                }
                Image(systemName: "chevron.down")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text2)
                    .rotationEffect(.degrees(inviteExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityIdentifier("team.inviteCard.toggle")
    }

    private var headerIcon: some View {
        Image(systemName: "person.badge.plus")
            .cyText(.cardTitle)
            .foregroundStyle(CYDS.Tone.text)
            .frame(width: 36, height: 36)
            .background(CYDS.Tone.raised, in: Circle())
            .accessibilityHidden(true)
    }

    private var capacityLabel: some View {
        HStack(spacing: CYDS.Space.x1) {
            Text(verbatim: "\(joinedCount)")
                .cyText(.meta)
                .cyNumericRoll(Double(joinedCount))
            Text(verbatim: "/ \(maxCount)")
                .cyText(.meta)
                .monospacedDigit()
            if let expiry = detail.team.expireTime, !expiry.isEmpty {
                Text(verbatim: "· \(expiry)")
                    .cyText(.meta)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(CYDS.Tone.text2)
    }

    private var compactAvatars: some View {
        let preview = Array(detail.members.prefix(3))
        return CYAvatarGroup(items: preview, size: CYAvatarSize.xs.rawValue, overlap: 8) { member in
            CYAvatarView(url: Self.avatarURL(member), name: member.name, size: .xs, showAccentRing: member.isCaptain)
                .overlay(Circle().strokeBorder(CYDS.Tone.card, lineWidth: 1.5))
        }
        .accessibilityHidden(true)
    }

    private var expandedBody: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            gatheringBox
            if !detail.members.isEmpty {
                expandedAvatars
            }
            inviteActions
        }
    }

    private var gatheringBox: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "mappin.and.ellipse")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text(verbatim: meetingTitle)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            HStack(spacing: CYDS.Space.x2) {
                Text(verbatim: copy.t("邀请码", "Invite code"))
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Text(verbatim: inviteCode)
                    .cyText(.cardTitle)
                    .monospaced()
                    .foregroundStyle(CYDS.Tone.text)
                    .textSelection(.enabled)
                Spacer(minLength: 0)
            }
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }

    private var expandedAvatars: some View {
        let shown = Array(detail.members.prefix(6))
        return HStack(spacing: CYDS.Space.x3) {
            CYAvatarGroup(items: shown, lifted: liftedMemberID, size: CYAvatarSize.sm.rawValue, overlap: 10) { member in
                Button {
                    CYHaptic.select()
                    liftedMemberID = liftedMemberID == member.id ? nil : member.id
                } label: {
                    CYAvatarView(url: Self.avatarURL(member), name: member.name, size: .sm, showAccentRing: member.isCaptain)
                        .overlay(Circle().strokeBorder(CYDS.Tone.card, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: member.name))
            }
            Spacer(minLength: 0)
            if let lifted = shown.first(where: { $0.id == liftedMemberID }), !lifted.name.isEmpty {
                Text(verbatim: lifted.name)
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .cyTextSwap(value: lifted.id)
                    .lineLimit(1)
            }
        }
    }

    private var inviteActions: some View {
        HStack(spacing: CYDS.Space.x2) {
            Button(action: copyCode) {
                Label {
                    Text(verbatim: copied ? copy.t("已复制", "Copied") : copy.t("复制", "Copy"))
                        .cyTextSwap(value: copied)
                } icon: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .cyIconSwap(value: copied)
                        .cySuccessBounce(trigger: copyTick)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("team.inviteCard.copy")

            Button { showShareCard = true } label: {
                Label {
                    Text(verbatim: copy.t("分享", "Share"))
                } icon: {
                    Image(systemName: "square.and.arrow.up")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.secondary))
            .accessibilityIdentifier("team.inviteCard.share")
        }
    }

    /// MP `pages/team/detail/index.wxml` `cy-share-card` kind `invite`. The QR is the team join URL.
    private static func shareCard(title: String, code: String, locale: Locale) -> CYShareCardContent {
        var components = URLComponents(string: PublicContentShareLink.httpsOrigin)
        components?.path = "/pages/team/join/index"
        components?.queryItems = [URLQueryItem(name: "code", value: code)]
        let reviewed = PublicContentShareLink.teamInvite(code: code)
        let scan = (reviewed ?? components?.url).flatMap { PlayerShareScanLink.accepts($0) ? $0 : nil }
        return CYShareCardContent(
            kind: .activity,
            eyebrow: appLocalized("playerShare.teamEyebrow", locale: locale),
            title: title,
            subtitle: code,
            showsPlace: false,
            artSeed: "team-\(code)",
            artSymbol: "person.3",
            brand: appLocalized("share.card.brand", locale: locale),
            mpRouteArt: true,
            scanURL: scan
        )
    }

    private func toggleExpand() {
        CYHaptic.select()
        CYMotion.animate(.morph, reduceMotion: reduceMotion) {
            inviteExpanded.toggle()
        }
    }

    private func copyCode() {
        LocalPasteboard.copy(inviteCode)
        CYMotion.animate(.snappy, reduceMotion: reduceMotion) {
            copied = true
        }
        copyTick += 1
    }

    private static func avatarURL(_ member: TeamMember) -> URL? {
        guard let raw = member.memberAvatar?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }
}
