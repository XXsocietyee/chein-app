import SwiftUI
import CheinDesign

private struct ScoreEvent: Identifiable {
    let id: Int
    let title: CheinCopy
    let delta: Int
    let total: Int
    let detail: CheinCopy
}

private struct ScoreSession: Identifiable {
    let id: String
    let title: CheinCopy
    let when: CheinCopy
}

private enum ScoreSheet: Identifiable {
    case review(kind: String, entry: String?, index: Int?)
    var id: String {
        switch self {
        case .review(let kind, let entry, let index):
            "\(kind)-\(entry ?? "")-\(index ?? -1)"
        }
    }
}

struct OrientScorePage: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var bus: L16Bus
    let state: String
    @State private var phase: String
    @State private var showBoard = false
    @State private var loadingBoard = false
    @State private var refreshing = false
    @State private var appealed: [Int] = []
    @State private var dispute: String?
    @State private var sheet: ScoreSheet?
    @State private var reason = ""
    @State private var node = ""
    @State private var hint = ""
    @State private var draftKind = "APPEAL"
    @State private var draftIndex: Int?
    @State private var burst = 0
    @State private var done = 0
    @State private var confirming = false

    private let events: [ScoreEvent] = [
        ScoreEvent(id: 0, title: CheinCopy(zh: "到点打卡", en: "Check in on time"), delta: 20, total: 20, detail: CheinCopy(zh: "第 1 个节点 · 老码头 · 19:41", en: "Stop 1 · Old Dock · 19:41")),
        ScoreEvent(id: 1, title: CheinCopy(zh: "谜题解答", en: "Puzzle solution"), delta: 30, total: 50, detail: CheinCopy(zh: "第 2 个节点 · 外白渡桥 · 20:02", en: "Stop 2 · Waibaidu Bridge · 20:02")),
        ScoreEvent(id: 2, title: CheinCopy(zh: "照片任务", en: "Photo task"), delta: 15, total: 65, detail: CheinCopy(zh: "第 3 个节点 · 邮政大楼 · 20:25", en: "Stop 3 · Post Office building · 20:25")),
        ScoreEvent(id: 3, title: CheinCopy(zh: "超时", en: "Timed out"), delta: -5, total: 60, detail: CheinCopy(zh: "第 3 个节点 · 超出建议时间 · 20:31", en: "Stop 3 · over the suggested time · 20:31")),
    ]

    private let sessions: [ScoreSession] = [
        ScoreSession(id: "s1", title: CheinCopy(zh: "外滩夜行 · 进行中", en: "Bund Night Walk · In progress"), when: CheinCopy(zh: "12月10日 19:32 开始", en: "Dec 10 19:32 Start")),
        ScoreSession(id: "s0", title: CheinCopy(zh: "外滩夜行 · 已结束", en: "Bund Night Walk · Ended"), when: CheinCopy(zh: "12月6日 19:30 开始", en: "Dec 6 19:30 Start")),
    ]

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    private var title: CheinCopy { CheinCopy(zh: "本局计分", en: "This round's scoring") }
    private var settled: Bool { phase == "settled" }

    var body: some View {
        L16Page(title: title) {
            switch phase {
            case "loading":
                L16Status(spinning: true, title: CheinCopy(zh: "计分加载中", en: "Loading scores"))
            case "missing-param":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back")) { bus.pop() }
            case "no-permission":
                L16Status(symbol: "lock", title: CheinCopy(zh: "请登录本人账号查看对局", en: "Sign in to your own account to view the game"), actionTitle: CheinCopy(zh: "重新读取", en: "Reload")) { reload() }
            case "empty":
                L16Status(symbol: "flag", title: CheinCopy(zh: "没有可查看的本人对局", en: "No games of yours to view"), detail: CheinCopy(zh: "完成一局定向后再来看看", en: "Come back after finishing a round of orienteering"))
            case "error":
                L16Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "计分没有加载出来", en: "Couldn't load scores"), detail: L16Network.detail, actionTitle: CheinCopy(zh: "重新读取", en: "Reload")) { reload() }
            case "choosing":
                choosing
            case "normal", "settled", "pending":
                scoreBody
            default:
                EmptyView()
            }
        }
        .overlay { L16Confetti(token: burst) }
        .cheinHaptic(.success, trigger: done)
        .onChange(of: bus.sheetClear) { _, _ in sheet = nil }
        .l16Sheet(item: $sheet, full: true) { item in
            switch item {
            case .review(let kind, let entry, let index):
                reviewSheet(kind: kind, entry: entry, index: index)
            }
        }
    }

    private var choosing: some View {
        L16Card {
            Text(CheinCopy(zh: "选择要查看的本人对局", en: "Choose which of your games to view").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(sessions) { session in
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        sessionText(session)
                        L16CompactButton(title: CheinCopy(zh: "查看此局计分", en: "View this round's scoring").text(lang)) {
                            pickSession()
                        }
                    }
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        sessionText(session)
                        L16CompactButton(title: CheinCopy(zh: "查看此局计分", en: "View this round's scoring").text(lang)) {
                            pickSession()
                        }
                    }
                }
            }
        }
    }

    private var scoreBody: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            totalCard
            if phase == "pending" { pendingCard }
            settleCard
            boardCard
            timelineCard
            appealCard
            disputeCard
            if refreshing {
                L16Spin()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            } else {
                L16Link(title: CheinCopy(zh: "刷新计分", en: "Refresh scoring").text(lang), centered: true) {
                    refreshing = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        refreshing = false
                        done += 1
                        bus.say(CheinCopy(zh: "计分已刷新", en: "Scores refreshed"), lang: lang)
                    }
                }
            }
            L16Link(title: CheinCopy(zh: "选择其他对局", en: "Choose another game").text(lang), centered: true) {
                phase = "choosing"
            }
        }
    }

    private var totalCard: some View {
        let parts: [(CheinCopy, Int)] = [
            (CheinCopy(zh: "打卡", en: "Check in"), 20),
            (CheinCopy(zh: "解谜", en: "Puzzle"), 30),
            (CheinCopy(zh: "任务", en: "Task"), 15),
            (CheinCopy(zh: "时间", en: "Time"), -5),
        ]
        return L16Card {
            Text(CheinCopy(zh: settled ? "本局计分 · 已结束" : "本局计分 · 进行中", en: settled ? "This round's scoring · Ended" : "This round's scoring · In progress").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            Text("60")
                .font(.chein(.largeTitle, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            ForEach(parts.indices, id: \.self) { i in
                labeled(parts[i].0.text(lang), parts[i].1 > 0 ? "+\(parts[i].1)" : "\(parts[i].1)")
            }
        }
    }

    private var pendingCard: some View {
        L16Card {
            Text(CheinCopy(zh: "上一步还在确认中", en: "Previous step is still being confirmed").text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(CheinCopy(zh: "同步任务", en: "Sync tasks").text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CheinSpace.side) { pendingActions }
                VStack(alignment: .leading, spacing: CheinSpace.side) { pendingActions }
            }
        }
    }

    private var settleCard: some View {
        L16Card {
            Text(CheinCopy(zh: "结算结果", en: "Settlement result").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            if settled {
                Text(CheinCopy(zh: "本局已结算 · 60", en: "This round settled · 60").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(CheinCopy(zh: "积分 60 · 探索值 120", en: "Points 60 · Exploration 120").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("2026-12-10 21:05")
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            } else {
                Text(CheinCopy(zh: "本局还没结算", en: "This round isn't settled yet").text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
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
                        onConfirm: {
                            phase = "settled"
                            burst += 1
                            done += 1
                            bus.say(CheinCopy(zh: "本局已结算 · 积分 +60", en: "This round settled · Points +60"), lang: lang)
                        }
                    ))
                }
            }
        }
    }

    private var boardCard: some View {
        let rows: [(String, Int, String, Bool)] = [
            (CheinCopy(zh: "参赛玩家", en: "Competing players").text(lang), 88, "1:12:04", false),
            (CheinCopy(zh: "本人", en: "You").text(lang), 60, "1:31:40", true),
            (CheinCopy(zh: "参赛玩家", en: "Competing players").text(lang), 52, "1:40:11", false),
        ]
        return L16Card {
            Text(CheinCopy(zh: "本场榜单", en: "This session's leaderboard").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            if showBoard {
                ForEach(rows.indices, id: \.self) { i in
                    labeled("\(i + 1) · \(rows[i].0)", "\(rows[i].1) · \(rows[i].2)", mine: rows[i].3)
                }
                Text(CheinCopy(zh: "本人名次 2 · 60 · 1:31:40", en: "Your rank 2 · 60 · 1:31:40").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if loadingBoard {
                L16Spin()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            } else {
                CheinButton(CheinCopy(zh: "看本场榜单", en: "View this round’s leaderboard").text(lang), kind: .secondary) {
                    loadingBoard = true
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        loadingBoard = false
                        showBoard = true
                        done += 1
                    }
                }
            }
        }
    }

    private var timelineCard: some View {
        L16Card {
            Text(CheinCopy(zh: "计分时间线", en: "Scoring timeline").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            ForEach(events) { event in
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(event.title.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: CheinSpace.side)
                        Text(event.delta > 0 ? "+\(event.delta)" : "\(event.delta)")
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(event.delta < 0 ? CheinColor.destructive : CheinColor.success)
                    }
                    Text(CheinCopy(zh: "累计 \(event.total) · \(event.detail.zh)", en: "Total \(event.total) · \(event.detail.en)").text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    if appealed.contains(event.id) {
                        Text(CheinCopy(zh: "申诉处理中", en: "Appeal being processed").text(lang))
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.warning)
                    } else {
                        L16Link(title: CheinCopy(zh: "申诉这一条", en: "Appeal this one").text(lang)) {
                            let sign = event.delta > 0 ? "+" : ""
                            openReview(kind: "APPEAL", entry: "\(event.title.text(lang)) \(sign)\(event.delta)", index: event.id)
                        }
                    }
                }
                .padding(.top, CheinSpace.side)
            }
            CheinButton(CheinCopy(zh: "申诉漏记任务", en: "Appeal a missed task").text(lang), kind: .secondary) {
                openReview(kind: "APPEAL", entry: nil, index: nil)
            }
        }
    }

    private var appealCard: some View {
        L16Card {
            Text(CheinCopy(zh: "计分申诉", en: "Score appeal").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            if appealed.isEmpty {
                Text(CheinCopy(zh: "暂无计分申诉", en: "No scoring appeals").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
            } else {
                ForEach(appealed.indices, id: \.self) { _ in
                    labeled(CheinCopy(zh: "处理中", en: "Processing").text(lang), CheinCopy(zh: "已提交，等待复核", en: "Submitted, awaiting re-review").text(lang))
                }
            }
        }
    }

    private var disputeCard: some View {
        L16Card {
            Text(CheinCopy(zh: "成绩争议", en: "Score dispute").text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(CheinCopy(zh: "争议提交截止时间：2026-12-13 21:05", en: "Dispute deadline: 2026-12-13 21:05").text(lang))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            if let dispute {
                labeled(CheinCopy(zh: "处理中", en: "Processing").text(lang), dispute)
            } else {
                Text(CheinCopy(zh: "暂无成绩争议", en: "No score disputes").text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                CheinButton(CheinCopy(zh: "提出成绩争议", en: "Raise a score dispute").text(lang), kind: .secondary) {
                    openReview(kind: "DISPUTE", entry: nil, index: nil)
                }
            }
        }
    }

    private func openReview(kind: String, entry: String?, index: Int?) {
        reason = ""
        node = ""
        hint = ""
        draftKind = kind
        draftIndex = index
        sheet = .review(kind: kind, entry: entry, index: index)
    }

    private var needsNode: Bool {
        if case .review(let kind, let entry, _) = sheet {
            return kind == "APPEAL" && (entry == nil || entry?.isEmpty == true)
        }
        return draftKind == "APPEAL" && draftIndex == nil
    }

    private var reviewReady: Bool {
        let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        if needsNode && node.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false && node.allSatisfy(\.isNumber) == false {
            return false
        }
        if needsNode && node.trimmingCharacters(in: .whitespacesAndNewlines).allSatisfy(\.isNumber) == false { return false }
        if needsNode && node.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        return text.count >= 5 && (!needsNode || node.trimmingCharacters(in: .whitespaces).allSatisfy(\.isNumber))
    }

    private var reviewMissing: String {
        if needsNode {
            let digits = node.trimmingCharacters(in: .whitespacesAndNewlines)
            if digits.isEmpty || digits.allSatisfy(\.isNumber) == false {
                return CheinCopy(zh: "请填写节点编号", en: "Enter a node number").text(lang)
            }
        }
        return CheinCopy(zh: "理由至少 5 个字", en: "Reason must be at least 5 characters").text(lang)
    }

    private func commitReview() {
        let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        if needsNode {
            let digits = node.trimmingCharacters(in: .whitespacesAndNewlines)
            if digits.isEmpty || !digits.allSatisfy(\.isNumber) {
                hint = CheinCopy(zh: "请填写节点编号", en: "Enter a node number").text(lang)
                return
            }
        }
        if text.count < 5 {
            hint = CheinCopy(zh: "理由至少 5 个字", en: "Reason must be at least 5 characters").text(lang)
            return
        }
        hint = ""
        let kind = draftKind
        let index = draftIndex
        let saved = text
        sheet = nil
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 320_000_000)
            bus.ask(L16DialogSpec(
                title: kind == "DISPUTE"
                    ? CheinCopy(zh: "提交成绩争议", en: "Submit score dispute")
                    : CheinCopy(zh: "提交计分申诉", en: "Submit scoring appeal"),
                message: CheinCopy(
                    zh: "提交后进入平台复核，提交成功不代表已采纳。\n\(saved)",
                    en: "This goes to platform review. Submitting does not mean it was accepted.\n\(saved)"
                ),
                confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                onConfirm: {
                    if kind == "DISPUTE" {
                        dispute = saved
                    } else if let index {
                        appealed.append(index)
                    } else {
                        appealed.append(99)
                    }
                    bus.say(CheinCopy(zh: "已提交，等待复核", en: "Submitted, awaiting re-review"), lang: lang)
                }
            ))
        }
    }

    @ViewBuilder
    private var pendingActions: some View {
        L16CompactButton(title: CheinCopy(zh: "查看结果", en: "View result").text(lang)) {
            guard !confirming else { return }
            confirming = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                confirming = false
                phase = "normal"
                done += 1
                bus.say(CheinCopy(zh: "已确认：同步完成", en: "Confirmed: Sync complete"), lang: lang)
            }
        }
        L16CompactButton(title: CheinCopy(zh: "请人工核对", en: "Please verify manually").text(lang)) {
            bus.ask(L16DialogSpec(
                title: CheinCopy(zh: "提交历史操作人工核对", en: "Submit past actions for manual review"),
                message: CheinCopy(zh: "将本局历史待办交给计分审核人员核对。登记不会重放原操作，也不会解除原待办。", en: "Hands this round's historical to-dos to scoring reviewers for checking. Logging doesn't replay the original action or clear the original to-do."),
                confirm: CheinCopy(zh: "确认提交", en: "Confirm submission"),
                onConfirm: { bus.say(CheinCopy(zh: "已登记人工核对", en: "Manual check logged"), lang: lang) }
            ))
        }
        L16CompactButton(title: CheinCopy(zh: "继续同步", en: "Continue syncing").text(lang)) {
            bus.ask(L16DialogSpec(
                title: CheinCopy(zh: "接着同步刚才的任务", en: "Next, sync the task you just did"),
                message: CheinCopy(zh: "已经算过的分不会重复计。确认结果前，先不能做新的操作。", en: "Points already counted won't be counted again. Until the result is confirmed, no new actions are available."),
                confirm: CheinCopy(zh: "继续同步", en: "Continue syncing"),
                onConfirm: {
                    phase = "normal"
                    bus.say(CheinCopy(zh: "同步完成", en: "Sync complete"), lang: lang)
                }
            ))
        }
    }

    @ViewBuilder
    private func reviewSheet(kind: String, entry: String?, index: Int?) -> some View {
        L16Sheet(
            title: kind == "DISPUTE" ? CheinCopy(zh: "成绩争议", en: "Score dispute") : CheinCopy(zh: "计分申诉", en: "Score appeal"),
            ready: reviewReady,
            missing: reviewMissing,
            onConfirm: commitReview
        ) {
            if let entry, !entry.isEmpty {
                Text(CheinCopy(zh: "申诉这一条计分：\(entry)", en: "Appeal this score: \(entry)").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if kind == "APPEAL" && (entry == nil || entry?.isEmpty == true) {
                Text(CheinCopy(zh: "漏记任务的节点编号 *", en: "Missed task stop number *").text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CheinField(CheinCopy(zh: "例如 3", en: "e.g. 3").text(lang), text: $node)
                    .onChange(of: node) { _, newValue in
                        let digits = String(newValue.filter(\.isNumber).prefix(19))
                        if digits != newValue { node = digits }
                    }
            }
            Text(CheinCopy(zh: "理由 *", en: "Reason *").text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
            L16TextArea(placeholder: CheinCopy(zh: "说明你的理由", en: "Explain your reason").text(lang), text: $reason, limit: 500)
            if !hint.isEmpty {
                Text(hint)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
                    .fixedSize(horizontal: false, vertical: true)
            }
            L16Submit(
                title: CheinCopy(zh: "提交", en: "Submit").text(lang),
                ready: reviewReady,
                missing: reviewMissing,
                action: commitReview
            )
        }
        .onAppear {
            draftKind = kind
            draftIndex = index
        }
    }

    private func sessionText(_ session: ScoreSession) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(session.title.text(lang))
                .font(.chein(.body, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(session.when.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pickSession() {
        phase = "normal"
        bus.say(CheinCopy(zh: "已切换对局", en: "Switched round"), lang: lang)
    }

    private func reload() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            phase = "normal"
            done += 1
        }
    }

    private func labeled(_ name: String, _ value: String, mine: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name)
                .font(.chein(.body))
                .foregroundStyle(mine ? CheinColor.success : CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            Text(value)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(mine ? CheinColor.success : CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.trailing)
        }
    }
}
