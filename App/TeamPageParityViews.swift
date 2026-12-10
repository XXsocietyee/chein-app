import SwiftUI

/// Mini-program `pages/team/detail` / `pages/team/join` header, state shell and notes.
/// Presentation only; every action still goes through `TeamScreenModel` and the review sheet.
struct TeamPageHeader: View {
    let detail: TeamDetail
    let kind: TeamPageKind
    var confirmedJoinMode: TeamJoinMode? = nil
    /// MP team/detail `teamTitleOf`: an unnamed team is called after its captain (「X的队伍」), then the generic name.
    /// MP team/join shows `team.title || '一起出发的玩家队伍'` only.
    private var captainName: String? {
        guard kind == .detail else { return nil }
        let name = detail.members.first(where: { $0.isCaptain })?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? nil : name
    }
    @ViewBuilder private var teamTitle: some View {
        let title = detail.team.title.trimmingCharacters(in: .whitespacesAndNewlines)
        Group {
            if !title.isEmpty { Text(verbatim: title) }
            else if let captainName { Text("mpr3.team.captainTeam \(captainName)") }
            else { Text("team.untitled") }
        }
        .font(.title2.bold()).accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if kind == .invitation {
                // MP join `.tj-head`: the title alone; seats, facts and the deadline follow in the `.tj-card` section.
                teamTitle
            } else {
                // Mini `.team-status(.live)`: a live symbol while recruiting, plain status otherwise.
                let live = TeamPagePresentation.statusIsLive(detail.team.status)
                Label {
                    Text(LocalizedStringKey(detail.team.status.key))
                } icon: {
                    Image(systemName: live ? "dot.radiowaves.left.and.right" : "circle.fill")
                        .imageScale(live ? .medium : .small)
                        .foregroundStyle(live ? CYColor.successText : Color.secondary)
                }
                .font(.subheadline)
                .accessibilityIdentifier("teamPage.status")
                teamTitle
                // MP detail wxml:26 `.team-sub`: 公开招募 / 仅邀请, hidden for the captain of a recruiting team
                // (the 公开招募 switch below says it instead).
                if !(detail.leader == true && detail.team.status == .recruiting) {
                    Text(LocalizedStringKey(TeamPagePresentation.modeKey(confirmedJoinMode ?? detail.team.joinMode)))
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("teamPage.subtitle")
                }
                // Mini `.team-meta`: two equal columns, value over caption key (members / session start).
                TeamPageFacts(detail: detail, kind: .detail).padding(.top, 4)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// MP `.team-meta` (detail: 当前成员 / 场次开始) and `.tj-facts` (join: 当前成员 / 加入方式), value over caption.
/// Side by side; stacked at accessibility text sizes so long English never truncates.
struct TeamPageFacts: View {
    let detail: TeamDetail
    let kind: TeamPageKind
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    private var chinese: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        let metaLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
        metaLayout {
            // MP member-count.wxs (detail wxml:32, join wxml:45): the 当前成员 cell only when a count is known;
            // `memberCountText` is nil when neither the joined count nor the capacity was sent.
            if let count = TeamPagePresentation.memberCountText(detail.team) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: count)
                        .font(.headline).monospacedDigit()
                        .contentTransition(.numericText())
                    Text("team.members.count").font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
            }
            VStack(alignment: .leading, spacing: 2) {
                Group {
                    // MP join wxml:46 `team.joinMode == 2 ? '公开招募' : '仅邀请'`.
                    if kind == .invitation { Text(LocalizedStringKey(TeamPagePresentation.modeKey(detail.team.joinMode))) }
                    else if let start = TeamPagePresentation.startText(detail.team.expireTime, chinese: chinese) { Text(verbatim: start) }
                    else { Text("team.page.startPending") }
                }.font(.headline)
                Text(kind == .invitation ? "team.mode.title" : "team.sessionStart").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                .accessibilityIdentifier(kind == .invitation ? "teamJoin.facts" : "teamPage.meta")
        }
    }
}

struct TeamPageStateView: View {
    let state: TeamPageState
    var signIn: (() -> Void)?
    var reload: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ContentUnavailableView {
            Label {
                Self.text(state.titleKey).accessibilityIdentifier("teamPage.state.title")
            } icon: {
                Image(systemName: state.kind == .signIn ? "person.crop.circle.badge.questionmark" : "exclamationmark.triangle")
            }
        } description: {
            if !state.detailKey.isEmpty { Self.text(state.detailKey) }
        } actions: { CYStateActions {
            if let actionKey = state.actionKey, let handler {
                Button(action: handler) { Text(LocalizedStringKey(actionKey)) }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("teamPage.state.action")
            }
        } }
    }
    /// G1-team-journey keys (`g1tj.`) live in their own table.
    private static func text(_ key: String) -> Text {
        if key.hasPrefix("g8jj.") { return G8JJ.text(LocalizedStringKey(key)) }
        return key.hasPrefix("g1tj.") ? G1TJ.text(LocalizedStringKey(key)) : Text(LocalizedStringKey(key))
    }
    private var handler: (() -> Void)? {
        switch state.action {
        case .goBack: return { dismiss() }
        case .signIn: return signIn
        case .reload: return reload
        case .none: return nil
        }
    }
}

struct TeamStaleBanner: View {
    let title: String
    let detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(LocalizedStringKey(title), systemImage: "arrow.clockwise.circle").font(.subheadline.weight(.semibold)).foregroundStyle(CYColor.warningText)
            Text(LocalizedStringKey(detail)).font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine).accessibilityIdentifier("teamPage.stale")
    }
}

/// The source join page's disabled CTA for a full or ended team.
struct TeamClosedInvitationButton: View {
    let cta: TeamInvitationCTA
    var body: some View {
        Button {} label: { Text(LocalizedStringKey(cta.key)).frame(maxWidth: .infinity) }
            .buttonStyle(.cy(.secondary))
            .disabled(true).accessibilityIdentifier("teamPage.closedInvitation")
    }
}

/// Source join page `cy-inline-error` title is the join error alone (server sentence, else 暂时无法加入该队伍).
struct TeamJoinRetryNotice: View {
    /// U06-01: the `/join` errorCode copy (INVITE_EXPIRED, TEAM_FULL, TICKET_REQUIRED…) when the server sent one.
    var reasonKey: String? = nil
    @Environment(\.locale) private var locale
    var body: some View {
        Text(verbatim: sentence)
            .font(.subheadline)
            .foregroundStyle(CYColor.dangerText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("teamPage.joinFailed")
    }

    /// MP join/index.js:63 `outcome.message || '暂时无法加入该队伍'`. A known code uses its catalog sentence.
    private var sentence: String {
        if let reasonKey {
            return appLocalized(String.LocalizationValue(stringLiteral: reasonKey), locale: locale)
        }
        return locale.pick("暂时无法加入该队伍", "You can't join this team right now")
    }
}
