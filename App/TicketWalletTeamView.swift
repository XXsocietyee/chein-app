import SwiftUI

/// A fresh owned ticket identifies its content owner; it never establishes team membership.
struct TicketWalletTeamContext: Hashable {
    let registrationID: Int
    let owner: TeamOwnerKey
    init?(ticket: TicketWalletTicket, requestedID: Int) {
        guard requestedID > 0, ticket.id == requestedID, let ownerID = ticket.ownerID, ownerID > 0, let ownerType = ticket.ownerType else { return nil }
        switch ownerType {
        case 1: guard ticket.activityID == nil, ticket.topicID == nil || ticket.topicID == ownerID else { return nil }
        case 2: guard ticket.topicID == nil, ticket.activityID == nil || ticket.activityID == ownerID else { return nil }
        default: return nil
        }
        registrationID = requestedID; owner = TeamOwnerKey(type: ownerType, id: ownerID)
    }
    func includes(_ team: OwnedTeam) -> Bool { team.walletEligible && team.ownerKey == owner }
}
/// 「我的队伍」for one ticket, held by the page: a `.task` on an empty row never runs (the modifier sits on each
/// child and an empty group has none), so the row cannot load itself. The answer belongs to one ticket id; another
/// ticket shows nothing until its own answer arrives. The page reads again each time it appears (and on pull to
/// refresh in the wallet); the shown answer stays while that read runs, and a failed read keeps it.
struct TicketWalletTeamSlot: Equatable {
    /// One finished `teams` read for a ticket. A failed read is no answer (nil).
    enum Answer: Equatable { case team(OwnedTeam), noTeam }
    private(set) var ticketID: Int?
    private(set) var team: OwnedTeam?
    /// The ticket to read a team for, or nil when this ticket can have none (no request is sent).
    static func requestID(ticket: TicketWalletTicket?, requestedID: Int) -> Int? {
        guard let ticket, TicketWalletTeamContext(ticket: ticket, requestedID: requestedID) != nil else { return nil }
        return ticket.id
    }
    func team(for id: Int?) -> OwnedTeam? { id != nil && ticketID == id ? team : nil }
    /// A failed read (nil) keeps the last answer for the same ticket and never shows it for another one.
    mutating func accept(_ answer: Answer?, for id: Int) {
        guard let answer else {
            if ticketID != id { ticketID = nil; team = nil }
            return
        }
        ticketID = id
        if case .team(let found) = answer { team = found } else { team = nil }
    }
    /// One `teams` read: the ticket's newest wallet-eligible team, `.noTeam`, or nil when the read failed
    /// (network, time-out, a refused request: the coordinator holds no current read).
    @MainActor static func read(ticket: TicketWalletTicket, requestedID: Int, makeCoordinator: () -> TeamCoordinator) async -> Answer? {
        guard let context = TicketWalletTeamContext(ticket: ticket, requestedID: requestedID) else { return .noTeam }
        let coordinator = makeCoordinator()
        await coordinator.loadTeams()
        guard coordinator.hasCurrentTeamsRead else { return nil }
        return coordinator.currentTeams.last { context.includes($0) }.map(Answer.team) ?? .noTeam
    }
}

