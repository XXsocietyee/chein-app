import SwiftUI
import CheinDesign
import CheinRoute

// Native v4 team views (owner review 12-19, `CheinFeature.v4Review1219`). Prototype: proto/pages/clubs-b/team.js
// (`P.teamMatrix`, team-detail ranking and 退队 note, my-teams 本场招募) on origin/proto/integrated-1218.

/// 队长 / 队员 / 我 / 不在岗 tag (prototype `.tmx-tag`).
struct L10MemberTag: View {
    enum Kind { case lead, member, me, away }
    let kind: Kind
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Text(copy.text(lang))
            .font(.chein(.caption, weight: .medium))
            .foregroundStyle(tint)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(fill, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .fixedSize()
    }

    private var copy: CheinCopy {
        switch kind {
        case .lead: CheinCopy(zh: "队长", en: "Leader")
        case .member: CheinCopy(zh: "队员", en: "Member")
        case .me: CheinCopy(zh: "我", en: "Me")
        case .away: CheinCopy(zh: "不在岗", en: "Away")
        }
    }

    private var tint: Color {
        switch kind {
        case .lead: Color(red: 1, green: 214 / 255, blue: 10 / 255)
        case .member: CheinColor.textSecondary
        case .me: CheinColor.accent
        case .away: CheinColor.warning
        }
    }

    private var fill: Color {
        switch kind {
        case .member: CheinColor.textPrimary.opacity(0.1)
        default: tint.opacity(0.2)
        }
    }
}

struct L10MemberTags: View {
    let captain: Bool
    let me: Bool
    var away = false

    var body: some View {
        HStack(spacing: 4) {
            L10MemberTag(kind: captain ? .lead : .member)
            if me { L10MemberTag(kind: .me) }
            if away { L10MemberTag(kind: .away) }
        }
    }
}

/// 队伍进度 matrix: rows = members, columns = numbered nodes, a 全队 row, the summary and the rule
/// (prototype `P.teamMatrix`; MP pages/team/detail board).
struct L10TeamMatrixCard: View {
    let progress: L10TeamProgress
    /// The node that just turned green (prototype `.tmx-dot.fresh`).
    var fresh: (member: Int, task: Int)?
    /// Prototype demo link under the matrix (sample only).
    var demo: CheinCopy?
    var onDemo: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pop = false

