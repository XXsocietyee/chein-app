import XCTest
@testable import L22StoryRun

final class SRDuelTests: XCTestCase {
    private func input(_ kind: DGRollKind, need: Int = 16, bonuses: [DGBonus] = [], luck: Int = 2, clue: String = "半张船票", pet: DGPet = .peng) -> SRDuelInput {
        SRDuelInput(pet: pet, kind: kind, need: need, bonuses: bonuses, stats: DGStats(hp: 3, stamina: 5, luck: luck), clue: clue, lines: .make(kind: kind, pet: pet, need: need), reduced: false)
    }
    private func card(_ n: Int, plus: Int = 0, need: Int = 16, luck: Int = 0, kind: DGRollKind = .mid, rerolled: Bool = false) -> DGReceipt {
        let critical = n == 20, lucky = !critical && n <= luck, total = critical || lucky ? n : n + plus, passed = critical || lucky || total >= need
        let can = kind != .first && !passed && luck > 0 && !rerolled
        return DGReceipt(natural: n, total: total, passed: passed, lucky: lucky, critical: critical, rerolled: rerolled, after: DGStats(hp: 3, stamina: 5, luck: rerolled ? 0 : luck),
                         canReroll: can, settled: !can, base: kind == .first ? max(6, n) : 0, extra: kind == .first ? max(0, 6 - n) : 0)
    }
    private func hearts(_ count: Int) -> [DGBonus] { (0..<count).map { DGBonus(id: $0, kind: .hp, value: 1, spoken: "一颗心，加 1") } }

    // MARK: 分点

    func testInitialMatchesContract() {
        // 合同 dice-run-cases.json 的 suggest：点数、一共几点、生命、体力、幸运
        for c in [(6, 2, 2, 2), (7, 2, 3, 2), (9, 2, 5, 2), (10, 3, 4, 3), (11, 3, 5, 3), (14, 4, 6, 4), (17, 4, 9, 4), (18, 5, 8, 5), (19, 5, 9, 5), (20, 5, 10, 5)] {
            XCTAssertEqual(SRDeal.initial(points: c.0), DGStats(hp: c.1, stamina: c.2, luck: c.3), "\(c.0)")
        }
        for n in 1...20 { XCTAssertEqual(n + SRDeal.top(up: n), max(6, n)) }
    }

    func testEveryHandlePositionIsLegal() {
        for points in 6...20 {
            var seen = Set<[Int]>()
            var queue = [SRDeal.initial(points: points)]
            while let stats = queue.popLast() {
                XCTAssertTrue(SRDeal.isValid(stats, points: points), "\(points) \(stats)")
                guard seen.insert([stats.hp, stats.stamina, stats.luck]).inserted else { continue }
                for handle in 0...1 { for to in -3...(points + 3) { queue.append(SRDeal.move(handle: handle, to: to, stats: stats, points: points)) } }
            }
            // 每一种合法分法都拖得到，一种不漏。
            var all = 0
            for hp in 1...5 { for stamina in 1...10 where (0...5).contains(points - hp - stamina) { all += 1; XCTAssertTrue(seen.contains([hp, stamina, points - hp - stamina])) } }
            XCTAssertEqual(seen.count, all, "\(points)")
        }
    }

    func testContractPointCases() {
        for c in [(14, 5, 8, 1, true), (20, 5, 10, 5, true), (6, 1, 5, 0, true), (6, 0, 6, 0, false), (10, 5, 0, 5, false), (14, 5, 7, 1, false), (14, 5, 9, 1, false), (14, 6, 7, 1, false), (14, 2, 11, 1, false), (14, 2, 6, 6, false), (6, -1, 5, 2, false)] {
            XCTAssertEqual(SRDeal.isValid(DGStats(hp: c.1, stamina: c.2, luck: c.3), points: c.0), c.4, "\(c)")
        }
    }

    // MARK: 流程

