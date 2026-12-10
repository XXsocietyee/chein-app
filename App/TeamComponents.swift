import SwiftUI

@MainActor final class TeamScreenModel: ObservableObject {
    struct RunPermit: Equatable { fileprivate let presentationID: UUID }
    struct InviteCopyPermit: Equatable {
        fileprivate let presentationID: UUID
        fileprivate let scope: UUID
        fileprivate let previewID: UUID
    }
    private var inviteCopyPermit: InviteCopyPermit?
    let coordinator: TeamCoordinator
    @Published private(set) var running = false
    private var presentationID = UUID()
    private var runID: UUID?
    init(_ coordinator: TeamCoordinator) { self.coordinator = coordinator }
    /// Capture synchronously in a button action, before creating its unstructured Task.
    func captureRun() -> RunPermit { .init(presentationID: presentationID) }
    /// Structured view tasks may omit a permit: their cancellation is checked at entry.
    @discardableResult func run(permit: RunPermit? = nil, _ operation: () async -> Void) async -> Bool {
        guard !running, !Task.isCancelled,
              permit == nil || permit?.presentationID == presentationID else { return false }
        let id = UUID(); runID = id; running = true
        defer {
            // A departed operation may finish after the returning screen starts a
            // fresh read. It must not release that read's loading/action guard.
            if runID == id { runID = nil; running = false }
        }
        await operation()
        return runID == id && !Task.isCancelled
    }
    struct RecoveryCommand: Equatable {
        let key: String
        let targetKey: String
        let fields: [String: String]
    }
    private(set) var recoveryCommand: RecoveryCommand?
    /// Original `api/team/command` input for the recovery card. Query, retry, and cancel share this key and these fields.
    func rememberRecovery(_ action: TeamAction) {
        guard let command = Self.recoveryCommand(for: action) else { return }
        recoveryCommand = command
    }
    func prepare(_ action: TeamAction) { coordinator.prepare(action); objectWillChange.send() }
    static func recoveryCommand(for action: TeamAction) -> RecoveryCommand? {
        switch action {
        case .join(let id, let code):
            guard id > 0 else { return nil }
            let invite = code.trimmingCharacters(in: .whitespacesAndNewlines)
            return .init(key: "join-\(id)", targetKey: action.targetKey, fields: ["action": "join", "targetId": String(id), "inviteCode": invite])
        case .leave(let id):
            guard id > 0 else { return nil }
            return .init(key: "quit-\(id)", targetKey: action.targetKey, fields: ["action": "quit", "targetId": String(id)])
        case .remove(let id, let member):
            guard id > 0, member > 0 else { return nil }
            return .init(key: "kick-\(id)-\(member)", targetKey: action.targetKey, fields: ["action": "kick", "targetId": String(id), "memberId": String(member)])
        case .disband(let id):
            guard id > 0 else { return nil }
            return .init(key: "disband-\(id)", targetKey: action.targetKey, fields: ["action": "disband", "targetId": String(id)])
        case .changeJoinMode(let id, let mode):
            guard id > 0, mode != .unknown else { return nil }
            return .init(key: "join-mode-\(id)", targetKey: action.targetKey, fields: ["action": "join-mode", "targetId": String(id), "joinMode": String(mode.rawValue)])
        case .create:
            return nil
        }
    }
    func refuseClosedLease() { coordinator.refuseWhenLeaseClosed(); objectWillChange.send() }
    func cancel() { coordinator.cancelReview(); objectWillChange.send() }
    func leave() {
        // The coordinator retires old results and keeps unresolved write locks.
        // Release only this screen run so re-entry need not await the old transport.
        presentationID = UUID(); runID = nil; inviteCopyPermit = nil
        coordinator.leaveScreen(); running = false; objectWillChange.send()
    }
    func beginInvitePreview() -> InviteCopyPermit {
        coordinator.synchronizeSession()
        let permit = InviteCopyPermit(presentationID: presentationID, scope: coordinator.scope, previewID: UUID())
        inviteCopyPermit = permit
        return permit
    }
    func endInvitePreview(_ permit: InviteCopyPermit?) {
        if inviteCopyPermit == permit { inviteCopyPermit = nil }
    }
    /// Synchronous user-tap boundary. The writer is injected so tests never touch the clipboard.
    func copyInvitationCode(from team: OwnedTeam, code: String, permit: InviteCopyPermit?, write: (String) -> Void) -> Bool {
        coordinator.synchronizeSession()
        objectWillChange.send()
        guard let permit, inviteCopyPermit == permit,
              permit.presentationID == presentationID, permit.scope == coordinator.scope,
              coordinator.authenticated, !actionLocked,
              let current = coordinator.detail?.team,
              current.id == team.id, current.status == .recruiting,
              team.inviteCode == code, current.inviteCode == code,
              TeamLookup.validInvite(code) else { return false }
        write(code)
        return true
    }
    var reviewBinding: Binding<TeamReview?> { Binding(get: { self.coordinator.review }, set: { if $0 == nil { self.cancel() } }) }
    var actionLocked: Bool { running || coordinator.busy || coordinator.pending != nil || coordinator.writeState == .simulated || coordinator.writeState == .acknowledged || coordinator.writeState == .blocked }
}
@MainActor struct TeamNotice: View {
    // Capture value inputs for SwiftUI's child-view diff. The coordinator is not
    // Observable, so retaining only its reference leaves notices stale after writes,
    // invalid links and sign-out even when the parent model publishes a redraw.
    let canSimulate: Bool
    let messageKey: String?
    let hasPending: Bool
    /// Gap #7: the server's REJECTED text (MP shows the receipt message next to the button).
    let serverMessage: String?
    init(coordinator: TeamCoordinator) {
        canSimulate = coordinator.canSimulate
        messageKey = coordinator.messageKey
        hasPending = coordinator.pending != nil
        serverMessage = coordinator.writeState == .rejected ? coordinator.rejectionMessage : nil
    }
    var body: some View {
        // Only real messages (and the example-content marker) earn a box; no standing "unavailable" banner.
        if canSimulate || messageKey != nil || serverMessage != nil {
        VStack(alignment: .leading, spacing: 8) {
            if canSimulate { Label("team.fixtureNotice", systemImage: "testtube.2").accessibilityIdentifier("team.fixtureNotice") }
            if let serverMessage {
                Label(serverMessage, systemImage: "exclamationmark.circle")
                    .accessibilityIdentifier("team.message")
            } else if let key = messageKey {
                Label(LocalizedStringKey(key), systemImage: hasPending ? "exclamationmark.triangle" : "info.circle")
                    .accessibilityIdentifier("team.message")
            }
        }.font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
struct TeamCard: View {
    let team: OwnedTeam
    var confirmedJoinMode: TeamJoinMode? = nil
    var body: some View {
        QuestifyImageEntityCard(imageSource: nil, title: team.title, fallbackTitle: "team.untitled", fallbackSymbol: "person.3", minimumHeight: 220) {
            Label(LocalizedStringKey(team.status.key), systemImage: "person.2")
            if let joined = team.joinedCount, let max = team.maxMembers {
                QuestifyImageEntityMetadata(label: "team.members.count", value: "\(joined) / \(max)", systemImage: "person.2.fill")
            } else { Text("team.members.unknown") }
            Text(LocalizedStringKey((confirmedJoinMode ?? team.joinMode).key))
        }
    }
}
struct TeamMemberRow: View {
    let member: TeamMember
    var remove: (() -> Void)?
    private var memberAvatarURL: URL? {
        guard let raw = member.memberAvatar?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }
    var body: some View {
        // Mini `.team-member`: 32pt avatar, name (600) over role caption, trailing 移出 in danger text.
        HStack(alignment: .center, spacing: 12) {
            // MP team/detail wxml:102: `memberAvatar || /images/d_profile.png` (r9 Team avatars).
            Group {
                if let url = memberAvatarURL {
                    CYAsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: {
                        MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
                    }
                } else {
                    MPAsset.AvatarDefault.dProfile.resizable().scaledToFill()
                }
            }
            .frame(width: 32, height: 32).clipShape(Circle()).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    if member.name.isEmpty { G1TJ.text("g1tj.team.unnamedPlayer") } else { Text(verbatim: member.name).fixedSize(horizontal: false, vertical: true) }
                }
                Text(member.isCaptain ? "team.member.captain" : member.role == 0 ? "team.member.player" : "team.member.unknownRole").font(.subheadline).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
            if let remove { Button("team.remove", role: .destructive, action: remove).foregroundStyle(CYDS.Tone.danger).accessibilityLabel(member.name.isEmpty ? G1TJ.text("g1tj.team.removeUnnamed") : G1TJ.text("g1tj.team.removeMember \(member.name)")).accessibilityIdentifier("team.remove.\(member.id)") }
        }
    }
}
@MainActor struct TeamReviewSheet: View {
    @ObservedObject var model: TeamScreenModel
    let review: TeamReview
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    private var isDestructiveAction: Bool {
        switch review.action {
        case .leave, .remove, .disband: return true
        case .create, .join, .changeJoinMode: return false
        }
    }

    /// MP `utils/danger-actions.js` at de13d8e3: member quit does not list handover or 此操作不可撤销.
    private var leaderLeaving: Bool {
        guard case .leave = review.action else { return false }
        return (review.detail?.viewer?.leader ?? review.detail?.leader) == true
    }

    private var kickName: String {
        guard case .remove(_, let memberID) = review.action,
              let member = review.detail?.members.first(where: { $0.id == memberID }) else {
            return G1TJ.string("g1tj.team.thisMember", locale: locale)
        }
        let name = member.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? G1TJ.string("g1tj.team.thisMember", locale: locale) : name
    }

    /// Catalog lines, then any sentence that has no catalog key (`Locale.pick` at the call site).
    private var consequenceKeys: [String] {
        switch review.action {
        case .disband:
            return ["team.consequence.disband.1", "team.consequence.disband.2", "team.consequence.disband.3"]
        case .leave:
            return ["team.consequence.leave.1"]
        case .remove:
            return ["team.consequence.remove.1", "team.consequence.remove.2", "team.consequence.remove.3"]
        default:
            return []
        }
    }

    private var actionTitle: String {
        switch review.action {
        case .disband: return locale.pick("解散这支队伍？", "Disband this team?")
        case .leave:
            return leaderLeaving
                ? locale.pick("退出并移交队长？", "Leave and hand over the captain role?")
                : locale.pick("退出这支队伍？", "Leave this team?")
        case .remove(_, _):
            return locale.pick("把「\(kickName)」移出队伍？", "Remove “\(kickName)” from the team?")
        default: return appLocalized(String.LocalizationValue(stringLiteral: review.action.key), locale: locale)
        }
    }

    /// Quit, kick and disband use the danger-confirm questions. Other reviews keep the team summary.
    private var showsTeamFacts: Bool {
        switch review.action {
        case .leave, .disband, .remove: return false
        default: return true
        }
    }

    private var confirmLabel: Text {
        if model.coordinator.canSimulate { return Text("team.simulate") }
        switch review.action {
        case .disband: return Text(verbatim: locale.pick("解散队伍", "Disband the team"))
        case .leave: return Text(verbatim: locale.pick("退出队伍", "Leave the team"))
        case .remove: return Text(verbatim: locale.pick("移出队员", "Remove this teammate"))
        default: return Text("team.confirmLive")
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if showsTeamFacts, let detail = review.detail {
                    Section {
                        // MP never shows the team id; the sheet names the team and its seats.
                        if detail.team.title.isEmpty {
                            Text("team.untitled").font(.headline)
                        } else {
                            Text(verbatim: detail.team.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                        }
                        if let joined = detail.team.joinedCount, let max = detail.team.maxMembers {
                            LabeledContent("team.members.count") { Text(verbatim: "\(joined) / \(max)").monospacedDigit() }
                        }
                    }
                }
                // Kick names the player in the title (把「name」移出队伍？); no second name row.
                if case .create(let context, let size, let inviteOnly) = review.action {
                    Section {
                        Text(verbatim: context.title)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        LabeledContent("team.size") { Text(verbatim: "\(size)") }
                        Text(inviteOnly ? "team.mode.invitation" : "team.mode.public")
                            .foregroundStyle(.secondary)
                    }
                }
                if case .changeJoinMode(_, let mode) = review.action {
                    Section {
                        LabeledContent {
                            Text(LocalizedStringKey(review.detail?.team.joinMode.key ?? "team.mode.unknown"))
                        } label: { Text(verbatim: locale.language.languageCode?.identifier == "zh" ? "当前方式" : "Current mode") }
                        LabeledContent {
                            Text(LocalizedStringKey(mode.key))
                        } label: { Text(verbatim: locale.language.languageCode?.identifier == "zh" ? "确认后的方式" : "Requested mode") }
                    } footer: {
                        Text("Only the joining mode changes; membership and registration stay unchanged. An unknown outcome remains locked without automatic retry.")
                    }
                } else if consequenceKeys.isEmpty {
                    Section {
                        Text(LocalizedStringKey(TeamSeatPresentation.consequenceKey(review.action, detail: review.detail)))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Section {
                        if case .leave = review.action {
                            Text(verbatim: locale.pick("退队不会同步退票，你的票仍然有效。", "Leaving doesn't refund your ticket; it stays valid."))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        ForEach(Array(consequenceKeys.enumerated()), id: \.offset) { _, key in
                            Text(LocalizedStringKey(key))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if case .leave = review.action, leaderLeaving {
                            Text(verbatim: locale.pick("队长会移交给最早加入的队员；只剩你一人时队伍直接解散", "The captain role passes to the earliest-joined teammate. If you are the only one left, the team disbands."))
                                .fixedSize(horizontal: false, vertical: true)
                            Text("club.topic.genericOps.irreversible")
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Section {
                    TeamNotice(coordinator: model.coordinator)
                    confirmActionButton
                    if case .disband(let teamID) = review.action {
                        Button {
                            model.prepare(.leave(teamID: teamID))
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("team.leaveInstead")
                                Text("team.leaveInsteadHint")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .disabled(model.running)
                        .accessibilityIdentifier("team.review.leaveInstead")
                    }
                }
            }
            .socialLiquidCanvas()
            .navigationTitle(Text(verbatim: actionTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("team.cancel") { model.cancel(); dismiss() }
                        .disabled(model.running)
                        .accessibilityIdentifier("team.review.cancel")
                }
            }
        }
        .interactiveDismissDisabled(model.running)
        .cyDomainSheet(detents: [.half, .full])
    }

    @ViewBuilder private var confirmActionButton: some View {
        let button = Button {
            let permit = model.captureRun()
            Task {
                guard model.coordinator.review == review else { return }
                model.rememberRecovery(review.action)
                if await model.run(permit: permit, { await model.coordinator.confirm(review) }) { dismiss() }
            }
        } label: {
            confirmLabel
        }
        .disabled(!model.coordinator.canSubmit || model.running)
        .accessibilityIdentifier("team.review.confirm")
        // A Settings-style row action; the destructive ones read in the system red.
        if isDestructiveAction {
            button.foregroundStyle(.red)
        } else {
            button
        }
    }
}
@MainActor struct TeamInvitePreview: View {
    let team: OwnedTeam
    @ObservedObject var model: TeamScreenModel
    @State private var copyMessageKey: String?
    @State private var copyPermit: TeamScreenModel.InviteCopyPermit?
    @State private var copyFeedbackCount = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    var body: some View {
        NavigationStack {
            List {
                Section {
                    // MP openInvite card: `title || '来和我一起组队出发'`, meta 邀请 · 来和我一起组队出发.
                    let title = team.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    (title.isEmpty ? G1TJ.text("g1tj.team.inviteTitle") : Text(verbatim: title))
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    G1TJ.text("g1tj.team.inviteMeta").font(.subheadline).foregroundStyle(.secondary)
                    if let code = team.inviteCode, TeamLookup.validInvite(code) {
                        Text(verbatim: code)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.tint)
                            .monospaced()
                            .textSelection(.enabled)
                            .accessibilityIdentifier("team.invite.code")
                    } else {
                        Text("team.invite.unavailable")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let copyMessageKey {
                        Text(LocalizedStringKey(copyMessageKey))
                            .font(.subheadline)
                            .foregroundStyle(copyMessageKey == "team.invite.copied" ? CYColor.successText : CYColor.dangerText)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("team.invite.copyFeedback")
                    }
                } footer: {
                    Text("team.invite.previewOnly")
                }

                if let code = team.inviteCode, TeamLookup.validInvite(code) {
                    Section {
                        Button("team.invite.copy") { copyInvitationCode(code) }
                            .accessibilityIdentifier("team.invite.copy")
                        ShareLink(item: PublicContentShareLink.teamInvite(code: code)?.absoluteString ?? code,
                                  preview: SharePreview(team.title)) {
                            Label("team.invite.shareCode", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("team.invite.share")
                    }
                }
            }
            .socialLiquidCanvas()
            .navigationTitle(Text("team.invitePreview"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("team.close") { endPreview(); dismiss() }
                        .accessibilityIdentifier("team.invite.close")
                }
            }
        }
        .sensoryFeedback(trigger: copyFeedbackCount, copyFeedback)
        .cyDomainSheet(detents: [.half, .full])
        .onAppear { copyPermit = model.beginInvitePreview() }
        .onChange(of: team) { _, _ in endPreview() }
        .onDisappear { endPreview() }
    }
    private func endPreview() {
        model.endInvitePreview(copyPermit)
        copyPermit = nil
        copyMessageKey = nil
    }
    private func copyInvitationCode(_ code: String) {
        let copied = model.copyInvitationCode(from: team, code: code, permit: copyPermit) { value in
            LocalPasteboard.copy(value)
        }
        copyMessageKey = copied ? "team.invite.copied" : "team.invite.unavailable"
        copyFeedbackCount += 1
    }
}

private extension TeamInvitePreview {
    /// Typed haptic: success when the invite was copied, warning when the copy failed.
    func copyFeedback(_ old: Int, _ new: Int) -> SensoryFeedback? {
        copyMessageKey == "team.invite.copied" ? SensoryFeedback.success : SensoryFeedback.warning
    }
}