/// Reads 我的队伍 for `requestID` into `slot`. Put it on a view that is always drawn (the page's stack): a `.task` on
/// an empty row never runs. It reads teams only, never a ticket. SwiftUI starts it again each time the page appears
/// and when `refresh` changes; a changed id cancels the old read, and an answer that arrives after the page has gone
/// is dropped.
struct TicketWalletTeamLoad: ViewModifier {
    struct Key: Hashable { let requestID: Int?; let refresh: Int }
    let requestID: Int?
    let ticket: TicketWalletTicket?
    let makeCoordinator: (() -> TeamCoordinator)?
    @Binding var slot: TicketWalletTeamSlot
    /// The wallet bumps this on pull to refresh.
    var refresh = 0
    func body(content: Content) -> some View {
        content.task(id: Key(requestID: requestID, refresh: refresh)) {
            guard let requestID, let makeCoordinator, let ticket, ticket.id == requestID else { return }
            let team = await TicketWalletTeamSlot.read(ticket: ticket, requestedID: requestID, makeCoordinator: makeCoordinator)
            guard !Task.isCancelled else { return }
            slot.accept(team, for: requestID)
        }
    }
}
@MainActor struct TicketWalletTeamEntryState {
    struct Target: Hashable {
        let id = UUID()
        let context: TicketWalletTeamContext
        let owner: TicketWalletReadOwner
    }
    private var visible = false
    private(set) var presentationID = UUID()
    var target: Target?
    mutating func appear() { visible = true; presentationID = UUID() }
    mutating func disappear() { visible = false; presentationID = UUID() }
    mutating func retire() { target = nil; presentationID = UUID() }
    mutating func activate(context: TicketWalletTeamContext, reader: any TicketWalletReading, presentationID: UUID) {
        let owner = TicketWalletReadOwner(reader: reader, id: context.registrationID)
        guard visible, target == nil, self.presentationID == presentationID, owner.canRead else { return }
        target = Target(context: context, owner: owner)
    }
    func matches(_ target: Target, context: TicketWalletTeamContext?, reader: any TicketWalletReading) -> Bool {
        self.target == target && target.context == context && target.owner.canRead
            && target.owner == TicketWalletReadOwner(reader: reader, id: target.context.registrationID)
    }
}
@MainActor struct TicketWalletTeamEntrySection: View {
    let ticket: TicketWalletTicket
    let requestedID: Int
    let reader: any TicketWalletReading
    let makeCoordinator: () -> TeamCoordinator
    @State private var entry = TicketWalletTeamEntryState()
    private var context: TicketWalletTeamContext? { .init(ticket: ticket, requestedID: requestedID) }
    var body: some View {
        Group {
            if let context, reader.isAuthenticated, reader.isConfigured {
                let presentation = entry.presentationID
                Section {
                    Button {
                        entry.activate(context: context, reader: reader, presentationID: presentation)
                    } label: {
                        Label("ticketTeam.open", systemImage: "person.3")
                    }
                    .accessibilityIdentifier("ticketTeam.open")
                } footer: {
                    Text("ticketTeam.lookupHint")
                }
            }
        }
        .onAppear { entry.appear() }
        .onDisappear { entry.disappear() }
        .onChange(of: TicketWalletReadOwner(reader: reader, id: requestedID)) { _, _ in entry.retire() }
        .onChange(of: context) { _, _ in entry.retire() }
        .navigationDestination(item: $entry.target) { target in
            if entry.matches(target, context: context, reader: reader) {
                TicketWalletTeamView(target: target, reader: reader, coordinator: makeCoordinator(), openTeam: makeCoordinator).id(target.id)
            } else { RouteUnavailableState(identifier: "ticketTeam.changed", title: Text("ticketTeam.changed")) }
        }
    }
}