    private func requests(_ effects: [SRDuelEffect]) -> Int {
        effects.filter { switch $0 { case .requestRoll, .requestReroll, .submitDeal, .acceptResult: true; default: false } }.count
    }

    /// 点数 1～20 × 三场 × 有无幸运：每一条都走到头，问服务器的次数不多不少。
    func testEveryRollReachesTheEnd() {
        for kind in DGRollKind.allCases { for luck in [0, 1, 5] { for n in 1...20 { for wantsReroll in [false, true] { for clue in ["", "半张船票"] {
            let need = kind == .first ? 11 : kind == .mid ? 16 : 22, luck = kind == .first ? 0 : luck
            var m = SRDuelMachine(input: input(kind, need: need, luck: luck, clue: clue)), rolls = 0, finished = false, steps = 0
            var todo: [SRDuelEvent] = [.ready]
            while !todo.isEmpty, steps < 60 {
                steps += 1
                for effect in m.send(todo.removeFirst()) {
                    switch effect {
                    case .prompt: todo += [.grab, .release(vx: 0, vy: -1)]
                    case .requestRoll: rolls += 1; todo.append(.receipt(card(n, plus: 3, need: need, luck: luck, kind: kind)))
                    case .requestReroll: rolls += 1; todo.append(.receipt(card(2, plus: 3, need: need, kind: kind, rerolled: true)))
                    case .settle: todo.append(.landed)
                    case .addBonuses: todo.append(.bonusesDone)
                    case .judge: todo.append(.verdictDone)
                    case .ask(let left): XCTAssertEqual(left, luck); todo.append(wantsReroll ? .reroll : .accept)
                    case .burnLuck(let left): XCTAssertEqual(left, luck); todo.append(.ready)
                    case .acceptResult: var r = card(n, plus: 3, need: need, luck: luck, kind: kind); r.canReroll = false; r.settled = true; todo.append(.receipt(r))
                    case .showClue: todo.append(.clueTaken)
                    case .openDeal(let points, let stats): XCTAssertEqual(points, max(6, n)); todo.append(.dealt(stats))
                    case .submitDeal(let stats): todo.append(.dealAccepted(stats))
                    case .finish: finished = true
                    default: break
                    }
                }
            }
            XCTAssertTrue(finished, "\(kind) n=\(n) luck=\(luck) reroll=\(wantsReroll)")
            XCTAssertEqual(m.phase, .done)
            let lost = !card(n, plus: 3, need: need, luck: luck, kind: kind).passed
            XCTAssertEqual(rolls, kind != .first && lost && luck > 0 && wantsReroll ? 2 : 1)
        } } } } }
    }

    private func rolling(_ kind: DGRollKind = .mid, luck: Int = 2) -> SRDuelMachine {
        var m = SRDuelMachine(input: input(kind, luck: luck)); _ = m.send(.ready); _ = m.send(.release(vx: 0, vy: -1)); return m
    }

    func testRepeatsAskOnlyOnce() {
        var m = SRDuelMachine(input: input(.mid)); _ = m.send(.ready)
        XCTAssertEqual(requests(m.send(.release(vx: 0, vy: 0))), 1)
        XCTAssertEqual(requests(m.send(.release(vx: 0, vy: 0))), 0)
        XCTAssertEqual(m.send(.receipt(card(9))), [.settle(card(9))])
        XCTAssertEqual(m.send(.receipt(card(9))), [])
        XCTAssertEqual(m.send(.receipt(card(20))), [], "第二张回执不能把结果换掉")
        XCTAssertEqual(m.receipt?.natural, 9)
    }

