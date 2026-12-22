import SwiftUI
import CheinAssets
import CheinDesign
import CheinRoute

/// Team page phase 1 (brief §4): the viewer's team on this route, collapsed by default and opened in place.
/// Collapsed: name, status (招募中 2/4), time, chevron; no faces (/api/team/my has none and the page sends no extra read).
/// Expanded: the first open reads /api/team/info for 已加入 and the member rows, then 查看队伍. No team, no card.
struct L17TopicTeamCard: View {
    let topicID: Int
    let openTeam: (Int) -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var team: L17TopicTeam?
    @State private var open = false
    @State private var members: CheinLoad<[L17TopicTeamMember]>?
    /// Bumped when the page comes back (from the team page) or a team was left / disbanded, so the card reads again.
    @State private var round = 0
    @State private var appeared = false

    /// Posted by the app once the server acknowledged leaving or disbanding a team (`.cheinTeamLeft`).
    static let teamLeft = Notification.Name("chein.team.left")

    var body: some View {
        // A zero-height anchor keeps the read alive while there is no card (an empty Group never appears).
        ZStack(alignment: .top) {
            Color.clear.frame(height: 0).accessibilityHidden(true)
            if let team { card(team).padding(.bottom, 30) }
        }
        .task(id: "\(topicID)|\(round)") {
            let next = await L17Live.provider?.l17MyTopicTeam(topicID: topicID)
            if next?.id != team?.id { members = nil; open = false }
            team = next
        }
        .onAppear {
            // Back from the team page: the team may have changed (the mini program kept a left team's card).
            if appeared { round += 1 }
            appeared = true
        }
        .onReceive(NotificationCenter.default.publisher(for: Self.teamLeft)) { _ in
            team = nil; members = nil; open = false
            round += 1
        }
    }

    private func statusText(_ team: L17TopicTeam) -> String {
        let count = team.maxMembers.map { " \(team.joined ?? 0)/\($0)" } ?? ""
        switch team.status {
        case .recruiting: return L17Copy("招募中", "Recruiting").text(lang) + count
        case .full: return L17Copy("已满员", "Full").text(lang) + count
        case .inProgress: return L17Copy("进行中", "In progress").text(lang)
        }
    }

    @ViewBuilder private func card(_ team: L17TopicTeam) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(team.title)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            Text(statusText(team))
                                .foregroundStyle(team.status == .inProgress ? CheinPaper.accent : CheinPaper.green)
                            if let time = team.timeText { Text(time).foregroundStyle(CheinPaper.ink3) }
                        }
                        .font(.chein(.footnote, weight: .medium))
                        .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .rotationEffect(.degrees(open ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .padding(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(Text(open ? L17Copy("已展开", "Expanded").text(lang) : L17Copy("已收起", "Collapsed").text(lang)))
            .accessibilityIdentifier("l17.topic.teamCard")
            if open { expanded(team) }
        }
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }

    @ViewBuilder private func expanded(_ team: L17TopicTeam) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            switch members ?? .loading {
            case .loading:
                ProgressView().tint(CheinPaper.ink).frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            case .failed, .empty:
                HStack {
                    Text(L17Copy("队员名单没读到", "Member list unavailable").text(lang))
                        .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink3)
                    Spacer(minLength: 0)
                    Button(L17Copy("重试", "Retry").text(lang)) { Task { await loadMembers(team) } }
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.accent)
                        .frame(minHeight: CheinHit.minimum)
                }
            case .loaded(let rows):
                if let max = team.maxMembers {
                    Text(L17Copy("已加入 \(rows.count)/\(max)", "\(rows.count)/\(max) joined").text(lang))
                        .font(.chein(.footnote)).foregroundStyle(CheinPaper.ink2)
                        .padding(.bottom, 4)
                }
                ForEach(rows) { member in
                    memberRow(member)
                    if member.id != rows.last?.id { Rectangle().fill(CheinPaper.line).frame(height: 0.5) }
                }
            }
            Button { openTeam(team.id) } label: {
                Text(L17Copy("查看队伍", "View team").text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    .background(CheinPaper.ink.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 12)
            .accessibilityIdentifier("l17.topic.teamCard.open")
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .transition(.opacity)
    }

    private func memberRow(_ member: L17TopicTeamMember) -> some View {
        HStack(spacing: 12) {
            Group {
                if let url = member.avatar {
                    CheinAsyncImage(url: url) { phase in
                        if case .success(let image) = phase { image.resizable().scaledToFill() } else { initial(member) }
                    }
                } else {
                    initial(member)
                }
            }
            .frame(width: 32, height: 32)
            .clipShape(Circle())
            .accessibilityHidden(true)
            Text(member.name.isEmpty ? L17Copy("城瘾玩家", "Chein player").text(lang) : member.name)
                .font(.chein(.body)).foregroundStyle(CheinPaper.ink).lineLimit(1)
            if member.captain {
                Text(L17Copy("队长", "Captain").text(lang))
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(CheinPaper.ink.opacity(0.08), in: Capsule())
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private func initial(_ member: L17TopicTeamMember) -> some View {
        Text(String(member.name.prefix(1)))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinPaper.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinPaper.ink.opacity(0.12))
    }

    private func toggle() {
        guard let team else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.42)) { open.toggle() }
        if open, members == nil { Task { await loadMembers(team) } }
    }

    private func loadMembers(_ team: L17TopicTeam) async {
        members = .loading
        members = await L17Live.provider?.l17TopicTeamMembers(teamID: team.id) ?? .failed(message: "")
    }
}
