import Foundation

/// 问服务器。实现的人把合同的一局状态翻成 DGReceipt；断网、超时、409 都直接抛，导演会先问 current() 再决定。
/// 服务器自己认得重复：同一掷再问一遍，回来的是同一张。
@MainActor protocol SRDuelDecisionServer: AnyObject {
    func decide(_ action: SRDuelChoice, on receipt: DGReceipt) async throws -> DGReceipt
    var ballJob: SRBallJob? { get }
    func recoverStamina(_ job: SRBallJob) async throws -> DGReceipt
}

enum SRDuelChoice { case reroll, nudge, accept }

@MainActor protocol SRDuelServer: AnyObject {
    func roll() async throws -> DGReceipt
    func reroll() async throws -> DGReceipt
    func accept() async throws -> DGReceipt
    /// 返回服务器真正记下的三个数。
    func submit(_ stats: DGStats) async throws -> DGStats
    /// 重新取一局状态：这一掷有结果就给，没有就是 nil。
    func current() async throws -> DGReceipt?
}

#if DEBUG
/// 预览用的假服务器：规则照合同第 3 节，能点出断网、超时、丢回执、重复回执。
@MainActor final class SRDuelFakeServer: SRDuelServer {
    enum Trouble: String, CaseIterable, Sendable {
        case none = "正常", offline = "断网", slow = "超时", lostReply = "掷了但没回来", conflict = "两边同时改"
    }
    struct Failure: Error { var code: String }

    /// 只对下一次请求起作用。
    var trouble = Trouble.none
    var latency = 0.7
    /// 接下来依次掷出几；用完就随机。
    var faces: [Int]
    private(set) var asked = 0
    private let kind: DGRollKind, need: Int, bonus: Int
    private var stats: DGStats, saved: DGReceipt?, dealt: DGStats?

    init(kind: DGRollKind, need: Int, bonus: Int, stats: DGStats, faces: [Int] = [], saved: DGReceipt? = nil) {
        self.kind = kind; self.need = need; self.bonus = bonus; self.stats = stats; self.faces = faces; self.saved = saved
    }

    func roll() async throws -> DGReceipt {
        try await answer { if self.saved == nil { self.saved = self.make(luck: self.kind == .first ? 0 : self.stats.luck, previous: nil) } }
    }

    func reroll() async throws -> DGReceipt {
        try await answer {
            guard let old = self.saved, old.canReroll else { return }
            let luck = self.stats.luck
            self.stats.luck = 0
            self.saved = self.make(luck: 0, previous: DGFirstRoll(natural: old.natural, total: old.total, luck: luck))
        }
    }

    func accept() async throws -> DGReceipt { try await answer { self.saved?.canReroll = false; self.saved?.settled = true } }

    func submit(_ stats: DGStats) async throws -> DGStats {
        let saved = try await answer {
            if self.dealt == nil { self.dealt = stats; self.saved?.after = stats }
        }
        return saved.after
    }

    func current() async throws -> DGReceipt? {
        if trouble == .offline { trouble = .none; throw Failure(code: "offline") }
        try await Task.sleep(for: .seconds(latency))
        return saved
    }

    private func answer(_ change: () -> Void) async throws -> DGReceipt {
        asked += 1
        let now = trouble
        trouble = .none
        try await Task.sleep(for: .seconds(now == .slow ? 30 : latency))
        if now == .offline { throw Failure(code: "offline") }
        if now == .conflict { throw Failure(code: "DR_CONFLICT") }
        change()
        if now == .lostReply { throw Failure(code: "offline") }
        guard let saved else { throw Failure(code: "DR_ORDER") }
        return saved
    }

    private func make(luck: Int, previous: DGFirstRoll?) -> DGReceipt {
        let n = faces.isEmpty ? Int.random(in: 1...20) : faces.removeFirst()
        let critical = n == 20, lucky = !critical && n <= luck, total = critical || lucky ? n : n + bonus
        let passed = critical || lucky || total >= need, again = kind != .first && !passed && luck > 0 && previous == nil
        return DGReceipt(natural: n, total: total, passed: passed, lucky: lucky, critical: critical, rerolled: previous != nil, after: stats,
                         canReroll: again, settled: !again, base: kind == .first ? max(6, n) : 0, extra: kind == .first ? max(0, 6 - n) : 0, previous: previous)
    }
}
#endif