    func testOfflineAsksTheServerFirst() {
        // 断网：先取状态。服务器已经掷了，就演那个结果。
        var m = rolling()
        XCTAssertEqual(m.send(.networkFailed), [.refetchState])
        XCTAssertEqual(m.send(.stateFetched(card(12))), [.settle(card(12))])
        // 断网又没掷：还到手里，能再扔。
        m = rolling()
        XCTAssertEqual(m.send(.networkFailed), [.refetchState])
        XCTAssertEqual(m.send(.stateFetched(nil)), [.returnToHand, .prompt])
        XCTAssertEqual(m.phase, .waiting)
        XCTAssertEqual(requests(m.send(.release(vx: 0, vy: 0))), 1)
        // 连取状态也断了：同样还到手里。
        m = rolling(); _ = m.send(.networkFailed)
        XCTAssertEqual(m.send(.networkFailed), [.returnToHand, .prompt])
        // 收回手里以后结果才到：下一扔直接演它，不再问。
        XCTAssertEqual(m.send(.receipt(card(7))), [])
        XCTAssertEqual(m.send(.release(vx: 1, vy: 2)), [.toss(vx: 1, vy: 2), .settle(card(7))])
    }

    /// 等多久都是同一把：没回来以前点、甩、收尾都不多问，也不回手里；回来就停在服务器的数上。
    func testSlowRollKeepsRolling() {
        for kind in DGRollKind.allCases { for n in 1...20 {
            var m = rolling(kind)
            for early in [SRDuelEvent.landed, .grab, .release(vx: 0, vy: -1), .ready, .tap] { XCTAssertEqual(requests(m.send(early)), 0) }
            XCTAssertEqual(m.phase, .rolling); XCTAssertTrue(m.isWaitingForServer)
            XCTAssertEqual(m.send(.receipt(card(n, kind: kind))), [.settle(card(n, kind: kind))])
        } }
    }

    /// 重掷断了：先问，算过了就停在那个数上；没算过才回手里，再掷还是重掷那一次。
    func testRerollOfflineAsksFirst() {
        func thrown() -> SRDuelMachine {
            var m = rolling(); for e in [SRDuelEvent.receipt(card(5, luck: 2)), .landed, .bonusesDone, .verdictDone, .reroll, .ready, .release(vx: 0, vy: 0)] { _ = m.send(e) }
            return m
        }
        let second = card(18, rerolled: true)
        var a = thrown(); XCTAssertEqual(a.send(.networkFailed), [.refetchState]); XCTAssertEqual(a.send(.stateFetched(second)), [.settle(second)])
        var b = thrown(); _ = b.send(.networkFailed); XCTAssertEqual(b.send(.networkFailed), [.returnToHand, .prompt])
        XCTAssertEqual(b.send(.release(vx: 0, vy: 0)).last, .requestReroll)
    }

    func testRerollIgnoresTheOldResult() {
        var m = rolling(); _ = m.send(.receipt(card(5, luck: 2))); _ = m.send(.landed); _ = m.send(.bonusesDone)
        XCTAssertEqual(m.send(.verdictDone), [.ask(luck: 2)])
        XCTAssertEqual(m.send(.reroll), [.burnLuck(2)])
        XCTAssertEqual(m.send(.reroll), [])
        XCTAssertEqual(m.send(.ready), [.prompt])
        XCTAssertEqual(m.send(.release(vx: 0, vy: 0)).last, .requestReroll)
        XCTAssertEqual(m.send(.receipt(card(5, luck: 2))), [.refetchState], "上一次的结果不算这一次；再问一次，不能一直转")
        XCTAssertEqual(m.send(.receipt(card(5, luck: 2))), [])
        XCTAssertEqual(m.send(.stateFetched(card(5, luck: 2))), [.returnToHand, .prompt])
        _ = m.send(.release(vx: 0, vy: 0))
        let second = card(6, rerolled: true)
        XCTAssertEqual(m.send(.receipt(second)), [.settle(second)])
        _ = m.send(.landed); _ = m.send(.bonusesDone)
        XCTAssertEqual(m.send(.verdictDone), [.finish(second)], "只能重掷一次")
    }

