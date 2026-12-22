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
        // growth.js: public / disputed / final are past settlement (`S.osSettled`), and stay so after other runs.
        _settledOnce = State(initialValue: L16OrientStatus(phase: state) != .settling)
    }

    private var title: CheinCopy { CheinCopy(zh: "本局计分", en: "This round's scoring") }
    private var settled: Bool { phase == "settled" || settledOnce }

    var body: some View {
        L16Page(title: title, footer: {
            if showsDock { dock.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }) {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                switch phase {
                case "loading":
                    L16DetailBones()
                case "missing-param":
                    L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
                case "no-permission":
                    L16CharStatus(symbol: "lock", title: CheinCopy(zh: "请登录本人账号", en: "Sign in with your own account"), actionTitle: CheinCopy(zh: "重新读取", en: "Reload"), busy: true) {
                        phase = "normal"
                    }
                case "empty":
                    L16SealEmpty(
                        glyph: "局",
                        title: CheinCopy(zh: "还没有对局", en: "No runs yet").text(lang),
                        detail: CheinCopy(zh: "完成一局定向后再来", en: "Finish a run first").text(lang),
                        action: CheinCopy(zh: "去漫游", en: "Explore").text(lang)
                    ) { bus.push(CheinLink.to("roam"), lang: lang) }
                case "error":
                    L16CharStatus(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "计分没有加载出来", en: "Couldn’t load the score"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新读取", en: "Reload"), busy: true) {
                        phase = "normal"
                    }
                case "choosing":
                    choosing
                        .transition(.opacity)
                default:
                    scoreBody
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

    // MARK: score body (direction A: hero → 成绩流程 → 结算 → 本场榜单 → 计分明细 → 申诉与争议)

    /// 12-19 v4 results chain: 结算 → 公示 → 争议 → 最终名次, from the score's status (settling / under public
    /// notice / under dispute / final). Settling this run moves it to public notice, a submitted dispute to disputed.
    private var status: L16OrientStatus {
        let seeded = L16OrientStatus(phase: phase)
        if seeded == .final { return .final }
        if seeded == .disputed || dispute != nil { return .disputed }
        if seeded == .published || settled { return .published }
        return .settling
    }

    private var chainStep: Int { status.rawValue }

    private var scoreBody: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            hero
            if phase == "pending" {
                pendingCard
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            }
            chain
            if settled { settlement.transition(.opacity) }
            board
            timeline
            reviews
            HStack(spacing: CheinSpace.sectionTop - CheinRadius.xs / 4) {
                L16CharBusyButton(title: CheinCopy(zh: "刷新", en: "Refresh").text(lang), style: .link) {
                    bus.say(CheinCopy(zh: "计分已刷新", en: "Scores refreshed"), lang: lang)
                }
                L16Link(title: CheinCopy(zh: "其他对局", en: "Other runs").text(lang)) {
                    phase = "choosing"
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, CheinSpace.side)
        }
    }

    /// `.g5-kick` + `.g5-big` + status dot + four delta columns.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            L16Kicker(text: CheinCopy(zh: "外滩夜行 · 12月10日", en: "Bund Night Walk · Dec 10").text(lang)) {
                bus.push(CheinLink.to("topic-detail"), lang: lang)
            }
            L16BigNumber(value: "60", unit: CheinCopy(zh: "分", en: "pts").text(lang))
                .accessibilityLabel(Text(CheinCopy(zh: "总分 60", en: "Total 60").text(lang)))
            L16DotStatus(
                word: settled
                    ? (chainStep == 3 ? CheinCopy(zh: "最终", en: "Final") : CheinCopy(zh: "已结算 · 暂列第 2", en: "Settled · provisional 2nd")).text(lang)
                    : CheinCopy(zh: "进行中", en: "In play").text(lang),
                tone: settled ? CheinColor.success : CheinColor.accent
            )
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs * 3 / 4)
            .contentTransition(.opacity)
            L16StatGrid(stats: [
                L16Stat(value: "+20", label: CheinCopy(zh: "打卡", en: "Check-in").text(lang)),
                L16Stat(value: "+30", label: CheinCopy(zh: "解谜", en: "Puzzles").text(lang)),
                L16Stat(value: "+15", label: CheinCopy(zh: "任务", en: "Tasks").text(lang)),
                L16Stat(value: "−5", label: CheinCopy(zh: "时间", en: "Time").text(lang)),
            ])
        }
    }

    /// `R.tl` results chain: 22 pt square nodes (done ✓, current accent, to-do outline) joined by a dotted rule.
    private var chain: some View {
        let glyphs = ["算", "示", "议", "终"]
        let states: [L16ChainNode.Step] = (0..<4).map { i in (i < chainStep || chainStep == 3) ? .done : (i == chainStep ? .current : .todo) }
        let steps: [(CheinCopy, CheinCopy?, String?)] = [
            (CheinCopy(zh: "结算", en: "Settle"), chainStep == 0 ? CheinCopy(zh: "还有 1 项任务在审核", en: "1 task still in review") : nil, settled ? "12-10 21:05" : nil),
            (CheinCopy(zh: "公示", en: "Public notice"), chainStep == 1 ? CheinCopy(zh: "暂列第 2 名", en: "Provisional rank 2") : nil, CheinCopy(zh: "截止 12-13 21:05", en: "until 12-13 21:05").text(lang)),
            (CheinCopy(zh: "争议", en: "Dispute"), chainStep == 2 ? CheinCopy(zh: "复核中，名次暂列", en: "In review · rank provisional") : (chainStep == 3 ? CheinCopy(zh: "已采纳 · 补记 +10", en: "Accepted · +10 added") : nil), nil),
            (CheinCopy(zh: "最终名次", en: "Final rank"), chainStep == 3 ? CheinCopy(zh: "第 2 名", en: "Rank 2") : nil, nil),
        ]
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16SecHeader(
                title: CheinCopy(zh: "成绩流程", en: "Result").text(lang),
                link: chainStep > 0 ? CheinCopy(zh: "我的申诉", en: "My appeals").text(lang) : nil
            ) { bus.push(CheinLink.to("appeal"), lang: lang) }
            L16ListCard {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(steps.indices, id: \.self) { i in
                        let state = states[i]
                        HStack(alignment: .top, spacing: CheinSpace.side - CheinRadius.xs / 4) {
                            VStack(spacing: 0) {
                                L16ChainNode(state: state, glyph: glyphs[i])
                                if i < steps.count - 1 {
                                    // `R.tl`: a solid seal rule into a reached step, dotted into one still to come.
                                    if states[i + 1] == .todo {
                                        L16DottedRule()
                                            .stroke(CheinColor.textPrimary.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                                            .frame(width: 1)
                                            .frame(maxHeight: .infinity)
                                            .padding(.vertical, CheinRadius.xs / 4)
                                    } else {
                                        Rectangle()
                                            .fill(CheinColor.sealInk.opacity(0.8))
                                            .frame(width: 1)
                                            .frame(maxHeight: .infinity)
                                            .padding(.vertical, CheinRadius.xs / 4)
                                    }
                                }
                            }
                            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(steps[i].0.text(lang))
                                        .font(.chein(.body, weight: .semibold))
                                        .foregroundStyle(state == .todo ? CheinColor.textSecondary : CheinColor.textPrimary)
                                    Spacer(minLength: CheinRadius.xs)
                                    if let meta = steps[i].2 {
                                        Text(meta)
                                            .font(.chein(.footnote))
                                            .monospacedDigit()
                                            .foregroundStyle(CheinColor.textTertiary)
                                    }
                                }
                                if let sub = steps[i].1 {
                                    Text(sub.text(lang))
                                        .font(.chein(.subhead))
                                        .foregroundStyle(CheinColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.bottom, i < steps.count - 1 ? CheinSpace.side + CheinRadius.xs * 5 / 4 : 0)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(Text(state == .done ? CheinCopy(zh: "已完成", en: "Done").text(lang) : (state == .current ? CheinCopy(zh: "进行中", en: "Current").text(lang) : "")))
                    }
                }
                .padding(.horizontal, L16Metric.rowInset)
                .padding(.vertical, CheinSpace.side + CheinRadius.xs / 4)
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.push, value: chainStep)
    }

    /// `R.kv` 结算 rows once the run is settled.
    private var settlement: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16SecHeader(title: CheinCopy(zh: "结算", en: "Settlement").text(lang))
            L16ListCard {
                kvRow(CheinCopy(zh: "积分", en: "Points").text(lang), "+60")
                L16Hairline()
                kvRow(CheinCopy(zh: "探索值", en: "Explore").text(lang), "+120")
                L16Hairline()
                kvRow(CheinCopy(zh: "结算时间", en: "Settled").text(lang), "2026-12-10 21:05")
            }
        }
    }

    private func kvRow(_ name: String, _ value: String) -> some View {
        HStack(spacing: CheinRadius.s) {
            Text(name)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.subhead, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(CheinColor.textPrimary)
        }
        .frame(minHeight: CheinFormMetrics.buttonHeight - CheinRadius.xs / 4)
        .padding(.horizontal, L16Metric.rowInset)
        .accessibilityElement(children: .combine)
    }

    /// 本场榜单 / 完整榜单 ›: one trophy row that loads the board in place, then three rows.
    private var board: some View {
        let rows: [(String, String, Int, String, Bool)] = [
            ("城", CheinCopy(zh: "城市漫游者", en: "City Rover").text(lang), 88, "1:12:04", false),
            ("我", CheinCopy(zh: "我", en: "Me").text(lang), 60, "1:31:40", true),
            ("街", CheinCopy(zh: "街巷观察员", en: "Lane Watcher").text(lang), 52, "1:40:11", false),
        ]
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16SecHeader(title: CheinCopy(zh: "本场榜单", en: "Leaderboard").text(lang), link: CheinCopy(zh: "完整榜单", en: "Full board").text(lang)) {
                bus.push(CheinLink.to("leaderboard"), lang: lang)
            }
            if phase == "board-empty" {
                L16InlineEmpty(symbol: "trophy", title: CheinCopy(zh: "本场暂无成绩", en: "No results yet"))
            } else if phase == "board-error" {
                L16InlineEmpty(symbol: "wifi.slash", title: CheinCopy(zh: "榜单没加载出来", en: "Couldn’t load the board"), actionTitle: CheinCopy(zh: "重试", en: "Retry")) {
                    withAnimation(reduceMotion ? nil : CheinMotion.push) {
                        showBoard = true
                        phase = "normal"
                    }
                }
            } else if showBoard {
                L16ListCard {
                    ForEach(rows.indices, id: \.self) { i in
                        if i > 0 { L16Hairline() }
                        L16Arrive(index: i) {
                            HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                                Text("\(i + 1)")
                                    .font(.chein(.body, weight: .bold).monospacedDigit())
                                    .foregroundStyle(CheinColor.textSecondary)
                                    .frame(minWidth: CheinSpace.titleToContent + CheinRadius.xs / 4)
                                Text(rows[i].0)
                                    .font(.chein(.body, weight: .bold))
                                    .foregroundStyle(!rows[i].4 && i != 0 ? CheinColor.primaryText : CheinColor.textPrimary)
                                    .frame(width: L16Metric.tile, height: L16Metric.tile)
                                    .background(rows[i].4 ? CheinColor.sealInk.opacity(0.8) : (i == 0 ? CheinColor.exploreNote : CheinColor.success), in: Circle())
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                                    Text(rows[i].1)
                                        .font(.chein(.body, weight: .semibold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                    Text(rows[i].3)
                                        .font(.chein(.subhead))
                                        .monospacedDigit()
                                        .foregroundStyle(CheinColor.textSecondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Text("\(rows[i].2)")
                                    .font(.chein(.subhead, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(CheinColor.textSecondary)
                            }
                            .frame(minHeight: L16Metric.rowHeight)
                            .padding(.horizontal, L16Metric.rowInset)
                            .background(rows[i].4 ? CheinColor.accent.opacity(0.08) : Color.clear)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .transition(.opacity)
                Text((chainStep == 3 ? CheinCopy(zh: "最终名次", en: "Final rank") : CheinCopy(zh: "公示期内名次为暂列", en: "Ranks are provisional during notice")).text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .padding(.horizontal, CheinSpace.side * 2 + CheinRadius.xs / 2)
            } else {
                L16ListCard {
                    L16OrientBoardLoader(title: CheinCopy(zh: "看本场榜单", en: "See this run’s board").text(lang)) {
                        withAnimation(reduceMotion ? nil : CheinMotion.push) { showBoard = true }
                    }
                }
                .transition(.opacity)
            }
        }
    }

    /// 计分明细 / 申诉漏记: delta, entry, place · time, and the per-entry 申诉 link.
    private var timeline: some View {
        VStack(alignment: .leading, spacing: CheinRadius.s) {
            L16SecHeader(title: CheinCopy(zh: "计分明细", en: "Score log").text(lang), link: CheinCopy(zh: "申诉漏记", en: "Missing task").text(lang), linkSymbol: "plus", leadingSymbol: true) {
                openReview(kind: "APPEAL", entry: "", index: nil)
            }
            L16ListCard {
                ForEach(l16OrientEvents) { event in
                    if event.id > 0 { L16Hairline() }
                    timelineRow(event)
                }
            }
        }
    }

    private func timelineRow(_ event: L16OrientEvent) -> some View {
        HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
            Text(event.signed.replacingOccurrences(of: "-", with: "−"))
                .font(.chein(.body, weight: .bold).monospacedDigit())
                .foregroundStyle(event.delta < 0 ? CheinColor.destructive : CheinColor.success)
                .frame(width: CheinSpace.sectionTop + CheinRadius.s, alignment: .leading)
            VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                Text(event.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(event.why.text(lang)) · \(event.at)")
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if appealed.contains(event.id) {
                L16DotStatus(word: CheinCopy(zh: "申诉中", en: "Appealing").text(lang), tone: CheinColor.warning)
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .trailing)))
            } else {
                Button {
                    openReview(kind: "APPEAL", entry: "\(event.title.text(lang)) \(event.signed)", index: event.id)
                } label: {
                    Text(CheinCopy(zh: "申诉", en: "Appeal").text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.accent)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L16Press())
                .accessibilityLabel(Text(CheinCopy(zh: "申诉这一条", en: "Appeal this one").text(lang)))
            }
        }
        .frame(minHeight: L16Metric.rowHeight)
        .padding(.horizontal, L16Metric.rowInset)
        .accessibilityElement(children: .contain)
    }

    /// `.r5-gt` 申诉与争议 over two rows: 计分申诉 and the dispute state.
    private var reviews: some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            L16GroupTitle(text: CheinCopy(zh: "申诉与争议", en: "Appeals and disputes").text(lang))
            L16ListCard {
                reviewRow(
                    symbol: "exclamationmark.triangle",
                    tint: appealed.isEmpty ? CheinColor.raised : L16Ink.gold,
                    title: CheinCopy(zh: "计分申诉", en: "Score appeals").text(lang),
                    sub: appealed.isEmpty ? CheinCopy(zh: "暂无", en: "None").text(lang) : nil,
                    status: appealed.isEmpty ? nil : (CheinCopy(zh: "\(appealed.count) 条处理中", en: "\(appealed.count) in review").text(lang), CheinColor.warning),
                    action: appealed.isEmpty ? nil : { bus.push(CheinLink.to("appeal"), lang: lang) }
                )
                L16Hairline(leading: L16Metric.rowInset + L16Metric.tile + CheinRadius.s + CheinRadius.xs / 4)
                disputeRow
            }
        }
    }

    @ViewBuilder
    private var disputeRow: some View {
        if chainStep == 3 {
            reviewRow(symbol: "flag", tint: L16Ink.jade, title: CheinCopy(zh: "成绩争议", en: "Result dispute").text(lang), sub: nil,
                      status: (CheinCopy(zh: "已采纳", en: "Accepted").text(lang), CheinColor.success)) { bus.push(CheinLink.to("appeal"), lang: lang) }
        } else if !settled {
            reviewRow(symbol: "flag", tint: CheinColor.raised, title: CheinCopy(zh: "成绩争议", en: "Result dispute").text(lang),
                      sub: CheinCopy(zh: "公示期内可提出", en: "During public notice").text(lang), status: nil, action: nil)
        } else if status == .disputed {
            reviewRow(symbol: "flag", tint: L16Ink.gold, title: CheinCopy(zh: "成绩争议", en: "Result dispute").text(lang),
                      sub: dispute ?? CheinCopy(zh: "第 3 站照片任务未计分", en: "Stop 3 photo not scored").text(lang),
                      status: (CheinCopy(zh: "处理中", en: "In review").text(lang), CheinColor.warning)) { bus.push(CheinLink.to("appeal"), lang: lang) }
        } else {
            reviewRow(symbol: "flag", tint: CheinColor.sealInk.opacity(0.8), title: CheinCopy(zh: "提出成绩争议", en: "Dispute the result").text(lang),
                      sub: CheinCopy(zh: "截止 12-13 21:05", en: "Until 12-13 21:05").text(lang), status: nil) {
                openReview(kind: "DISPUTE", entry: "", index: nil)
            }
        }
    }

    private func reviewRow(symbol: String, tint: Color, title: String, sub: String?, status: (String, Color)?, action: (() -> Void)?) -> some View {
        Button { action?() } label: {
            HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                L16TintTile(symbol: symbol, tint: tint)
                VStack(alignment: .leading, spacing: CheinRadius.xs / 4) {
                    Text(title)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    if let sub {
                        Text(sub)
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let status {
                    L16DotStatus(word: status.0, tone: status.1)
                }
                if action != nil {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: L16Metric.rowHeight)
            .padding(.horizontal, L16Metric.rowInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .disabled(action == nil)
    }

    /// `R.cta(…, { two: true })`: 同步任务 (secondary) and 结算本局 (primary), docked, while not settled.
    private var dock: some View {
        L16DockPair(
            secondary: CheinCopy(zh: "同步任务", en: "Sync tasks").text(lang),
            primary: CheinCopy(zh: "结算本局", en: "Settle this run").text(lang),
            onSecondary: {
                bus.ask(L16DialogSpec(
                    title: CheinCopy(zh: "同步已通过任务", en: "Sync completed tasks"),
                    message: CheinCopy(zh: "将本局已通过任务同步入账，已结算的对局不再入账。", en: "Syncs this round's approved tasks to your balance; settled rounds aren't credited again."),
                    confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                    onConfirm: { phase = "pending" }
                ))
            },
            onPrimary: {
                bus.ask(L16DialogSpec(
                    title: CheinCopy(zh: "结算本局成绩", en: "Settle this round’s score"),
                    message: CheinCopy(zh: "按本局已记录的成绩结算，积分与探索值以结算结果为准。", en: "Settled by the results recorded in this round. Points and exploration value follow the settlement."),
                    confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                    onConfirm: settle
                ))
            }
        )
    }

    private var showsDock: Bool {
        !settled && ["normal", "pending", "board-empty", "board-error"].contains(phase)
    }

    private var pendingCard: some View {
        L16ListCard {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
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
            .padding(L16Metric.rowInset)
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
                            // growth.js `osCommit`: a submitted dispute puts the score under dispute.
                            phase = "disputed"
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

/// `.r5-tn`: a 22 pt rounded-square chain node — done (jade ✓), current (accent ring with a filled core), to do (outline).
private struct L16ChainNode: View {
    enum Step { case done, current, todo }
    let state: Step
    /// `g`: the step's seal glyph (算 / 示 / 议 / 终), stamped once the step is reached.
    var glyph = ""

    var body: some View {
        let side = CheinSpace.side + CheinRadius.xs * 3 / 4
        let shape = RoundedRectangle(cornerRadius: CheinRadius.xs * 5 / 8, style: .continuous)
        ZStack {
            switch state {
            case .done:
                if glyph.isEmpty {
                    shape.fill(CheinColor.success.opacity(0.2))
                    Image(systemName: "checkmark")
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.success)
                } else {
                    L16SealTile(glyph: glyph, size: side)
                }
            case .current:
                shape.strokeBorder(CheinColor.accent, lineWidth: 1.5)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(CheinColor.accent)
                    .frame(width: CheinRadius.xs + CheinRadius.xs / 4, height: CheinRadius.xs + CheinRadius.xs / 4)
            case .todo:
                shape.strokeBorder(CheinColor.textPrimary.opacity(0.28), lineWidth: 1.2)
            }
        }
        .frame(width: side, height: side)
        .padding(.top, CheinRadius.xs / 4)
        .accessibilityHidden(true)
    }
}

/// `R.item({ icon: 'm-trophy' })` 看本场榜单: tapping shows a spinner in place, then reveals the board.
private struct L16OrientBoardLoader: View {
    let title: String
    let done: () -> Void
    @State private var busy = false
    @State private var taps = 0

    var body: some View {
        Button {
            guard !busy else { return }
            taps += 1
            busy = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                busy = false
                done()
            }
        } label: {
            HStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {
                L16TintTile(symbol: "trophy.fill", tint: L16Ink.gold)
                Text(title)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if busy {
                    ProgressView().tint(CheinColor.textSecondary)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: L16Metric.rowHeight)
            .padding(.horizontal, L16Metric.rowInset)
            .contentShape(Rectangle())
        }
        .buttonStyle(L16Press())
        .disabled(busy)
        .cheinHaptic(.selection, trigger: taps)
    }
}

/// The score's place in the results chain (growth.js `chainState`: settle → public → disputed → final).
enum L16OrientStatus: Int {
    case settling = 0, published, disputed, final

    /// The page state that carries a status (`public` / `disputed` / `final`); `settled` is published once settled.
    init(phase: String) {
        switch phase {
        case "final": self = .final
        case "disputed": self = .disputed
        case "public": self = .published
        default: self = .settling
        }
    }
}

/// The chain's vertical dotted connector.
private struct L16DottedRule: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

#Preview("orient-score · public") {
    L16Screen(pageID: "orient-score", state: "public")
        .preferredColorScheme(.dark)
}

#Preview("orient-score · disputed") {
    L16Screen(pageID: "orient-score", state: "disputed")
        .preferredColorScheme(.dark)
}

#Preview("orient-score · final") {
    L16Screen(pageID: "orient-score", state: "final")
        .preferredColorScheme(.dark)
}
