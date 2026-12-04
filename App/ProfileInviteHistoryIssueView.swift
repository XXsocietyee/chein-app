import SwiftUI

/// Source 邀请记录 failure states. Server messages stay with the generic social issue view;
/// this view only chooses the page's own title and hint and offers retry for ordinary failures.
struct ProfileInviteHistoryIssueView: View {
    let error: Error
    var retry: (() -> Void)? = nil
    @Environment(\.inviteHistoryIssueFullPage) private var fullPage
    @Environment(\.inviteHistorySignIn) private var signIn
    var body: some View {
        let kind = ProfileInviteHistoryIssueKind(error)
        if fullPage { page(kind) } else { inline(kind) }
    }
    /// FIN-20-4: MP cy-error fill size lg while no row is loaded: 登录 for signed-out, 重试 for ordinary failures.
    private func page(_ kind: ProfileInviteHistoryIssueKind) -> some View {
        let action: (() -> Void)? = kind == .signIn ? signIn : (kind.canRetry ? retry : nil)
        return VStack(spacing: CYDS.Space.x4) {
            Image(systemName: kind == .signIn ? "person.crop.circle.badge.exclamationmark" : "exclamationmark.triangle")
                .cyText(.pageTitle)
                .foregroundStyle(kind == .signIn ? CYDS.Tone.text2 : CYDS.Tone.warning)
                .accessibilityHidden(true)
            VStack(spacing: CYDS.Space.x2) {
                Text(LocalizedStringKey(kind.titleKey))
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                if let detail = kind.detailKey {
                    Text(LocalizedStringKey(detail))
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text2)
                        .multilineTextAlignment(.center)
                }
            }
            if let action {
                CYStateActions {
                    Button(action: action) {
                        Text(LocalizedStringKey(kind == .signIn ? "auth.signIn" : "action.retry"))
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("profile.inviteHistory.issue.action")
                }
                .padding(.top, CYDS.Space.x2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CYDS.Space.x6)
        .padding(.vertical, CYDS.Space.x8)
        .background(CYDS.Tone.bg)
        .listRowBackground(CYDS.Tone.bg)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profile.inviteHistory.issue")
    }
    private func inline(_ kind: ProfileInviteHistoryIssueKind) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                Image(systemName: "exclamationmark.circle")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.warning)
                    .accessibilityHidden(true)
                Text(LocalizedStringKey(kind.titleKey))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let detail = kind.detailKey {
                Text(LocalizedStringKey(detail))
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if kind.canRetry, let retry {
                Button(action: retry) { Text("action.retry") }
                    .buttonStyle(.cy(.secondary))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .listRowBackground(CYDS.Tone.bg)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profile.inviteHistory.issue")
    }
}

private struct InviteHistoryIssueFullPageKey: EnvironmentKey { static let defaultValue = false }
private struct InviteHistorySignInKey: EnvironmentKey { static let defaultValue: (() -> Void)? = nil }
extension EnvironmentValues {
    var inviteHistoryIssueFullPage: Bool {
        get { self[InviteHistoryIssueFullPageKey.self] }
        set { self[InviteHistoryIssueFullPageKey.self] = newValue }
    }
    var inviteHistorySignIn: (() -> Void)? {
        get { self[InviteHistorySignInKey.self] }
        set { self[InviteHistorySignInKey.self] = newValue }
    }
}

/// R7-MEM-20-1: MP `ir-earn`: +N 积分, nickname · 首购奖励已到账, time. Static (no scan animation).
struct ProfileInviteLatestEarnCard: View {
    let member: SocialInvitedMember
    let reward: SocialInviteReward
    @Environment(\.locale) private var locale
    var body: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            CYAvatarView(url: member.avatar.flatMap { URL(string: $0) }, name: member.nickname ?? "—", size: .lg)
            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text("u9cde.invite.points \(NSDecimalNumber(decimal: reward.points).stringValue)")
                    .cyText(.cardTitle, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.accent)
                HStack(spacing: 0) {
                    if let nickname = member.nickname, !nickname.isEmpty { Text(verbatim: nickname + " · ") }
                    Text("social.invites.earned")
                }
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: CYDS.Space.x2)
            if let time = reward.createdAt, !time.isEmpty {
                Text(verbatim: WalletPointsShortTime.text(time, locale: locale))
                    .cyText(.meta, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .listRowBackground(CYDS.Tone.bg)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.inviteHistory.latestEarn")
    }
}

/// Source empty state: 还没有人接受你的邀请 with its hint.
struct ProfileInviteHistoryEmptyView: View {
    var body: some View {
        VStack(spacing: CYDS.Space.x4) {
            CYEmptyIllustration(kind: .generic, size: 96)
            VStack(spacing: CYDS.Space.x2) {
                Text("profile.inviteHistory.empty")
                    .cyText(.sectionTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.center)
                Text("profile.inviteHistory.emptyHint")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CYDS.Space.x6)
        .padding(.vertical, CYDS.Space.x8)
        .background(CYDS.Tone.bg)
        .listRowBackground(CYDS.Tone.bg)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.inviteHistory.empty")
    }
}

/// Source summary 累计邀请 {total} 人; absent until the server reports a total.
struct ProfileInviteHistorySummaryLine: View {
    let total: Int?
    var body: some View {
        if let total {
            Text("profile.inviteHistoryP2.summary \(total)")
                .cyText(.cardTitle, monospacedDigit: true)
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .listRowBackground(CYDS.Tone.bg)
                .listRowSeparator(.hidden)
                .accessibilityIdentifier("profile.inviteHistory.summary")
        }
    }
}