    /// 重掷撞上冲突：另一台手机已经认了，照定下来的那张演完，不能一直滚。没定的旧结果，骰子回到手里。
    func testRerollEndsWhenTheResultIsAlreadyFinal() {
        func thrown() -> SRDuelMachine {
            var m = rolling(); for e in [SRDuelEvent.receipt(card(5, luck: 2)), .landed, .bonusesDone, .verdictDone, .reroll, .ready, .release(vx: 0, vy: 0)] { _ = m.send(e) }
            return m
        }
        var final = card(5, luck: 2); final.canReroll = false; final.settled = true
        var a = thrown(); XCTAssertEqual(a.send(.receipt(final)), [.settle(final)])
        var b = thrown(); XCTAssertEqual(b.send(.networkFailed), [.refetchState]); XCTAssertEqual(b.send(.stateFetched(card(5, luck: 2))), [.returnToHand, .prompt])
    }

    /// 正要重掷，另一台手机已经认了：照那一张收场，不再让人扔。
    func testRerollAfterAcceptedElsewhere() {
        var m = rolling(); _ = m.send(.receipt(card(5, luck: 2))); _ = m.send(.landed); _ = m.send(.bonusesDone); _ = m.send(.verdictDone)
        _ = m.send(.reroll); _ = m.send(.ready); _ = m.send(.release(vx: 0, vy: 0))
        var kept = card(5, luck: 2); kept.canReroll = false; kept.settled = true
        XCTAssertEqual(m.send(.receipt(kept)), [.settle(kept)])
        _ = m.send(.landed); _ = m.send(.bonusesDone)
        XCTAssertEqual(m.send(.verdictDone), [.finish(kept)])
    }

    func testNoLuckNoReroll() {
        var m = rolling(luck: 0); _ = m.send(.receipt(card(5))); _ = m.send(.landed); _ = m.send(.bonusesDone)
        XCTAssertEqual(m.send(.verdictDone), [.finish(card(5))])
    }

    func testResumeHalfway() {
        var m = SRDuelMachine(input: input(.mid)); _ = m.send(.stateFetched(card(5, luck: 2)))
        XCTAssertEqual(m.send(.ready), [.ask(luck: 2)])
        let opened = card(14, need: 11, kind: .first)
        m = SRDuelMachine(input: input(.first, need: 11)); _ = m.send(.stateFetched(opened))
        XCTAssertEqual(m.send(.ready), [.openDeal(points: 14, DGStats(hp: 4, stamina: 6, luck: 4))])
    }

    /// 掷完没点「出发」就退出，再进回到分点：不重掷，调过的分法留着；和点数对不上的不用。
    func testResumeKeepsTheSplit() {
        for (split, shown) in [(DGStats(hp: 5, stamina: 8, luck: 1), DGStats(hp: 5, stamina: 8, luck: 1)), (DGStats(hp: 5, stamina: 8, luck: 2), DGStats(hp: 4, stamina: 6, luck: 4))] {
            var how = input(.first); how.split = split
            var m = SRDuelMachine(input: how)
            XCTAssertEqual(m.send(.stateFetched(card(14, need: 11, kind: .first))), [])
            XCTAssertEqual(m.send(.ready), [.openDeal(points: 14, shown)])
            XCTAssertEqual(m.phase, .dealing)
        }
    }

    func testAcceptOffline() {
        var m = rolling(); _ = m.send(.receipt(card(5, luck: 2))); _ = m.send(.landed); _ = m.send(.bonusesDone); _ = m.send(.verdictDone)
        XCTAssertEqual(m.send(.accept), [.acceptResult])
        XCTAssertEqual(m.send(.accept), []); XCTAssertEqual(m.send(.reroll), [])
        XCTAssertEqual(m.send(.networkFailed), [.refetchState])
        XCTAssertEqual(m.send(.networkFailed), [.ask(luck: 2)])
        XCTAssertEqual(m.send(.accept), [.acceptResult])
    }