/// Isolated read workflow. Only the already supplied coordinator is used; no factory, grant,
/// service, journal or transport is constructed here, and no TeamAction can be submitted.
@MainActor @Observable final class TicketWalletTeamModel {
    enum Issue: Equatable { case changed, unavailable, failed, membershipChanged }
    let context: TicketWalletTeamContext
    private let reader: any TicketWalletReading
    private let owner: TicketWalletReadOwner
    private let coordinator: TeamCoordinator
    private let teamScope: UUID
    private var generation = UUID()
    @ObservationIgnored private var task: Task<Void, Never>?
    private(set) var presentation: UUID?
    private(set) var rows: [OwnedTeam] = []
    private(set) var detail: TeamDetail?
    private(set) var selectedID: Int?
    private(set) var loaded = false
    private(set) var loading = false
    private(set) var issue: Issue?
    /// Classified read failure for the issue shell (网络没连上 / 当前队伍无法查看 / 无法查看这支队伍). Nil for a local rejection such as duplicate team ids.
    private(set) var failure: TeamReadFailureKind?
    private(set) var refused = false
    /// 401, or a read attempted with no session. Same shell as a 403: 当前队伍无法查看 · 重新加载.
    private(set) var authDenied = false
    init(target: TicketWalletTeamEntryState.Target, reader: any TicketWalletReading, coordinator: TeamCoordinator) {
        context = target.context; owner = target.owner; self.reader = reader; self.coordinator = coordinator
        coordinator.synchronizeSession(); teamScope = coordinator.scope
    }
    /// The session is gone. Live detail still paints 当前队伍无法查看 · 重新加载, not a sign-in title.
    var signedOut: Bool {
        coordinator.synchronizeSession()
        return !coordinator.authenticated
    }
    var ownerIsCurrent: Bool {
        coordinator.synchronizeSession()
        return owner == TicketWalletReadOwner(reader: reader, id: context.registrationID)
            && owner.canRead && coordinator.scope == teamScope && coordinator.authenticated
    }
    @discardableResult func appear() -> UUID? {
        end()
        guard ownerIsCurrent else { issue = .changed; return nil }
        guard coordinator.configured else { issue = .unavailable; return nil }
        let ticket = UUID(); presentation = ticket; return ticket
    }
    func end() {
        task?.cancel(); task = nil; presentation = nil; generation = UUID(); coordinator.leaveScreen()
        rows = []; detail = nil; selectedID = nil; loaded = false; loading = false; issue = nil; failure = nil; refused = false; authDenied = false
    }
    private func active(_ permit: UUID) -> Bool {
        !Task.isCancelled && presentation == permit && ownerIsCurrent && coordinator.configured
    }
    @discardableResult func scheduleList(_ permit: UUID?) -> Task<Void, Never>? {
        guard let permit, active(permit) else { return nil }
        task?.cancel(); coordinator.leaveScreen()
        task = Task { @MainActor [weak self] in
            guard let self else { return }; await self.loadTeams(presentation: permit)
        }
        return task
    }
    func refreshList(_ permit: UUID?) async {
        guard let pending = scheduleList(permit) else { return }
        await withTaskCancellationHandler { await pending.value } onCancel: { pending.cancel() }
    }
    func scheduleDetail(_ team: OwnedTeam, presentation permit: UUID?) {
        guard let permit, active(permit), loaded, rows.contains(team), context.includes(team) else { return }
        task?.cancel(); coordinator.leaveScreen()
        task = Task { @MainActor [weak self] in
            guard let self else { return }; await self.loadDetail(team, presentation: permit)
        }
    }
    func loadTeams(presentation permit: UUID) async {
        guard active(permit) else { return }
        let request = UUID(); generation = request
        rows = []; detail = nil; selectedID = nil; loaded = false; issue = nil; failure = nil; refused = false; authDenied = false; loading = true
        defer { if generation == request { loading = false } }
        await coordinator.loadTeams()
        guard active(permit), generation == request else { return }
        failure = coordinator.readFailure
        refused = coordinator.readRefused
        authDenied = coordinator.messageKey == "team.signIn"
        guard coordinator.messageKey == nil else { issue = .failed; return }
        let matches = coordinator.teams.filter(context.includes)
        guard Set(matches.map(\.id)).count == matches.count else { issue = .failed; return }
        failure = nil; refused = false; authDenied = false
        rows = matches; loaded = true
    }
    func loadDetail(_ team: OwnedTeam, presentation permit: UUID) async {
        guard active(permit), loaded, rows.contains(team), context.includes(team) else { return }
        let request = UUID(); generation = request
        detail = nil; selectedID = team.id; issue = nil; failure = nil; refused = false; authDenied = false; loading = true
        defer { if generation == request { loading = false } }
        await coordinator.loadDetail(.id(team.id), requireMembership: true)
        guard active(permit), generation == request else { return }
        failure = coordinator.readFailure
        refused = coordinator.readRefused
        authDenied = coordinator.messageKey == "team.signIn"
        guard coordinator.messageKey == nil, let value = coordinator.detail else { issue = .failed; return }
        guard value.team.id == team.id, value.joined == true, context.includes(value.team) else {
            issue = .membershipChanged; return
        }
        detail = value
    }
}