    let nameWidth: CGFloat = 96

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                L10Text(
                    copy: CheinCopy(zh: "全队已完成 \(progress.doneNow) / \(progress.totalNow) 个节点",
                                    en: "Team finished \(progress.doneNow) / \(progress.totalNow) nodes"),
                    style: .subhead,
                    weight: .bold
                )
                L10Text(
                    copy: CheinCopy(zh: "当前在岗 \(progress.activeNow) 人，每项需 \(progress.requiredNow) 人完成",
                                    en: "\(progress.activeNow) on duty now · each node needs \(progress.requiredNow) to finish"),
                    style: .footnote,
                    color: CheinColor.textSecondary
                )
            }
            .accessibilityElement(children: .combine)
            table
            legend
            HStack(spacing: 14) {
                key(done: true)
                key(done: false)
            }
            L10Text(copy: note, style: .caption, color: CheinColor.textTertiary)
            if let demo {
                Button(action: onDemo) {
                    L10Text(copy: demo, style: .footnote, color: CheinColor.accent)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                }
                .buttonStyle(L10Press())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
        .onAppear { animateFresh() }
        .onChange(of: fresh?.task) { _, _ in animateFresh() }
    }

    private var note: CheinCopy {
        if let ratio = progress.ratio {
            let percent = Int((ratio * 100).rounded())
            return CheinCopy(
                zh: "每次扫码到达都会把这个节点记进该成员的已完成。每项需完成人数 = 在岗人数 × \(percent)%，向上取整；不在岗的成员不计入。",
                en: "Each scan-to-arrive adds the node to that member’s done list. People needed per node = members on duty × \(percent)%, rounded up; members who are away do not count."
            )
        }
        return CheinCopy(
            zh: "每次扫码到达都会把这个节点记进该成员的已完成；不在岗的成员不计入。",
            en: "Each scan-to-arrive adds the node to that member’s done list; members who are away do not count."
        )
    }

    private var table: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                L10Text(copy: CheinCopy(zh: "成员", en: "Member"), style: .caption, color: CheinColor.textTertiary)
                    .frame(width: nameWidth, alignment: .leading)
                    .accessibilityHidden(true)
                ForEach(Array(progress.tasks.enumerated()), id: \.element.id) { index, task in
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .frame(width: 20, height: 20)
                        .background(CheinColor.textPrimary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(Text(CheinCopy(zh: "第 \(index + 1) 个节点 \(task.name)", en: "Node \(index + 1) \(task.name)").text(lang)))
                }
            }
            .padding(.vertical, 6)
            ForEach(progress.members) { member in
                Divider().overlay(CheinColor.textPrimary.opacity(0.06))
                memberRow(member)
            }
            Divider().overlay(CheinColor.textPrimary.opacity(0.06))
            HStack(spacing: 0) {
                L10Text(copy: CheinCopy(zh: "全队", en: "Team"), style: .caption, color: CheinColor.textTertiary)
                    .frame(width: nameWidth, alignment: .leading)
                ForEach(progress.tasks) { task in
                    let done = progress.teamDone(task)
                    Text(done ? CheinCopy(zh: "完成", en: "Done").text(lang) : "\(progress.count(task))/\(progress.requiredNow)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(done ? CheinColor.success : CheinColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private func memberRow(_ member: L10BoardMemberData) -> some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(member.name)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                L10MemberTags(captain: member.captain, me: member.me, away: member.away)
            }
            .frame(width: nameWidth, alignment: .leading)
            ForEach(progress.tasks) { task in
                let on = member.doneTaskIDs.contains(task.id)
                let isFresh = fresh.map { $0.member == member.id && $0.task == task.id } ?? false
                Circle()
                    .fill(on ? CheinColor.success : CheinColor.textPrimary.opacity(0.15))
                    .frame(width: 12, height: 12)
                    .scaleEffect(isFresh && !pop ? 0.2 : 1)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text("\(member.name) · \(task.name) · \((on ? CheinCopy(zh: "已完成", en: "Done") : CheinCopy(zh: "未完成", en: "Not done")).text(lang))"))
            }
        }
        .padding(.vertical, 6)
        .opacity(member.away ? 0.55 : 1)
        .background(member.me ? CheinColor.accent.opacity(0.12) : Color.clear)
    }

    private var legend: some View {
        L10Wrap(spacing: 4) {
            ForEach(Array(progress.tasks.enumerated()), id: \.element.id) { index, task in
                HStack(spacing: 3) {
                    Text("\(index + 1)")
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(task.name.isEmpty ? CheinCopy(zh: "未命名任务", en: "Untitled node").text(lang) : task.name)
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.trailing, 6)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func key(done: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(done ? CheinColor.success : CheinColor.textPrimary.opacity(0.15))
                .frame(width: 12, height: 12)
            L10Text(copy: done ? CheinCopy(zh: "已完成", en: "Done") : CheinCopy(zh: "未完成", en: "Not done"),
                    style: .caption, color: CheinColor.textTertiary)
        }
        .accessibilityElement(children: .combine)
    }

    private func animateFresh() {
        guard fresh != nil else { return }
        pop = false
        if reduceMotion { pop = true; return }
        withAnimation(CheinMotion.pop) { pop = true }
    }
}

/// 本场队伍排名, sorted by the server rank; my team tinted.
struct L10TeamRankingCard: View {
    let ranking: [L10TeamRankData]

    var body: some View {
        L10Card(radius: CheinRadius.m) {
            VStack(spacing: 0) {
                if ranking.isEmpty {
                    L10Text(copy: CheinCopy(zh: "暂无队伍排名", en: "No team ranking yet"), style: .footnote, color: CheinColor.textTertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(CheinSpace.side)
                }
                ForEach(ranking) { row in
                    if row.id != ranking.first?.id {
                        Divider().overlay(CheinColor.textPrimary.opacity(0.08))
                    }
                    HStack(spacing: CheinRadius.s) {
                        Text("\(row.rank)")
                            .font(.chein(.title3, weight: .heavy).italic())
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: 20, alignment: .leading)
                        Text(row.title.isEmpty ? "玩家队伍" : row.title)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(2)
                        Spacer(minLength: CheinRadius.xs)
                        Text("\(row.teamDoneCount) / \(row.totalTasks)")
                            .font(.chein(.subhead).monospacedDigit())
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.hit)
                    .background(row.mine ? CheinColor.accent.opacity(0.08) : Color.clear)
                    .accessibilityElement(children: .combine)
                }
            }
            .clipShape(CheinRadius.continuous(CheinRadius.m))
        }
    }
}

/// Grey note 「退队不退款，退票请到订单 · 去订单」 (prototype `.td-note`).
struct L10LeaveRefundNote: View {
    let onOrders: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: 4) {
            Text(CheinCopy(zh: "退队不退款，退票请到订单", en: "Leaving the team is not a refund — refunds are in Orders").text(lang))
                .foregroundStyle(CheinColor.textTertiary)
            Text("·").foregroundStyle(CheinColor.textTertiary)
            Button(action: onOrders) {
                Text(CheinCopy(zh: "去订单", en: "Orders").text(lang))
                    .foregroundStyle(CheinColor.accent)
                    .frame(minHeight: CheinHit.minimum)
            }
            .buttonStyle(L10Press())
        }
        .font(.chein(.footnote))
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
    }
}

