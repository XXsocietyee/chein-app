import SwiftUI
import CheinDesign

/// proto/pages/member/growth.js · `orient-score` (/subpackageMember/orient-score/index).
/// Score card, pending-sync card, settlement (sync / settle with confirm + confetti), the session board
/// (busy load), the scoring timeline with per-entry appeals, appeals, disputes, refresh and switch game.

private struct L16OrientEvent: Identifiable {
    let id: Int
    let title: CheinCopy
    let delta: Int
    let total: Int
    let why: CheinCopy
    let at: String

    var signed: String { delta > 0 ? "+\(delta)" : "\(delta)" }
}

private struct L16OrientSession: Identifiable {
    let id: String
    let title: CheinCopy
    let when: CheinCopy
}

private struct L16OrientReview: Identifiable {
    let kind: String
    let entry: String
    let index: Int?
    var id: String { "\(kind)-\(entry)-\(index ?? -1)" }
    var dispute: Bool { kind == "DISPUTE" }
    var needsNode: Bool { kind == "APPEAL" && entry.isEmpty }
}

private let l16OrientEvents: [L16OrientEvent] = [
    L16OrientEvent(id: 0, title: CheinCopy(zh: "到点打卡", en: "Check in on time"), delta: 20, total: 20, why: CheinCopy(zh: "第 1 个节点 · 老码头", en: "Stop 1 · Old Dock"), at: "19:41"),
    L16OrientEvent(id: 1, title: CheinCopy(zh: "谜题解答", en: "Puzzle solution"), delta: 30, total: 50, why: CheinCopy(zh: "第 2 个节点 · 外白渡桥", en: "Stop 2 · Waibaidu Bridge"), at: "20:02"),
    L16OrientEvent(id: 2, title: CheinCopy(zh: "照片任务", en: "Photo task"), delta: 15, total: 65, why: CheinCopy(zh: "第 3 个节点 · 邮政大楼", en: "Stop 3 · Post Office building"), at: "20:25"),
    L16OrientEvent(id: 3, title: CheinCopy(zh: "超时", en: "Timed out"), delta: -5, total: 60, why: CheinCopy(zh: "第 3 个节点 · 超出建议时间", en: "Stop 3 · over the suggested time"), at: "20:31"),
]

private let l16OrientSessions: [L16OrientSession] = [
    L16OrientSession(id: "s1", title: CheinCopy(zh: "外滩夜行 · 进行中", en: "Bund Night Walk · In progress"), when: CheinCopy(zh: "12月10日 19:32 开始", en: "Started Dec 10, 19:32")),
    L16OrientSession(id: "s0", title: CheinCopy(zh: "外滩夜行 · 已结束", en: "Bund Night Walk · Ended"), when: CheinCopy(zh: "12月6日 19:30 开始", en: "Started Dec 6, 19:30")),
]