@MainActor struct TicketWalletTeamView: View {
    let reader: any TicketWalletReading
    private let target: TicketWalletTeamEntryState.Target
    @State private var model: TicketWalletTeamModel
    @State private var visible = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    /// MP signup `goMyTeam` → pages/team/detail?teamId=. One owner keeps one team (the last my-teams row wins).
    /// This page opens that detail; it does not ask the player to pick a team.
    private let openTeam: (() -> TeamCoordinator)?
    init(target: TicketWalletTeamEntryState.Target, reader: any TicketWalletReading, coordinator: TeamCoordinator,
         openTeam: (() -> TeamCoordinator)? = nil) {
        self.target = target; self.reader = reader; self.openTeam = openTeam
        _model = State(initialValue: TicketWalletTeamModel(target: target, reader: reader, coordinator: coordinator))
    }
    /// Live loadMyTeams overwrites ownerType:ownerId, so the last eligible row is the one goMyTeam opens.
    private var resolvedTeam: OwnedTeam? {
        guard model.loaded, model.issue == nil else { return nil }
        return model.rows.last
    }
    var body: some View {
        let offeredPresentation = model.presentation
        content(offeredPresentation)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .cyLiquidCanvas()
            .navigationTitle(Text("team.detail"))
            .navigationBarTitleDisplayMode(.inline)
            .privacySensitive()
            .themeDomain(.player)
            .onAppear { visible = true; if scenePhase == .active { model.scheduleList(model.appear()) } }
            .onDisappear { visible = false; model.end() }
            .onChange(of: TicketWalletReadOwner(reader: reader, id: target.context.registrationID)) { _, _ in
                model.end()
                if visible, scenePhase == .active { model.scheduleList(model.appear()) }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { model.end() }
                else if phase == .active, visible, model.presentation == nil { model.scheduleList(model.appear()) }
            }
            .onChange(of: model.signedOut) { wasOut, out in
                guard !out, wasOut, visible, scenePhase == .active, model.presentation == nil else { return }
                model.scheduleList(model.appear())
            }
            .task(id: model.rows.map(\.id)) { adoptResolvedTeam() }
            .accessibilityIdentifier("ticketTeam.view")
    }
    @ViewBuilder private func content(_ offeredPresentation: UUID?) -> some View {
        if model.signedOut {
            deniedShell(model.presentation)
        } else if !model.ownerIsCurrent {
            RouteUnavailableState(identifier: "ticketTeam.changed", title: Text("ticketTeam.changed"))
        } else if let issue = model.issue {
            issueState(issue, offeredPresentation: offeredPresentation)
                .refreshable { await reloadList() }
        } else if let detail = model.detail, let openTeam {
            // The live page is the team detail. No chooser and no second 「进入队伍」 step.
            TeamDetailView(lookup: .id(detail.team.id), coordinator: openTeam(), makeCoordinator: openTeam, requiresMembership: true)
                .id(detail.team.id)
        } else if model.loaded && model.rows.isEmpty && model.issue == nil {
            // onLoad with no teamId: 队伍链接不完整, no subtitle, 返回上一页.
            CYEmptyState(systemImage: "exclamationmark.triangle", "team.page.linkIncomplete",
                         actionTitle: "team.page.goBack",
                         actionStyle: .secondary,
                         action: { dismiss() })
                .accessibilityIdentifier("ticketTeam.issue")
        } else if let detail = model.detail {
            readOnlyMembers(detail)
                .refreshable { await reloadList() }
        } else {
            // pages/team/detail first paint: cy-skeleton type=detail, loading-label 正在加载队伍详情.
            CYSkeleton(variant: .detail, label: "team.page.loadingDetail")
                .accessibilityIdentifier("ticketTeam.loading")
                .padding(.horizontal, CYDS.Space.pageX)
                .refreshable { await reloadList() }
        }
    }
    /// 401/403 and a missing session: 当前队伍无法查看, no subtitle, 重新加载.
    @ViewBuilder private func deniedShell(_ permit: UUID?) -> some View {
        CYEmptyState(systemImage: "exclamationmark.triangle", LocalizedStringKey(G1TJ.string("g1tj.team.denied")),
                     actionTitle: "ticketTeam.retry",
                     actionStyle: .secondary,
                     action: { model.scheduleList(permit ?? model.appear()) })
            .accessibilityIdentifier("ticketTeam.signedOut")
    }
    /// Same shells as `pages/team/detail` `cy-state-shell`: 网络没连上, 当前队伍无法查看, 无法查看这支队伍, 队伍暂时不可用.
    @ViewBuilder private func issueState(_ issue: TicketWalletTeamModel.Issue, offeredPresentation: UUID?) -> some View {
        let copy = issueCopy(issue)
        if copy.back {
            CYEmptyState(systemImage: copy.symbol, copy.title,
                         actionTitle: "team.page.goBack",
                         actionStyle: .secondary,
                         action: { dismiss() })
                .accessibilityIdentifier("ticketTeam.issue")
        } else if offeredPresentation != nil {
            CYEmptyState(systemImage: copy.symbol, copy.title, detail: copy.detail,
                         actionTitle: "ticketTeam.retry",
                         actionStyle: .secondary,
                         action: { model.scheduleList(offeredPresentation) })
                .accessibilityIdentifier("ticketTeam.issue")
        } else {
            CYEmptyState(systemImage: copy.symbol, copy.title, detail: copy.detail)
                .accessibilityIdentifier("ticketTeam.issue")
        }
    }
    private func issueCopy(_ issue: TicketWalletTeamModel.Issue) -> (symbol: String, title: LocalizedStringKey, detail: LocalizedStringKey?, back: Bool) {
        switch issue {
        case .changed:
            return ("exclamationmark.triangle", "ticketTeam.changed", nil, false)
        case .unavailable:
            return ("exclamationmark.triangle", "ticketTeam.failedTitle", "ticketTeam.unavailable", false)
        case .membershipChanged:
            return ("exclamationmark.triangle", "ticketTeam.failedTitle", "ticketTeam.membershipChanged", false)
        case .failed:
            if model.refused {
                return ("exclamationmark.triangle", LocalizedStringKey(G8JJ.string("g8jj.team.refused")), nil, true)
            }
            if model.failure == .network {
                return ("wifi.slash", "team.page.offline", "team.page.offline.detail", false)
            }
            if model.failure == .forbidden || model.authDenied {
                return ("exclamationmark.triangle", LocalizedStringKey(G1TJ.string("g1tj.team.denied")), nil, false)
            }
            let detail: LocalizedStringKey = model.failure == .data ? "team.page.teamUnavailable.detail" : "ticketTeam.failed"
            return ("exclamationmark.triangle", "ticketTeam.failedTitle", detail, false)
        }
    }
    /// No team-page factory: the member list only, matching 队伍成员 / 还没有队员. The wallet path uses `TeamDetailView`.
    private func readOnlyMembers(_ detail: TeamDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                Text("team.members.title")
                    .cyText(.meta, weight: .semibold)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityAddTraits(.isHeader)
                CYGroupedCard {
                    VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                        if detail.members.isEmpty {
                            CYEmptyState("team.page.membersEmpty")
                        }
                        Text("team.ticketSeparation")
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.text2)
                        ForEach(detail.members) { member in TeamMemberRow(member: member, remove: nil) }
                    }
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
    }
    private func adoptResolvedTeam() {
        guard let team = resolvedTeam, model.detail == nil, !model.loading else { return }
        model.scheduleDetail(team, presentation: model.presentation)
    }
    private func reloadList() async {
        let current = model.presentation
        guard let current else { return }
        await model.refreshList(current)
        adoptResolvedTeam()
    }
}
