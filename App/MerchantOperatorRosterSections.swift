import SwiftUI

/// No reads or retained roster state. The owning page supplies its exact row
/// renderer and existing action guards from the current authorized snapshot.
@MainActor struct MerchantOperatorRosterSections<RowContent: View>: View {
    let roster: MerchantOperatorRoster
    let access: MerchantBusinessAccess
    @Binding var detailsExpanded: Bool
    let rowContent: (MerchantBusinessRecord) -> RowContent

    init(roster: MerchantOperatorRoster, access: MerchantBusinessAccess, detailsExpanded: Binding<Bool>,
         @ViewBuilder rowContent: @escaping (MerchantBusinessRecord) -> RowContent) {
        self.roster = roster; self.access = access; self.rowContent = rowContent
        _detailsExpanded = detailsExpanded
    }

    var body: some View {
        Group {
            if access.canManageOperators {
                // vf 12-11 (team/index.wxml:30-33): the first card is two cy-cells, 门店 · name and 我的岗位 · role, no
                // card title (the role details stay one collapsed row under them).
                Section {
                    if let name = access.name, !name.isEmpty {
                        LabeledContent("merchant.business.field.storeName", value: name)
                    }
                    LabeledContent("vfm2.team.myRole") {
                        Text(LocalizedStringKey("merchant.business.role." + access.role))
                    }
                    DisclosureGroup("merchant.operatorRoster.accessDetails", isExpanded: $detailsExpanded) {
                        LabeledContent("merchant.business.storeID", value: String(access.merchantID))
                        LabeledContent("merchant.business.field.roleCode", value: access.role)
                    }.accessibilityIdentifier("merchant.operatorRoster.accessDetails")
                }
                // vf 12-11 (team/index.wxml:60-72, wxss `.tm-card-head`): the 团队成员 heading and its 「N 人」 count sit
                // inside the card, above the member cells; 还没有员工 when the list is empty.
                Section {
                    cardHeading("merchant.operatorRoster.members") {
                        Text("cy.ds.invite.count \(roster.activeMembers.count)")
                            .accessibilityIdentifier("merchant.operatorRoster.memberCount")
                    }
                    if roster.activeMembers.isEmpty {
                        Text("merchant.operatorRoster.membersEmpty").cyText(.caption).foregroundStyle(CYColor.textTertiary)
                            .accessibilityIdentifier("merchant.operatorRoster.membersEmpty")
                    }
                    ForEach(roster.activeMembers) { row in rowContent(row) }
                }
                // vf 12-11 (team/index.wxml:74-87): the 待接受邀请 card appears only while invitations are pending.
                if !roster.pendingInvites.isEmpty {
                    Section {
                        cardHeading("merchant.operatorRoster.invites") {
                            Text("vfm2.team.inviteCount \(roster.pendingInvites.count)")
                                .accessibilityIdentifier("merchant.operatorRoster.inviteCount")
                        }
                        ForEach(roster.pendingInvites) { row in rowContent(row) }
                    }
                }
                if roster.hasHistory {
                    Section("merchant.operatorRoster.history") {
                        if !roster.previousMembers.isEmpty {
                            DisclosureGroup("merchant.operatorRoster.previousMembers") {
                                ForEach(roster.previousMembers) { row in rowContent(row) }
                            }.frame(minHeight: 44)
                                .accessibilityIdentifier("merchant.operatorRoster.previousMembers")
                        }
                        if !roster.previousInvites.isEmpty {
                            DisclosureGroup("merchant.operatorRoster.previousInvites") {
                                ForEach(roster.previousInvites) { row in rowContent(row) }
                            }.frame(minHeight: 44)
                                .accessibilityIdentifier("merchant.operatorRoster.previousInvites")
                        }
                    }
                }
            } else {
                // Parity team P1: one message per state; the self-role card already says what this role can do.
                MerchantOperatorSelfRoleCard(access: access)
            }
        }
    }

    /// MP `.dc-heading`: 25 rpx 700 title, the muted label-size count on the right, no hairline under it.
    private func cardHeading<Count: View>(_ title: LocalizedStringKey, @ViewBuilder count: () -> Count) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
            Text(title).cyText(.meta, weight: .bold).foregroundStyle(CYColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CYSpacing.sm)
            count()
                .cyText(.meta, monospacedDigit: true)
                .foregroundStyle(CYColor.textTertiary)
        }
        .listRowSeparator(.hidden, edges: .bottom)
    }
}