    func testDealingRefusesBadPointsAndRepeats() {
        var m = SRDuelMachine(input: input(.first, need: 11)); _ = m.send(.stateFetched(card(14, need: 11, kind: .first))); _ = m.send(.ready)
        XCTAssertEqual(m.send(.dealt(DGStats(hp: 0, stamina: 9, luck: 5))), [])
        let good = DGStats(hp: 5, stamina: 8, luck: 1)
        XCTAssertEqual(m.send(.dealt(good)), [.submitDeal(good)])
        XCTAssertEqual(m.send(.dealt(good)), [])
        XCTAssertEqual(m.send(.networkFailed), [.refetchState])
        XCTAssertEqual(m.send(.stateFetched(nil)), [])
        XCTAssertEqual(m.send(.dealt(good)), [.submitDeal(good)], "没存上，能再点")
    }

    /// 服务器收下了：不再是「等着」，按钮、把手跟着收掉。
    func testAcceptedDealStopsWaiting() {
        var m = SRDuelMachine(input: input(.first, need: 11)); _ = m.send(.stateFetched(card(14, need: 11, kind: .first))); _ = m.send(.ready)
        let good = DGStats(hp: 5, stamina: 8, luck: 1)
        _ = m.send(.dealt(good))
        XCTAssertTrue(m.isWaitingForServer)
        guard case .finish(let last)? = m.send(.dealAccepted(good)).first else { return XCTFail("没收场") }
        XCTAssertEqual(last.after, good)
        XCTAssertFalse(m.isWaitingForServer)
        XCTAssertEqual(m.phase, .done)
    }

    func testLeaveAnywhere() {
        var m = SRDuelMachine(input: input(.mid)); XCTAssertEqual(m.send(.leave), [.abandon])
        m = rolling(); XCTAssertEqual(m.send(.leave), [.abandon])
        for late: SRDuelEvent in [.receipt(card(9)), .landed, .networkFailed, .ready, .leave] { XCTAssertEqual(m.send(late), []) }
    }

    // MARK: 时间

    func testTimelineAcrossEverything() {
        for kind in DGRollKind.allCases { for n in 1...20 { for count in 0...10 { for reduced in [false, true] {
            let need = kind == .first ? 11 : kind == .mid ? 16 : 22, bonuses = hearts(kind == .first ? 0 : count), r = card(n, plus: bonuses.count, need: need, kind: kind)
            let t = SRDuelTimeline.make(receipt: r, bonuses: bonuses, need: need, kind: kind, reduced: reduced)
            XCTAssertLessThanOrEqual(t.handoffAt, 2, "\(kind) \(n) \(count)")
            XCTAssertEqual(t.beats.map(\.at), t.beats.map(\.at).sorted())
            XCTAssertLessThanOrEqual(t.beats.last?.at ?? 0, t.handoffAt)
            guard !r.critical else { XCTAssertEqual(t.beats.map(\.beat), [.clear]); continue }
            let arrivals: [Int] = t.beats.compactMap { if case .arrive(_, let total) = $0.beat { total } else { nil } }
            XCTAssertEqual(arrivals.count, bonuses.count, "减弱动态也一颗不少")
            if !bonuses.isEmpty { XCTAssertEqual(arrivals.last, r.total); XCTAssertEqual(arrivals, arrivals.sorted()) }
            XCTAssertEqual(t.leapIndex != nil, r.passed && n < need)
        } } } }
    }

    func testLuckyFaceLeavesBonusesAlone() {
        let r = card(2, plus: 5, luck: 3)
        let t = SRDuelTimeline.make(receipt: r, bonuses: hearts(5), need: 16, kind: .mid, reduced: false)
        XCTAssertEqual(t.beats.map(\.beat), [.gloat, .stare])
        XCTAssertEqual(t.handoffAt, 1.03, accuracy: 0.001)
    }