struct OrientScorePage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var settledOnce = false
    /// Reference 12-20 total: ~80 pt display figure (scales with the large title).
    private let totalSize: CGFloat = 80
    @State private var showBoard = false
    @State private var appealed: [Int] = []
    @State private var dispute: String?
    @State private var review: L16OrientReview?
    @State private var reason = ""
    @State private var node = ""
    @State private var hint = ""
    @State private var warn = 0
    @State private var burst = 0
    @State private var done = 0

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "本局计分", en: "This round's scoring") }
    private var settled: Bool { phase == "settled" || settledOnce }

    /// Reference 12-20: 同步任务 / 结算本局 are docked at the bottom while the round is unsettled.
    private var docksActions: Bool {
        !settled && ["normal", "pending", "board-empty", "board-error"].contains(phase)
    }

    var body: some View {
        L16Page(title: title, footer: {
            if docksActions {
                HStack(spacing: CheinRadius.s) {
                    CheinButton(CheinCopy(zh: "同步任务", en: "Sync tasks").text(lang), kind: .secondary) { askSync() }
                    CheinButton(CheinCopy(zh: "结算本局", en: "Settle round").text(lang)) { askSettle() }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.s)
                .padding(.bottom, CheinRadius.xs)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch phase {
                case "loading":
                    L16CharStatus(spinning: true, title: CheinCopy(zh: "计分加载中", en: "Loading scores"))
                case "missing-param":
                    L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
                case "no-permission":
                    L16CharStatus(symbol: "lock", title: CheinCopy(zh: "请登录本人账号查看对局", en: "Sign in to your own account to view the game"), actionTitle: CheinCopy(zh: "重新读取", en: "Reload"), busy: true) {
                        phase = "normal"
                    }
                case "empty":
                    L16CharStatus(symbol: "flag", title: CheinCopy(zh: "没有可查看的本人对局", en: "No games of yours to view"), detail: CheinCopy(zh: "完成一局定向后再来看看", en: "Come back after finishing a round of orienteering"))
                case "error":
                    L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "计分没有加载出来", en: "Couldn't load scores"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新读取", en: "Reload"), busy: true) {
                        phase = "normal"
                    }
                case "choosing":
                    choosing
                        .transition(.opacity)
                default:
                    scoreBody
                        .padding(.top, -10)
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : CheinMotion.push, value: phase)
        }
        .overlay { L16Confetti(token: burst) }
        .cheinHaptic(.success, trigger: done)
        .cheinHaptic(.warning, trigger: warn)
        .l16Sheet(item: $review, full: true) { item in
            reviewSheet(item)
        }
    }

    // MARK: choosing

    private var choosing: some View {
        L16Card {
            Text(CheinCopy(zh: "选择要查看的本人对局", en: "Choose which of your games to view").text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ForEach(l16OrientSessions) { session in
                    VStack(spacing: 0) {
                        Divider()
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .center, spacing: CheinSpace.side) {
                                sessionText(session)
                                pickButton
                            }
                            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                                sessionText(session)
                                pickButton
                            }
                        }
                        .padding(.vertical, CheinRadius.xs)
                    }
                }
            }
        }
    }

    private var pickButton: some View {
        L16CompactButton(title: CheinCopy(zh: "查看此局计分", en: "View this round's scoring").text(lang)) {
            phase = "normal"
            bus.say(CheinCopy(zh: "已切换对局", en: "Switched round"), lang: lang)
        }
    }

    private func sessionText(_ session: L16OrientSession) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
            Text(session.title.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(session.when.text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: score body

    private var scoreBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            totalCard
            if phase == "pending" {
                pendingCard
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
            sectionHeader(CheinCopy(zh: "成绩流程", en: "Results flow"))
            flowCard
            if settled { settleCard }
            sectionHeader(CheinCopy(zh: "本场榜单", en: "This session's board"), trailing: CheinCopy(zh: "完整榜单", en: "Full board"), action: {
                bus.push(CheinLink.to("leaderboard"), lang: lang)
            })
            boardCard
            timelineCard
            appealCard
            disputeCard
            VStack(spacing: CheinRadius.xs) {
                L16CharBusyButton(title: CheinCopy(zh: "刷新计分", en: "Refresh scoring").text(lang), style: .link) {
                    bus.say(CheinCopy(zh: "计分已刷新", en: "Scores refreshed"), lang: lang)
                }
                L16Link(title: CheinCopy(zh: "选择其他对局", en: "Choose another game").text(lang), centered: true) {
                    phase = "choosing"
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func cardTitle(_ copy: CheinCopy) -> some View {
        Text(copy.text(lang))
            .font(.chein(.body, weight: .bold))
            .foregroundStyle(CheinColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private var totalCard: some View {
        let parts: [(CheinCopy, Int)] = [
            (CheinCopy(zh: "打卡", en: "Check in"), 20),
            (CheinCopy(zh: "解谜", en: "Puzzle"), 30),
            (CheinCopy(zh: "任务", en: "Task"), 15),
            (CheinCopy(zh: "时间", en: "Time"), -5),
        ]
        // Reference 12-20: no card — accent 「外滩夜行 · 12月10日」, the total at display size with 分, the
        // 「● 进行中」 line, then the four parts in equal columns.
        return VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(CheinCopy(zh: "外滩夜行 · 12月10日", en: "Bund Night Walk · Dec 10").text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
            HStack(alignment: .lastTextBaseline, spacing: CheinRadius.xs) {
                Text("60")
                    .font(.cheinDisplay(totalSize, relativeTo: .largeTitle).monospacedDigit())
                    .foregroundStyle(CheinColor.textPrimary)
                Text(CheinCopy(zh: "分", en: "pts").text(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinColor.textSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(CheinCopy(zh: "总分 60", en: "Total 60").text(lang)))
            L16DotLine(
                dot: settled ? CheinColor.success : CheinColor.accent,
                parts: [settled ? CheinCopy(zh: "已结束", en: "Ended").text(lang) : CheinCopy(zh: "进行中", en: "In progress").text(lang)]
            )
            .contentTransition(.opacity)
            HStack(alignment: .top, spacing: CheinRadius.s) {
                ForEach(parts.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(parts[i].1 > 0 ? "+\(parts[i].1)" : "−\(abs(parts[i].1))")
                            .font(.chein(.title1, weight: .bold).monospacedDigit())
                            .foregroundStyle(CheinColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text(parts[i].0.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, CheinSpace.side)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CheinSpace.side)
    }

    private func sectionHeader(_ title: CheinCopy, trailing: CheinCopy? = nil, action: (() -> Void)? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CheinSpace.side)
            if let trailing, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(trailing.text(lang))
                            .font(.chein(.subhead))
                        Image(systemName: "chevron.forward")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.titleToContent - CheinRadius.s)
    }

    /// Reference 12-20 `成绩流程`: 结算 → 公示 → 争议 → 最终名次, square marks joined by a dotted rail; the current
    /// step is a seal-red mark with its note, 公示 carries its deadline.
    private var flowCard: some View {
        let steps: [(CheinCopy, String?, String?)] = [
            (CheinCopy(zh: "结算", en: "Settle"), settled ? nil : CheinCopy(zh: "还有 1 项任务在审核", en: "1 task still under review").text(lang), nil),
            (CheinCopy(zh: "公示", en: "Public notice"), nil, CheinCopy(zh: "截止 12–13 21:05", en: "Until 12–13 21:05").text(lang)),
            (CheinCopy(zh: "争议", en: "Disputes"), nil, nil),
            (CheinCopy(zh: "最终名次", en: "Final rank"), nil, nil),
        ]
        let current = settled ? 1 : 0
        return L16Card {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(steps.indices, id: \.self) { i in
                    HStack(alignment: .top, spacing: CheinRadius.s) {
                        VStack(spacing: 0) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(i == current ? CheinColor.sealInk : CheinColor.textTertiary, lineWidth: 1.5)
                                if i < current {
                                    Image(systemName: "checkmark")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.success)
                                } else if i == current {
                                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                                        .fill(CheinColor.sealInk)
                                        .padding(5)
                                }
                            }
                            .frame(width: OrientMetric.mark, height: OrientMetric.mark)
                            if i < steps.count - 1 {
                                Rectangle()
                                    .fill(CheinColor.textTertiary.opacity(0.5))
                                    .frame(width: 1)
                                    .frame(maxHeight: .infinity)
                                    .mask(
                                        VStack(spacing: 3) {
                                            ForEach(0..<8, id: \.self) { _ in Rectangle().frame(height: 2) }
                                        }
                                    )
                            }
                        }
                        .frame(width: OrientMetric.mark)
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(steps[i].0.text(lang))
                                    .font(.chein(.body, weight: i == current ? .bold : .regular))
                                    .foregroundStyle(i == current ? CheinColor.textPrimary : CheinColor.textSecondary)
                                Spacer(minLength: CheinRadius.s)
                                if let side = steps[i].2 {
                                    Text(side)
                                        .font(.chein(.footnote).monospacedDigit())
                                        .foregroundStyle(CheinColor.textSecondary)
                                }
                            }
                            if let note = steps[i].1, i == current {
                                Text(note)
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.bottom, i < steps.count - 1 ? CheinSpace.side + 2 : 0)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(i == current ? .isSelected : [])
                }
            }
        }
    }

    private func askSync() {
        bus.ask(L16DialogSpec(
            title: CheinCopy(zh: "同步已通过任务", en: "Sync completed tasks"),
            message: CheinCopy(zh: "将本局已通过任务同步入账，已结算的对局不再入账。", en: "Syncs this round's approved tasks to your balance; settled rounds aren't credited again."),
            confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
            onConfirm: { phase = "pending" }
        ))
    }

    private func askSettle() {
        bus.ask(L16DialogSpec(
            title: CheinCopy(zh: "结算本局成绩", en: "Settle this round’s score"),
            message: CheinCopy(zh: "按本局已记录的成绩结算，积分与探索值以结算结果为准。", en: "Settled by the results recorded in this round. Points and exploration value follow the settlement."),
            confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
            onConfirm: settle
        ))
    }

    private var pendingCard: some View {
        L16Card {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                Text(CheinCopy(zh: "上一步还在确认中", en: "Previous step is still being confirmed").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(CheinCopy(zh: "同步任务", en: "Sync tasks").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            L16Wrap(spacing: CheinRadius.xs) {
                L16CharBusyButton(title: CheinCopy(zh: "查看结果", en: "View result").text(lang), style: .compact) {
                    phase = "normal"
                    bus.say(CheinCopy(zh: "已确认：同步完成", en: "Confirmed: Sync complete"), lang: lang)
                }
                L16CompactButton(title: CheinCopy(zh: "请人工核对", en: "Please verify manually").text(lang)) {
                    bus.ask(L16DialogSpec(
                        title: CheinCopy(zh: "提交历史操作人工核对", en: "Submit past actions for manual review"),
                        message: CheinCopy(zh: "将本局历史待办交给计分审核人员核对。登记不会重放原操作，也不会解除原待办。", en: "Hands this round's historical to-dos to scoring reviewers for checking. Logging doesn't replay the original action or clear the original to-do."),
                        confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                        onConfirm: {
                            done += 1
                            bus.say(CheinCopy(zh: "已登记人工核对", en: "Manual check logged"), lang: lang)
                        }
                    ))
                }
                L16CompactButton(title: CheinCopy(zh: "继续同步", en: "Continue syncing").text(lang)) {
                    bus.ask(L16DialogSpec(
                        title: CheinCopy(zh: "接着同步刚才的任务", en: "Next, sync the task you just did"),
                        message: CheinCopy(zh: "已经算过的分不会重复计。确认结果前，先不能做新的操作。", en: "Points already counted won't be counted again. Until the result is confirmed, no new actions are available."),
                        confirm: CheinCopy(zh: "继续同步", en: "Continue syncing"),
                        onConfirm: {
                            phase = "normal"
                            done += 1
                            bus.say(CheinCopy(zh: "同步完成", en: "Sync complete"), lang: lang)
                        }
                    ))
                }
            }
        }
    }

    private var settleCard: some View {
        L16Card {
            cardTitle(CheinCopy(zh: "结算结果", en: "Settlement result"))
            if settled {
                VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                    Text(CheinCopy(zh: "本局已结算 · 60", en: "This round settled · 60").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(CheinCopy(zh: "积分 60 · 探索值 120", en: "Points 60 · Exploration 120").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("2026-12-10 21:05")
                        .font(.chein(.caption))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textTertiary)
                }
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
            } else {
                Text(CheinCopy(zh: "本局还没结算", en: "This round isn't settled yet").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    CheinButton(CheinCopy(zh: "同步已通过任务", en: "Sync completed tasks").text(lang), kind: .secondary) {
                        bus.ask(L16DialogSpec(
                            title: CheinCopy(zh: "同步已通过任务", en: "Sync completed tasks"),
                            message: CheinCopy(zh: "将本局已通过任务同步入账，已结算的对局不再入账。", en: "Syncs this round's approved tasks to your balance; settled rounds aren't credited again."),
                            confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                            onConfirm: { phase = "pending" }
                        ))
                    }
                    Text(CheinCopy(zh: "还有 1 项任务在审核", en: "1 task still under review").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    CheinButton(CheinCopy(zh: "结算本局", en: "Settle this round").text(lang)) {
                        bus.ask(L16DialogSpec(
                            title: CheinCopy(zh: "结算本局成绩", en: "Settle this round’s score"),
                            message: CheinCopy(zh: "按本局已记录的成绩结算，积分与探索值以结算结果为准。", en: "Settled by the results recorded in this round. Points and exploration value follow the settlement."),
                            confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                            onConfirm: settle
                        ))
                    }
                }
            }
        }
    }

    private func settle() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 60_000_000)
            settledOnce = true
            burst += 1
            done += 1
            phase = "settled"
            bus.say(CheinCopy(zh: "本局已结算 · 积分 +60", en: "This round settled · Points +60"), lang: lang)
        }
    }

    private var boardCard: some View {
        let rows: [(String, Int, String, Bool)] = [
            (CheinCopy(zh: "参赛玩家", en: "Competing players").text(lang), 88, "1:12:04", false),
            (CheinCopy(zh: "本人", en: "You").text(lang), 60, "1:31:40", true),
            (CheinCopy(zh: "参赛玩家", en: "Competing players").text(lang), 52, "1:40:11", false),
        ]
        return L16Card {
            if phase == "board-empty" {
                Text(CheinCopy(zh: "本场暂无成绩", en: "No scores for this session yet").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if phase == "board-error" {
                Text(CheinCopy(zh: "榜单没加载出来，再点一次试试", en: "The board didn't load. Tap once more").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CheinButton(CheinCopy(zh: "再点一次", en: "Tap again").text(lang), kind: .secondary) {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) {
                        showBoard = true
                        phase = "normal"
                    }
                }
            } else if showBoard {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(rows.indices, id: \.self) { i in
                        L16Arrive(index: i) {
                            L16CharKV(
                                name: "\(i + 1) · \(rows[i].0)",
                                value: "\(rows[i].1) · \(rows[i].2)",
                                nameTone: rows[i].3 ? CheinColor.success : CheinColor.textPrimary,
                                valueTone: rows[i].3 ? CheinColor.success : CheinColor.textPrimary
                            )
                        }
                    }
                    Text(CheinCopy(zh: "本人名次 2 · 60 · 1:31:40", en: "Your rank 2 · 60 · 1:31:40").text(lang))
                        .font(.chein(.footnote))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, CheinRadius.xs)
                }
                .transition(.opacity)
            } else {
                // Reference 12-20: a trophy row, not a button pill.
                Button {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) { showBoard = true }
                } label: {
                    HStack(spacing: CheinRadius.s) {
                        Image(systemName: "trophy.fill")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: OrientMetric.well, height: OrientMetric.well)
                            .background(CheinPaper.tileOchre, in: CheinRadius.continuous(CheinRadius.s))
                            .accessibilityHidden(true)
                        Text(CheinCopy(zh: "看本场榜单", en: "View this round’s leaderboard").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        Spacer(minLength: CheinRadius.s)
                        Image(systemName: "chevron.right")
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .transition(.opacity)
            }
        }
    }

    private var timelineCard: some View {
        L16Card {
            cardTitle(CheinCopy(zh: "计分时间线", en: "Scoring timeline"))
            VStack(alignment: .leading, spacing: 0) {
                ForEach(l16OrientEvents) { event in
                    timelineRow(event)
                }
            }
            CheinButton(CheinCopy(zh: "申诉漏记任务", en: "Appeal a missed task").text(lang), kind: .secondary) {
                openReview(kind: "APPEAL", entry: "", index: nil)
            }
        }
    }

    private func timelineRow(_ event: L16OrientEvent) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider()
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(event.title.text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    Text(event.signed)
                        .font(.chein(.body, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(event.delta < 0 ? CheinColor.destructive : CheinColor.success)
                }
                Text(CheinCopy(zh: "累计 \(event.total) · \(event.why.zh) · \(event.at)", en: "Total \(event.total) · \(event.why.en) · \(event.at)").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if appealed.contains(event.id) {
                    Text(CheinCopy(zh: "申诉处理中", en: "Appeal being processed").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.warning)
                        .frame(minHeight: CheinHit.minimum, alignment: .leading)
                        .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
                } else {
                    L16Link(title: CheinCopy(zh: "申诉这一条", en: "Appeal this one").text(lang)) {
                        openReview(kind: "APPEAL", entry: "\(event.title.text(lang)) \(event.signed)", index: event.id)
                    }
                    .transition(.opacity)
                }
            }
            .padding(.top, CheinRadius.s)
        }
        .accessibilityElement(children: .contain)
    }

    private var appealCard: some View {
        L16Card {
            cardTitle(CheinCopy(zh: "计分申诉", en: "Score appeal"))
            if appealed.isEmpty {
                Text(CheinCopy(zh: "暂无计分申诉", en: "No scoring appeals").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(appealed.indices, id: \.self) { i in
                        L16Arrive(index: 0) {
                            L16CharKV(
                                name: CheinCopy(zh: "处理中", en: "Processing").text(lang),
                                value: CheinCopy(zh: "已提交，等待复核", en: "Submitted, awaiting re-review").text(lang),
                                nameTone: CheinColor.textPrimary,
                                valueTone: CheinColor.textSecondary,
                                valueWeight: .regular
                            )
                        }
                        .id(i)
                    }
                }
            }
        }
    }

    private var disputeCard: some View {
        L16Card {
            VStack(alignment: .leading, spacing: CheinRadius.xs / 2) {
                cardTitle(CheinCopy(zh: "成绩争议", en: "Score dispute"))
                Text(CheinCopy(zh: "争议提交截止时间：2026-12-13 21:05", en: "Dispute deadline: 2026-12-13 21:05").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let dispute {
                L16Arrive {
                    L16CharKV(
                        name: CheinCopy(zh: "处理中", en: "Processing").text(lang),
                        value: dispute,
                        nameTone: CheinColor.textPrimary,
                        valueTone: CheinColor.textSecondary,
                        valueWeight: .regular
                    )
                }
            } else {
                Text(CheinCopy(zh: "暂无成绩争议", en: "No score disputes").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                CheinButton(CheinCopy(zh: "提出成绩争议", en: "Raise a score dispute").text(lang), kind: .secondary) {
                    openReview(kind: "DISPUTE", entry: "", index: nil)
                }
            }
        }
    }

    // MARK: review sheet (计分申诉 / 成绩争议)

    private func openReview(kind: String, entry: String, index: Int?) {
        reason = ""
        node = ""
        hint = ""
        review = L16OrientReview(kind: kind, entry: entry, index: index)
    }

    private func missing(for item: L16OrientReview) -> String? {
        if item.needsNode {
            let digits = node.trimmingCharacters(in: .whitespacesAndNewlines)
            if digits.isEmpty || !digits.allSatisfy(\.isNumber) {
                return CheinCopy(zh: "请填写节点编号", en: "Enter a node number").text(lang)
            }
        }
        if reason.trimmingCharacters(in: .whitespacesAndNewlines).count < 5 {
            return CheinCopy(zh: "理由至少 5 个字", en: "Reason must be at least 5 characters").text(lang)
        }
        return nil
    }

    private func submit(_ item: L16OrientReview) {
        if let gap = missing(for: item) {
            hint = gap
            warn += 1
            return
        }
        hint = ""
        let saved = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        review = nil
        Task { @MainActor in
            // The prototype opens the confirm 320 ms after the sheet closes.
            try? await Task.sleep(nanoseconds: 320_000_000)
            bus.ask(L16DialogSpec(
                title: item.dispute
                    ? CheinCopy(zh: "提交成绩争议", en: "Submit score dispute")
                    : CheinCopy(zh: "提交计分申诉", en: "Submit scoring appeal"),
                message: CheinCopy(
                    zh: "提交后进入平台复核，提交成功不代表已采纳。\n\(saved)",
                    en: "This goes to platform review. Submitting does not mean it was accepted.\n\(saved)"
                ),
                confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                onConfirm: {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) {
                        if item.dispute {
                            dispute = saved
                        } else {
                            appealed.append(item.index ?? 99)
                        }
                    }
                    done += 1
                    bus.say(CheinCopy(zh: "已提交，等待复核", en: "Submitted, awaiting re-review"), lang: lang)
                }
            ))
        }
    }

    private func reviewSheet(_ item: L16OrientReview) -> some View {
        let gap = missing(for: item)
        return L16Sheet(
            title: item.dispute ? CheinCopy(zh: "成绩争议", en: "Score dispute") : CheinCopy(zh: "计分申诉", en: "Score appeal"),
            ready: gap == nil,
            missing: gap ?? "",
            onConfirm: { submit(item) }
        ) {
            if !item.entry.isEmpty {
                Text(CheinCopy(zh: "申诉这一条计分：\(item.entry)", en: "Appeal this score: \(item.entry)").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if item.needsNode {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    Text(CheinCopy(zh: "漏记任务的节点编号 *", en: "Missed task stop number *").text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    nodeField
                }
            }
            VStack(alignment: .leading, spacing: CheinRadius.xs) {
                Text(CheinCopy(zh: "理由 *", en: "Reason *").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                L16TextArea(placeholder: CheinCopy(zh: "说明你的理由", en: "Explain your reason").text(lang), text: $reason, limit: 500)
            }
            if !hint.isEmpty {
                Text(hint)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
            CheinButton(CheinCopy(zh: "提交", en: "Submit").text(lang)) {
                submit(item)
            }
            .padding(.top, CheinRadius.xs)
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: hint)
        .onChange(of: reason) { _, _ in
            if !hint.isEmpty, missing(for: item) == nil { hint = "" }
        }
    }

    @ViewBuilder
    private var nodeField: some View {
        let field = CheinField(CheinCopy(zh: "例如 3", en: "e.g. 3").text(lang), text: $node)
            .onChange(of: node) { _, newValue in
                let digits = String(newValue.filter(\.isNumber).prefix(19))
                if digits != newValue { node = digits }
            }
        #if os(iOS)
        field.keyboardType(.numberPad)
        #else
        field
        #endif
    }
}

private enum OrientMetric {
    /// Reference 12-20: 20 pt step marks and the 40 pt trophy well.
    static let mark: CGFloat = 20
    static let well: CGFloat = 40
}
