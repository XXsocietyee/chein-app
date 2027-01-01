import Foundation

struct SRDuelInput: Equatable, Sendable {
    var pet: DGPet, kind: DGRollKind, need: Int, bonuses: [DGBonus], stats: DGStats, clue: String, lines: SRDuelLines, reduced: Bool
    /// 上次分到一半留下的分法；和这一掷的点数对不上就不用。
    var split: DGStats? = nil
}

enum SRDuelPhase: String, CaseIterable, Sendable { case enter, waiting, rolling, summing, judging, asking, spent, dealing, clue, done }

enum SRDuelEvent: Equatable, Sendable {
    /// 进场演完、幸运烧完，都报这个。
    case ready
    case grab, release(vx: Double, vy: Double)
    case receipt(DGReceipt), rollTimedOut, networkFailed
    /// 重新取回来的状态里，这一掷的结果；没有就是 nil。
    case stateFetched(DGReceipt?)
    case landed, bonusesDone, verdictDone
    case accept, reroll, addPoint, clueTaken
    case dealt(DGStats), dealAccepted(DGStats)
    case tap, leave
}

enum SRDuelEffect: Equatable, Sendable {
    case requestRoll, requestReroll, requestPoint, submitDeal(DGStats), acceptResult, refetchState
    // 其余是演给人看的
    case prepareReroll, prompt, hold, toss(vx: Double, vy: Double), settle(DGReceipt), returnToHand, hurry
    case addBonuses(DGReceipt), judge(DGReceipt), ask(luck: Int), burnLuck(Int)
    case showClue(String), tuckClue, consoleNoClue, shareLight(Int), openDeal(points: Int, DGStats)
    case finish(DGReceipt), abandon
}

/// 掷骰这一场走到哪一步。只管先后和「这时候能不能做」，不算点数，不算输赢。
struct SRDuelMachine: Sendable {
    let input: SRDuelInput
    private(set) var phase = SRDuelPhase.enter
    /// 正在演的那张回执。
    private(set) var receipt: DGReceipt?
    /// 已经在等服务器：等的时候再点，不再问一遍。
    private(set) var isWaitingForServer = false
    /// 这一扔是重掷。
    private(set) var isReroll = false
    /// 骰子已经被收回手里，结果才到：留着，下一扔直接演它。
    /// 重试一直用玩家选的那一掷，不能拿刚重读的新序号替他再掷。
    private(set) var retryOf: DGReceipt?
    private var banked: DGReceipt?
    private var isRefetching = false

    init(input: SRDuelInput) { self.input = input }

    mutating func send(_ event: SRDuelEvent) -> [SRDuelEffect] {
        if phase == .done { return [] }
        if event == .leave { phase = .done; return [.abandon] }
        switch phase {
        case .enter: return enter(event)
        case .waiting: return waiting(event)
        case .rolling: return rolling(event)
        case .summing:
            if event == .tap { return [.hurry] }
            guard event == .bonusesDone, let receipt else { return [] }
            phase = .judging
            return [.judge(receipt)]
        case .judging:
            if event == .tap { return [.hurry] }
            guard event == .verdictDone, let receipt else { return [] }
            return judged(receipt)
        case .asking: return asking(event)
        case .spent:
            guard event == .ready else { return [] }
            phase = .waiting
            return [.prompt]
        case .clue:
            guard event == .clueTaken, let receipt else { return [] }
            return openDeal(receipt)
        case .dealing: return dealing(event)
        case .done: return []
        }
    }

    // MARK: 每一步

    private mutating func enter(_ event: SRDuelEvent) -> [SRDuelEffect] {
        switch event {
        case .stateFetched(let known): receipt = known; return []
        case .ready:
            // 上次走到一半：掷过了没决定，接着问；开局掷过了没分点，接着分。
            guard let receipt else { phase = .waiting; return [.prompt] }
            if receipt.awaitsDecision { return ask(receipt) }
            if input.kind == .first { return openDeal(receipt) }
            phase = .done
            return [.finish(receipt)]
        default: return []
        }
    }

    private mutating func waiting(_ event: SRDuelEvent) -> [SRDuelEffect] {
        switch event {
        case .grab: return [.hold]
        case .release(let vx, let vy):
            phase = .rolling
            if let known = banked {
                banked = nil; receipt = known
                return [.toss(vx: vx, vy: vy), .settle(known)]
            }
            receipt = nil; isWaitingForServer = true; isRefetching = false
            return [.toss(vx: vx, vy: vy), isReroll ? .requestReroll : .requestRoll]
        case .receipt(let late), .stateFetched(let late?):
            if answersThisThrow(late), banked == nil { banked = late }
            return []
        default: return []
        }
    }

    private mutating func rolling(_ event: SRDuelEvent) -> [SRDuelEffect] {
        switch event {
        case .tap: return [.hurry]
        case .receipt(let new):
            guard isWaitingForServer else { return [] }
            if answersThisThrow(new) { return take(new) }
            // 重掷没算上（两台手机撞上了、网断过），回来的还是上一张：再问一次，不能让骰子一直转。
            if isRefetching { return [] }
            isRefetching = true
            return [.refetchState]
        case .stateFetched(let found):
            guard isWaitingForServer else { return [] }
            if let found, answersThisThrow(found) { return take(found) }
            if let found, found.rerolls != nil, found.awaitsDecision {
                isWaitingForServer = false
                isRefetching = false
                return [.returnToHand] + ask(found)
            }
            return backToHand()
        case .rollTimedOut, .networkFailed:
            guard isWaitingForServer else { return [] }
            // 先问服务器这一掷到底算没算，再决定要不要玩家重扔。连这一问也断了，就先还到手里。
            if isRefetching { return event == .networkFailed ? backToHand() : [] }
            isRefetching = true
            return [.refetchState]
        case .landed:
            guard let receipt, !isWaitingForServer else { return [] }
            phase = .summing
            return [.addBonuses(receipt)]
        default: return []
        }
    }