    /// 网页 dice.js 的 land() 跑出来的，见 vectors/Duel.json：几颗加成、第几毫秒交给输赢。
    func testHandoffMatchesTheWeb() {
        let web: [(DGRollKind, Int, Int, Double)] = [(.first, 20, 0, 180), (.mid, 20, 0, 264), (.end, 20, 0, 424), (.end, 20, 5, 344), (.mid, 11, 5, 1680), (.mid, 14, 5, 1500), (.end, 14, 5, 1012)]
        for (kind, n, count, ms) in web {
            let bonuses = Array((hearts(4) + [DGBonus(id: 9, kind: .side, value: 2, spoken: "")]).prefix(count)), need = kind == .first ? 11 : kind == .mid ? 16 : 22
            let t = SRDuelTimeline.make(receipt: card(n, plus: bonuses.reduce(0) { $0 + $1.value }, need: need, kind: kind), bonuses: bonuses, need: need, kind: kind, reduced: false)
            XCTAssertEqual(t.handoffAt * 1000, ms, accuracy: 0.1, "\(kind) \(n) \(count)")
        }
    }

    func testBonusesFlyInOrder() {
        let mixed = [DGBonus(id: 1, kind: .side, value: 2, spoken: ""), DGBonus(id: 2, kind: .hp, value: 1, spoken: ""), DGBonus(id: 3, kind: .deed, value: 1, spoken: ""), DGBonus(id: 4, kind: .hp, value: 1, spoken: "")]
        XCTAssertEqual(SRDuelTimeline.make(receipt: card(3, plus: 5), bonuses: mixed, need: 16, kind: .end, reduced: false).order.map(\.id), [2, 4, 3, 1])
    }

    func testPathsStartAndEndInPlace() {
        for look in DGLook.allCases { for target in [(120.0, -300.0), (-90, 200), (0, 100), (80, 0)] {
            let a = SRDuelPath.offset(look, t: 0, dx: target.0, dy: target.1), b = SRDuelPath.offset(look, t: 1, dx: target.0, dy: target.1)
            XCTAssertEqual(hypot(a.x, a.y), 0, accuracy: 0.01, "\(look)")
            XCTAssertEqual(b.x, target.0, accuracy: 0.01, "\(look)"); XCTAssertEqual(b.y, target.1, accuracy: 0.01, "\(look)")
        } }
    }

    // MARK: 台词

    func testLinesCarryTheRightPet() {
        for pet in DGPet.allCases { for kind in DGRollKind.allCases {
            let l = SRDuelLines.make(kind: kind, pet: pet, need: 13, lead: kind == .first ? "跟{pet}摇骰子\n决定你的点数" : nil, say: kind == .mid ? "{pet}好像发现了什么" : nil)
            let all = l.lead + [l.say, l.lost, l.deal, l.edge, l.wait, l.ask, l.again, l.give, l.keep, l.none, l.fooled(3), l.share(2)]
            XCTAssertFalse(all.contains { $0.contains("{pet}") })
            for other in DGPet.allCases where other != pet { XCTAssertFalse(all.contains { $0.contains(other.name) }) }
            if kind == .mid { XCTAssertTrue(l.say.hasPrefix(pet.name)) }
        } }
        XCTAssertEqual(SRDuelLines.make(kind: .first, pet: .peng, need: 13, say: "掷到 11 点，带你去看灯。").say, "掷到 13 点，带你去看灯。", "发布者自己写过的照旧，门槛以服务器为准")
        XCTAssertEqual(SRDuelLines.make(kind: .first, pet: .peng, need: 11).lead, ["跟我摇骰子", "决定你的点数"])
        XCTAssertEqual(SRDuelLines.spoken(card(9, plus: 7)), "掷出 9，加成 7，共 16，过了")
        XCTAssertEqual(SRDuelLines.spoken(DGStats(hp: 3, stamina: 7, luck: 2)), "HP 3，体力 7，幸运 2")
    }

