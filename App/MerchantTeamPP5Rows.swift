import SwiftUI

/// pp5 (pages/merchant/team/index.wxml:62-90): the manager's roster rows.
/// - Active member: avatar, nickname, role name on the right and a chevron; tapping opens 调整岗位 / 移除
///   (the MP opens one role panel with 移除 at the bottom; the menu keeps the existing role editor and danger confirm).
/// - Pending invite: "{岗位}邀请" with "{时间} 失效" on the right and a chevron; tapping asks to 撤销邀请.
/// Other rows (history) keep the page's original rendering. Actions are the page's existing editor / confirm.
struct PP5TeamRosterRow: View {
    let row: MerchantBusinessRecord
    let changeRole: () -> Void
    let remove: () -> Void
    let revoke: () -> Void
    @Environment(\.locale) private var locale

    static func handles(_ row: MerchantBusinessRecord) -> Bool {
        isActiveMember(row) || isPendingInvite(row)
    }
    private static func isActiveMember(_ row: MerchantBusinessRecord) -> Bool {
        row.kind == .operatorMember && row.fields.mbText("status") == "ACTIVE"
    }
    private static func isPendingInvite(_ row: MerchantBusinessRecord) -> Bool {
        row.kind == .invite && row.fields.mbText("status") == "PENDING"
    }

    private var roleName: String {
        let code = row.fields.mbText("roleCode") ?? ""
        return appLocalized(String.LocalizationValue("merchant.business.role." + code), locale: locale)
    }
    private var expiresText: String? {
        guard let raw = row.fields.mbText("expiresAt") else { return nil }
        guard let date = try? MerchantAftercareTime.parse(raw) else { return raw }
        return LocaleDisplay.monthDayTime(date, locale: locale)
    }

    var body: some View {
        if Self.isActiveMember(row) {
            Menu {
                Button("merchant.business.changeRole", action: changeRole)
                Divider()
                Button("merchant.business.removeOperator", role: .destructive, action: remove)
            } label: {
                memberLabel
            }
            .accessibilityHint(Text("merchantCoop.team.memberActions"))
            .accessibilityIdentifier("merchant.team.memberActions.\(row.id)")
        } else {
            Button(action: revoke) { inviteLabel }
                .buttonStyle(.plain)
                .accessibilityHint(Text("merchant.business.revokeInvite"))
                .accessibilityIdentifier("merchant.team.revokeInvite.\(row.id)")
        }
    }

    private var memberLabel: some View {
        HStack(spacing: CYSpacing.sm) {
            MerchantCoopMPThumb(urlString: row.fields.mbText("avatar"), fallback: .avatar)
            Text(verbatim: row.title).cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: roleName).cyText(.meta).foregroundStyle(CYColor.textSecondary)
            chevron
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var inviteLabel: some View {
        HStack(spacing: CYSpacing.sm) {
            Text("merchant.team.inviteTitle \(roleName)").cyText(.bodyMedium).foregroundStyle(CYColor.textPrimary)
            Spacer(minLength: CYSpacing.sm)
            if let expiresText {
                Text("merchant.team.inviteExpires \(expiresText)").cyText(.meta).foregroundStyle(CYColor.textSecondary)
                    .multilineTextAlignment(.trailing)
            }
            chevron
        }
        .frame(minHeight: CYSpacing.minTouchTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .cyText(.meta)
            .foregroundStyle(CYColor.textTertiary)
            .accessibilityHidden(true)
    }
}