/// 队伍进度 + 本场队伍排名 sections for a live team (MP `_loadBoard` / `_loadRanking`).
struct L10TeamProgressSection: View {
    let teamID: Int
    let live: L10TeamProgressData
    /// Member ids the board marks as the viewer, for the roster tags.
    var onMine: (Set<Int>) -> Void = { _ in }

    @Environment(\.l10Router) private var router
    @State private var load: L10TeamProgressLoad? = nil
    @State private var retrying = false

    var body: some View {
        Group {
            switch load {
            case .none:
                L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
                L10Skeleton()
            case .unavailable(.notApplicable):
                EmptyView()
            case .unavailable(.signIn):
                L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
                L10InlineError(
                    title: CheinCopy(zh: "请重新登录后查看定向进度", en: "Sign in again to see the team progress"),
                    action: L10Word.login
                ) { router.to(CheinLink.to("login")) }
            case .unavailable(.failed):
                L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
                L10InlineError(
                    title: CheinCopy(zh: "队伍进度加载失败", en: "Couldn't load team progress"),
                    action: L10Word.retry
                ) { Task { @MainActor in await reload() } }
            case .loaded(let progress):
                L10SectionTitle(title: CheinCopy(zh: "队伍进度", en: "Team progress"), compact: true)
                if progress.tasks.isEmpty {
                    L10Card(radius: CheinRadius.m) {
                        L10Text(copy: CheinCopy(zh: "暂无节点", en: "No nodes yet"), style: .footnote, color: CheinColor.textTertiary)
                            .padding(CheinSpace.side)
                    }
                } else {
                    L10TeamMatrixCard(progress: progress)
                }
                L10SectionTitle(title: CheinCopy(zh: "本场队伍排名", en: "This session's team ranking"), compact: true)
                if let ranking = progress.ranking {
                    L10TeamRankingCard(ranking: ranking)
                } else {
                    L10InlineError(
                        title: CheinCopy(zh: "排名暂时没读到", en: "Couldn't read the ranking"),
                        action: L10Word.retry
                    ) { Task { @MainActor in await reload() } }
                }
            }
        }
        .task(id: teamID) { await reload() }
    }

    private func reload() async {
        guard !retrying else { return }
        retrying = true
        let next = await live.teamProgress(teamID: teamID)
        retrying = false
        withAnimation(CheinMotion.push) { load = next }
        if case .loaded(let progress) = next {
            onMine(Set(progress.members.filter(\.me).map(\.id)))
        }
    }
}