    /// 五只宠物的每一句，和小程序 core/pet-words.js 逐字一样；node/Words.mjs 拿那边的原文再对一遍。
    func testEveryPetHasItsOwnWords() {
        let want: [(SRDuelWords, [String])] = [   // 顺序：阿蓬、豆芽、咕嘟、麻薯、绵绵
            (.startPrize, ["掷到 12 就算你赢，赢了有大奖励！", "掷到 12 就算你赢，大奖励我三只眼睛都盯着！", "掷到 12 就算你赢，大奖励我给你照着！", "掷到 12 就算你赢，赢了有大奖励，我不偷吃！", "掷到 12 就算你赢，大奖励我捂得热乎乎的！"]),
            (.startPlain, Array(repeating: "掷到 12 就算你赢！", count: 5)),
            (.midAgain, ["再赢我一次，多给你一段路！", "再赢我一次，我指一段新路给你！", "再赢我一次，我亮着灯多带你走一段！", "再赢我一次，多分你一段路！", "再赢我一次，多陪你走一段路！"]),
            (.midFirst, ["这次赢了我，多给你一段路！", "这次赢了我，我指一段新路给你！", "这次赢了我，我亮着灯多带你走一段！", "这次赢了我，多分你一段路！", "这次赢了我，多陪你走一段路！"]),
            (.startLost, ["没关系，点数照样给你。", "没关系，点数照样给你，我数过了。", "没关系，点数照样给你，拿好。", "没关系，点数照样给你，我没偷吃。", "没关系，点数照样给你，抱一个！"]),
            (.midLost, ["这段路先归我了。", "这段路先归我了，我替你看着。", "这段路先归我了，我去照一照。", "这段路先归我了，我揣好了。", "这段路先归我了，我去滚一圈。"]),
            (.deal, ["挑你的开局点数吧！", "挑你的开局点数吧，我帮你看着！", "挑你的开局点数吧，我给你打灯！", "挑你的开局点数吧，随你分！", "挑你的开局点数吧，慢慢挑！"])]
        XCTAssertEqual(want.map { $0.0 }, SRDuelWords.allCases)
        for (key, lines) in want { XCTAssertEqual(DGPet.allCases.map { key.line($0, need: 12) }, lines, key.rawValue) }
    }

    /// 作者没写时服务器给的那句，一字不差才换成它自己的话；没说赢了有东西就不许诺。
    func testWhichLineOpens() {
        func say(_ kind: DGRollKind, _ given: String?, prize: Bool = false, won: Bool = false) -> String { SRDuelLines.make(kind: kind, pet: .gudu, need: 12, say: given, prize: prize, won: won).say }
        for kind in DGRollKind.allCases { XCTAssertEqual(say(kind, "我自己写的，{pet}在等你"), "我自己写的，咕嘟在等你") }
        for given in [nil, "", " \n", "掷到 12，我给你看样东西。"] {
            XCTAssertEqual(say(.first, given), "掷到 12 就算你赢！")
            XCTAssertEqual(say(.first, given, prize: true), "掷到 12 就算你赢，大奖励我给你照着！")
        }
        XCTAssertEqual(say(.mid, "那边好像有东西，要不要看看？"), "那边好像有东西，要不要看看？")
        XCTAssertEqual(say(.mid, "那边好像有东西，要不要看看？", prize: true), "这次赢了我，我亮着灯多带你走一段！")
        XCTAssertEqual(say(.mid, nil, prize: true, won: true), "再赢我一次，我亮着灯多带你走一段！")
        XCTAssertEqual(say(.end, "最后一次，我陪你掷。"), "这回，我可不让你。")
        XCTAssertEqual(SRDuelLines.make(kind: .end, pet: .peng, need: 22).lost, "", "结尾输了它不说这一句")
    }
}
