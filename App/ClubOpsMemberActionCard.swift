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
    @Environment(\.locale) private var locale
    /// pp2 (MP governance wxml:133-157): 选择成员 and 选择期限 open bottom sheets, not pushed lists.
    @State private var memberSheet = false
    @State private var durationSheet = false
    @State private var roster: ClubOpsGovernanceMembers?
    @State private var canBan = false
    @State private var failed = false
    /// Ban target only. A transfer pick never writes this.
    @State private var banMemberID: Int?
    /// Live `selectedDurationDays` / `selectedDurationLabel`: 30 天 on load. Only 7, 30, and 90 are choices.
    @State private var days = String(ClubGovernanceFormDraft.defaultBanDays)
    private var banMember: ClubOpsGovernanceMember? { roster?.members.first { $0.id == banMemberID } }
    /// A term outside 7/30/90 is not sent. The row and the request stay on 30.
    private var banDays: Int {
        guard let value = Int(days), ClubGovernanceFormDraft.banDayChoices.contains(value) else {
            return ClubGovernanceFormDraft.defaultBanDays
        }
        return value
    }
    var body: some View {
        Group {
            if let roster, !roster.members.isEmpty {
                // MP wxml:92 wx:if members.length — the card is hidden when there is nobody to act on.
                Section {
                    pickRow(Text("club.rolePicker.member"),
                            value: banMember.map { ClubOpsGovernanceCopy.member($0.nickname, id: $0.id) } ?? Text("club.rolePicker.unselected")) {
                        memberSheet = true
                    }
                    .accessibilityIdentifier("clubOpsGov.card.member")
                    .cyLayeredSheet(isPresented: $memberSheet) {
                        CYPickerSheet(title: "club.rolePicker.member", options: memberOptions, selection: $banMemberID,
                                      onClose: { memberSheet = false })
                    }
                    if canBan {
                        pickRow(ClubOpsGovernanceCopy.text("clubOpsGov.duration"),
                                value: Text("clubOpsGov.days \(banDays)", tableName: "ClubOpsGovernance")) {
                            durationSheet = true
                        }
                        .accessibilityIdentifier("clubOpsGov.card.duration")
                        .cyLayeredSheet(isPresented: $durationSheet) {
                            CYPickerSheet(title: "club.pp2.governance.duration", options: durationOptions,
                                          selection: Binding<String?>(get: { String(banDays) }, set: { picked in if let picked { days = picked } }),
                                          onClose: { durationSheet = false })
                        }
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
    /// MP governance `row` + `row-pick` + slide-arrow: title left, the current pick (or 未选择) right.
    private func pickRow(_ title: Text, value: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CYSpacing.sm) {
                title.foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: CYSpacing.sm)
                value.foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CYSpacing.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    /// MP `pickMember`: a member list; a blank nickname reads 成员 #id as on the card.
    private var memberOptions: [(id: Int, title: String, detail: String?)] {
        (roster?.members ?? []).map { (member: ClubOpsGovernanceMember) -> (id: Int, title: String, detail: String?) in
            let title = member.nickname
                ?? String(localized: LocalizedStringResource("clubOpsGov.memberNumber \(member.id.description)", table: "ClubOpsGovernance", locale: locale))
            return (id: member.id, title: title, detail: nil)
        }
    }
    /// MP `durationOptions`: 7 / 30 / 90 天 only.
    private var durationOptions: [(id: String, title: String, detail: String?)] {
        ClubGovernanceFormDraft.banDayChoices.map { (value: Int) -> (id: String, title: String, detail: String?) in
            (id: String(value),
             title: String(localized: LocalizedStringResource("clubOpsGov.days \(value)", table: "ClubOpsGovernance", locale: locale)),
             detail: nil)
        }
    }
    /// 填写原因并封禁 stays quiet until a ban member is chosen. 30 天 is already selected, so the
    /// action does not wait for another term. The ban control itself stays disabled while a write is in flight.
    @ViewBuilder private var banAction: some View {
        if let banMember {
            ban(banMember, banDays)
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
        .socialLiquidCanvas()
        .navigationTitle(Text("club.rolePicker.member"))
        .navigationBarTitleDisplayMode(.inline)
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