    private mutating func asking(_ event: SRDuelEvent) -> [SRDuelEffect] {
        guard let current = receipt else { return [] }
        if isWaitingForServer {   // 已经点了「认了」
            switch event {
            case .receipt(let new), .stateFetched(let new?):
                isWaitingForServer = false; isRefetching = false
                if new.awaitsDecision { return ask(new) }
                if new.passed {
                    receipt = new
                    phase = .judging
                    return [.judge(new)]
                }
                receipt = new; phase = .done
                return [.finish(new)]
            case .networkFailed, .stateFetched(nil):
                if isRefetching { isWaitingForServer = false; isRefetching = false; return [.ask(luck: current.after.luck)] }
                isRefetching = true
                return [.refetchState]
            default: return []
            }
        }
        switch event {
        case .accept: isWaitingForServer = true; isRefetching = false; return [.acceptResult]
        case .addPoint where current.offersPoint:
            isWaitingForServer = true
            isRefetching = false
            return [.requestPoint]
        case .reroll, .grab:
            guard current.canReroll else { return [] }
            retryOf = current
            if current.rerolls != nil {
                phase = .spent
                isReroll = true
                return [.prepareReroll]
            }
            return burn(current.after.luck)
        case .stateFetched(let found?) where found.rerolls != nil:
            if found.awaitsDecision { return ask(found) }
            receipt = found
            phase = .done
            return [.finish(found)]
        case .stateFetched(let found?) where found.rerolled:   // 另一台手机已经重掷过了
            banked = found
            return burn(found.previous?.luck ?? current.after.luck)
        default: return []
        }
    }

    private mutating func dealing(_ event: SRDuelEvent) -> [SRDuelEffect] {
        guard let receipt else { return [] }
        switch event {
        case .dealt(let stats):
            guard !isWaitingForServer, SRDeal.isValid(stats, points: points(receipt)) else { return [] }
            isWaitingForServer = true; isRefetching = false
            return [.submitDeal(stats)]
        case .stateFetched(let updated?) where isWaitingForServer && updated.after.hp > 0 && updated.after.stamina > 0:
            return dealing(.dealAccepted(updated.after))
        case .dealAccepted(let stats):
            var dealt = receipt; dealt.after = stats
            isWaitingForServer = false; isRefetching = false
            self.receipt = dealt; phase = .done
            return [.finish(dealt)]
        case .networkFailed, .stateFetched:
            guard isWaitingForServer else { return [] }
            if isRefetching || event != .networkFailed { isWaitingForServer = false; isRefetching = false; return [] }
            isRefetching = true
            return [.refetchState]
        default: return []
        }
    }

    // MARK: 小步

    /// 重掷时，服务器可能先回了上一次的结果，那张不算。已经定了的算：在另一台手机上认了，再掷也掷不成。
    private func answersThisThrow(_ candidate: DGReceipt) -> Bool {
        guard isReroll else { return true }
        if let seq = retryOf?.rerolls {
            guard let count = candidate.rerolls else { return false }
            return count > seq || (count == seq && candidate.settled)
        }
        return candidate.rerolled || candidate.settled && !candidate.canReroll
    }

    private mutating func take(_ new: DGReceipt) -> [SRDuelEffect] {
        isWaitingForServer = false; isRefetching = false; receipt = new
        return [.settle(new)]
    }

    private mutating func backToHand() -> [SRDuelEffect] {
        isWaitingForServer = false; isRefetching = false; phase = .waiting
        return [.returnToHand, .prompt]
    }

    private mutating func judged(_ receipt: DGReceipt) -> [SRDuelEffect] {
        if receipt.awaitsDecision { return ask(receipt) }
        guard input.kind == .first else { phase = .done; return [.finish(receipt)] }
        let clue = receipt.clue ?? input.clue
        if receipt.passed, !clue.isEmpty { phase = .clue; return [.showClue(clue)] }
        if receipt.extra > 0 { return [.shareLight(receipt.extra)] + openDeal(receipt) }
        if receipt.passed { return openDeal(receipt) }
        return [clue.isEmpty ? .consoleNoClue : .tuckClue] + openDeal(receipt)
    }

    private mutating func ask(_ receipt: DGReceipt) -> [SRDuelEffect] {
        phase = .asking
        self.receipt = receipt
        return [.ask(luck: receipt.after.luck)]
    }

    private mutating func burn(_ luck: Int) -> [SRDuelEffect] {
        phase = .spent; isReroll = true; isWaitingForServer = false
        return [.burnLuck(luck)]
    }

    private func points(_ receipt: DGReceipt) -> Int { receipt.base > 0 ? receipt.base : max(6, receipt.natural) }

    private mutating func openDeal(_ receipt: DGReceipt) -> [SRDuelEffect] {
        phase = .dealing
        let points = points(receipt), kept = input.split.flatMap { SRDeal.isValid($0, points: points) ? $0 : nil }
        return [.openDeal(points: points, kept ?? SRDeal.initial(points: points))]
    }
}
