import SwiftUI

/// Manage mode of pages/club/governance (de13d8e3 wxml:92-121): one card, 对成员执行.
/// 选择成员 and 选择期限 belong to the ban. 转让主理人 opens its own member list and does not
/// change the ban pick. Ban and transfer still open the reviewed command form.
/// A failed members read keeps the old 成员 link so the actions stay reachable.
@MainActor struct ClubOpsMemberActionCard: View {
    let clubID: Int?
    let identity: ClubReadIdentity?
    let access: any ClubGovernanceAccess
    /// Reports the loaded member count (nil while loading or after a failed read) so the page can show MP 暂无可治理成员.
    var onLoaded: ((Int?) -> Void)? = nil
    let ban: (ClubOpsGovernanceMember, Int) -> AnyView
    let transfer: (ClubOpsGovernanceMember) -> AnyView
    let fallback: AnyView
    @Environment(\.clubFocusMemberID) private var focusMemberID
    @State private var roster: ClubOpsGovernanceMembers?
    @State private var canBan = false
    @State private var failed = false
    /// Ban target only. A transfer pick never writes this.
    @State private var banMemberID: Int?
    /// Nil until the owner picks 7, 30, or 90. The row reads 未选择 until then.
    @State private var durationDays: Int?
    private var banMember: ClubOpsGovernanceMember? { roster?.members.first { $0.id == banMemberID } }
    var body: some View {
        Group {
            if let roster, !roster.members.isEmpty {
                // MP wxml:92 wx:if members.length — the card is hidden when there is nobody to act on.
                Section {
                    Picker(selection: $banMemberID) {
                        Text("club.rolePicker.unselected").tag(Int?.none)
                        ForEach(roster.members) { member in
                            ClubOpsGovernanceCopy.member(member.nickname, id: member.id).tag(Int?.some(member.id))
                        }
                    } label: { Text("club.rolePicker.member") }
                    .pickerStyle(.navigationLink)
                    .accessibilityIdentifier("clubOpsGov.card.member")
                    if canBan {
                        Picker(selection: $durationDays) {
                            Text("club.rolePicker.unselected").tag(Int?.none)
                            ForEach(ClubGovernanceFormDraft.banDayChoices, id: \.self) { value in
                                Text("clubOpsGov.days \(value)", tableName: "ClubOpsGovernance").tag(Optional(value))
                            }
                        } label: { ClubOpsGovernanceCopy.text("clubOpsGov.duration") }
                        .pickerStyle(.navigationLink)
                        .accessibilityIdentifier("clubOpsGov.card.duration")
                        LabeledContent {
                            banAction
                        } label: { Text("clubOpsGov.card.banReason") }
                        .accessibilityIdentifier("clubOpsGov.card.ban")
                    }
                    if roster.viewerIsOwner {
                        NavigationLink {
                            transferList(roster)
                        } label: {
                            HStack(alignment: .center, spacing: CYSpacing.sm) {
                                VStack(alignment: .leading, spacing: CYSpacing.xs) {
                                    Text("club.gov.action.transferOwner")
                                    ClubOpsGovernanceCopy.text("clubOpsGov.transfer.hint")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: CYSpacing.sm)
                                Text("club.rolePicker.member")
                                    .font(.subheadline)
                                    .foregroundStyle(CYColor.warningText)
                            }
                        }
                        .accessibilityIdentifier("clubOpsGov.card.transfer")
                    }
                } header: { ClubOpsGovernanceCopy.text("clubOpsGov.members.title") }
                .accessibilityIdentifier("clubOpsGov.card")
            } else if failed {
                Section { fallback }
            }
        }
        .task(id: TaskKey(clubID: clubID, identity: identity, authorization: access.authorizationGeneration)) { await load() }
    }
    /// 填写原因并封禁 stays quiet until the ban member is chosen. It also stays quiet while the term
    /// still reads 未选择, so the form is never seeded with a day the row does not show.
    @ViewBuilder private var banAction: some View {
        if let banMember, let durationDays {
            ban(banMember, durationDays)
                .opacity(0)
                .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .trailing)
                .overlay(alignment: .trailing) {
                    Text("clubOpsGov.card.banAction")
                        .foregroundStyle(CYColor.dangerText)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .accessibilityLabel(Text("clubOpsGov.card.banAction"))
        } else {
            Text("clubOpsGov.card.banAction")
                .foregroundStyle(.tertiary)
        }
    }
    /// MP transferSelectedOwner: its own member list. Picking someone opens that member's transfer
    /// and leaves the ban member alone. The sheet does not mark the ban pick as 已选.
    private func transferList(_ roster: ClubOpsGovernanceMembers) -> some View {
        List {
            ForEach(roster.members) { member in
                HStack(spacing: CYSpacing.sm) {
                    ClubMPAvatar(url: nil, name: member.nickname ?? "", size: .sm)
                        .accessibilityHidden(true)
                    ClubOpsGovernanceCopy.member(member.nickname, id: member.id)
                    Spacer(minLength: CYSpacing.sm)
                    transfer(member)
                        .accessibilityLabel(Text("club.gov.a11y.transfer \(member.nickname ?? "#\(member.id)")"))
                }
                .accessibilityIdentifier("clubOpsGov.card.transferMember.\(member.id)")
            }
        }
        .navigationTitle(Text("club.rolePicker.member"))
        .accessibilityIdentifier("clubOpsGov.card.transferList")
    }
    private struct TaskKey: Equatable {
        let clubID: Int?
        let identity: ClubReadIdentity?
        let authorization: UUID?
    }
    private func load() async {
        roster = nil; failed = false; onLoaded?(nil)
        guard let clubID, clubID > 0, identity?.isSignedIn == true, identity == access.identity, access.isConfigured else {
            failed = true; return
        }
        let expected = identity, generation = access.authorizationGeneration
        let scope = ClubGovernanceScope(clubID: clubID)
        do {
            let snapshot = try await access.read(.members, scope: scope, options: [:]) {
                guard expected == access.identity, generation == access.authorizationGeneration, !Task.isCancelled else { throw CancellationError() }
            }
            guard snapshot.operation == .members, snapshot.scope == scope else { failed = true; return }
            let members = try ClubOpsGovernanceMembers(snapshot: snapshot)
            roster = members
            onLoaded?(members.members.count)
            canBan = snapshot.permissions?.canGovernMembers == true
            // A `memberId` link preselects the ban member only (MP governance js loadMembers).
            if let focusMemberID, members.members.contains(where: { $0.id == focusMemberID }) { banMemberID = focusMemberID }
        } catch is CancellationError {
            return
        } catch {
            failed = true
        }
    }
}
