import XCTest
@testable import L22StoryRun

/// 和合同一样自己认得重复的假服务器。troubles 依次用在每一次请求上。
private final class SRRunTestServer {
    enum Trouble: CaseIterable { case offline, slow, lostReply, conflict }
    let kind: DGRollKind, need: Int, plus: Int
    var stats: DGStats, faces: [Int], troubles: [Trouble?], saved: DGReceipt?, dealt: DGStats?
    var rolled = 0, burned = 0, written = 0

    init(_ kind: DGRollKind, luck: Int, faces: [Int], plus: Int? = nil, troubles: [Trouble?] = []) {
        self.kind = kind; need = SRRunTestServer.need(kind); self.plus = plus ?? (kind == .first ? 0 : 6)
        stats = DGStats(hp: 3, stamina: 5, luck: luck); self.faces = faces; self.troubles = troubles
    }
    static func need(_ kind: DGRollKind) -> Int { switch kind { case .first: 11; case .mid: 16; case .end: 22 } }

    private func make(luck: Int, previous: DGFirstRoll?) -> DGReceipt {
        let n = faces.removeFirst(), critical = n == 20, lucky = !critical && n <= luck, total = critical || lucky ? n : n + plus
        let passed = critical || lucky || total >= need, again = kind != .first && !passed && luck > 0 && previous == nil
        return DGReceipt(natural: n, total: total, passed: passed, lucky: lucky, critical: critical, rerolled: previous != nil, after: stats, canReroll: again, settled: !again,
                         base: kind == .first ? max(6, n) : 0, extra: kind == .first ? max(0, 6 - n) : 0, previous: previous)
    }
    func roll() { if saved == nil { rolled += 1; saved = make(luck: SRRunSetup.luck(kind: kind, stats: stats), previous: nil) } }
    func reroll() {
        guard let old = saved, old.canReroll else { return }
        burned += 1
        let luck = stats.luck
        stats.luck = 0
        saved = make(luck: 0, previous: DGFirstRoll(natural: old.natural, total: old.total, luck: luck))
    }
    func accept() { if saved?.canReroll == true { written += 1; saved?.canReroll = false; saved?.settled = true } }
    func submit(_ stats: DGStats) { if dealt == nil { written += 1; dealt = stats; saved?.after = stats } }

    /// 问一次以后会发生的事，按先后。late：太久没回时先来的那件；掷骰没有，等到底。
    func answer(late: SRDuelEvent?, change: (SRRunTestServer) -> Void, reply: (SRRunTestServer) -> SRDuelEvent) -> [SRDuelEvent] {
        let trouble = troubles.isEmpty ? nil : troubles.removeFirst()
        if trouble == .offline || trouble == .conflict { return [.networkFailed] }
        change(self)
        if trouble == .lostReply { return [.networkFailed] }
        return trouble == .slow ? [late, reply(self)].compactMap { $0 } : [reply(self)]
    }
}

/// 把一局从头走到尾：导演该做的事都当作马上做完。
private struct SRRunWalk {
    var finished: [DGReceipt] = [], seen: [SRDuelEffect] = [], asks = 0, steps = 0, isLeft = false, phase = SRDuelPhase.enter

    init(_ server: SRRunTestServer, clue: String = "半张船票", again: Bool = true, stopAt: Int = .max, known: DGReceipt? = nil, pet: DGPet = .peng) {
        let input = SRRunSetup.input(pet: pet, kind: server.kind, need: server.need, bonuses: [], stats: server.stats, clue: clue, lines: nil, reduced: false)
        var m = SRDuelMachine(input: input), todo: [SRDuelEvent] = [.ready]
        if let known { _ = m.send(.stateFetched(known)) }
        while steps < 200 {
            if steps >= stopAt, m.phase != .done {
                XCTAssertEqual(m.send(.leave), [.abandon])
                for event in todo + [.ready, .landed, .tap, .networkFailed] { XCTAssertEqual(m.send(event), [], "离开以后不许再动") }
                isLeft = true
                break
            }
            // 没存上，玩家再点一次「出发」。
            if todo.isEmpty, m.phase == .dealing, !m.isWaitingForServer, let r = m.receipt { todo = [.dealt(SRDeal.initial(points: r.base))] }
            guard !todo.isEmpty else { break }
            steps += 1
            for effect in m.send(todo.removeFirst()) {
                seen.append(effect)
                switch effect {
                case .requestRoll: asks += 1; todo += server.answer(late: nil) { $0.roll() } reply: { .receipt($0.saved!) }
                case .requestReroll: asks += 1; todo += server.answer(late: nil) { $0.reroll() } reply: { .receipt($0.saved!) }
                case .acceptResult: asks += 1; todo += server.answer(late: .networkFailed) { $0.accept() } reply: { .receipt($0.saved!) }
                case .submitDeal(let stats): asks += 1; todo += server.answer(late: .networkFailed) { $0.submit(stats) } reply: { .dealAccepted($0.saved!.after) }
                case .refetchState: asks += 1; todo += server.answer(late: .networkFailed) { _ in } reply: { .stateFetched($0.saved) }
                // 每一下都多点一次，多出来的那次不许多问。
                case .prompt: todo += [.grab, .release(vx: 0, vy: -1), .release(vx: 0, vy: -1)]
                case .settle: todo.append(.landed)
                case .addBonuses: todo += [.tap, .bonusesDone]
                case .judge: todo += [.tap, .verdictDone]
                case .ask: todo += again ? [.reroll, .reroll] : [.accept, .accept]
                case .burnLuck: todo.append(.ready)
                case .showClue: todo += [.clueTaken, .clueTaken]
                case .openDeal(_, let stats): todo += [.dealt(stats), .dealt(stats)]
                case .finish(let receipt): finished.append(receipt)
                default: break
                }
            }
        }
        phase = m.phase
    }

    func has(_ match: (SRDuelEffect) -> Bool) -> Bool { seen.contains(where: match) }
}

final class SRRunTests: XCTestCase {
    private struct Story { var name: String, faces: [Int], luck: Int, again = true }
    private let stories = [Story(name: "赢", faces: [15], luck: 0), Story(name: "输", faces: [4], luck: 0), Story(name: "幸运面", faces: [2], luck: 3), Story(name: "20", faces: [20], luck: 2),
                           Story(name: "1", faces: [1], luck: 0), Story(name: "重掷过了", faces: [4, 19], luck: 3), Story(name: "重掷没过", faces: [4, 5], luck: 3),
                           Story(name: "重掷出 20", faces: [4, 20], luck: 1), Story(name: "认了", faces: [4, 19], luck: 3, again: false)]

    private func assertOver(_ walk: SRRunWalk, _ server: SRRunTestServer, _ why: @autoclosure () -> String, line: UInt = #line) {
        guard walk.finished.count == 1, walk.phase == .done, let end = walk.finished.first, let saved = server.saved else { return XCTFail("没走到头 \(why())", line: line) }
        XCTAssertEqual([end.natural, end.total], [saved.natural, saved.total], why(), line: line)
        XCTAssertEqual(end.passed, saved.passed, why(), line: line)
        XCTAssertTrue(server.rolled <= 1 && server.burned <= 1 && server.written <= 1, "多掷了 \(why())", line: line)
    }

    func testEveryStoryRunsToTheEnd() {
        for kind in DGRollKind.allCases { for story in stories { for clue in ["", "半张船票"] {
            let server = SRRunTestServer(kind, luck: story.luck, faces: story.faces), walk = SRRunWalk(server, clue: clue, again: story.again)
            assertOver(walk, server, "\(kind) \(story.name)")
            guard let end = walk.finished.first else { continue }
            let rerolls = kind != .first && story.faces.count > 1 && story.again
            XCTAssertEqual(end.rerolled, rerolls)
            XCTAssertEqual(server.burned, rerolls ? 1 : 0)
            XCTAssertEqual(walk.asks, kind == .first || story.faces.count > 1 ? 2 : 1, "\(kind) \(story.name) 多问了")
            XCTAssertEqual(walk.has { if case .showClue = $0 { true } else { false } }, kind == .first && end.passed && !clue.isEmpty)
            XCTAssertEqual(walk.has { if case .shareLight = $0 { true } else { false } }, kind == .first && end.natural < 6)
            if kind == .first { XCTAssertTrue(SRDeal.isValid(end.after, points: max(6, end.natural))) }
        } } }
    }

    func testEveryFace() {
        for kind in DGRollKind.allCases { for luck in [0, 1, 5] { for n in 1...20 { for again in [true, false] {
            let server = SRRunTestServer(kind, luck: luck, faces: [n, 7])
            assertOver(SRRunWalk(server, again: again), server, "\(kind) \(n) \(luck)")
        } } } }
    }

    /// 断网、超时、回执丢了、两边同时改：出在哪一次请求、连着出几次，都走得到头，也不多掷。
    func testTroubleAnywhere() {
        let next: [SRRunTestServer.Trouble?] = [nil, .offline, .slow, .lostReply, .conflict]
        for kind in DGRollKind.allCases { for story in stories { for at in 0..<6 { for a in SRRunTestServer.Trouble.allCases { for b in next {
            let quiet = [SRRunTestServer.Trouble?](repeating: nil, count: at), server = SRRunTestServer(kind, luck: story.luck, faces: story.faces, troubles: quiet + [a, b])
            assertOver(SRRunWalk(server, again: story.again), server, "\(kind) \(story.name) 第 \(at) 次 \(a)")
        } } } } }
    }

    /// 任何一步离开都收得干净；回来以后服务器有结果就直接演，结果不变。
    func testLeaveAndComeBack() {
        for kind in DGRollKind.allCases { for story in stories { for trouble in [nil, SRRunTestServer.Trouble.lostReply, .slow] { for told in [true, false] { for step in 0..<40 {
            let server = SRRunTestServer(kind, luck: story.luck, faces: story.faces, troubles: [trouble]), first = SRRunWalk(server, again: story.again, stopAt: step)
            guard first.isLeft else { break }
            XCTAssertTrue(first.finished.isEmpty)
            let old = server.saved
            server.troubles = []
            let back = SRRunWalk(server, again: story.again, known: told ? old : nil)
            assertOver(back, server, "\(kind) \(story.name) 第 \(step) 步离开")
            guard let old, !old.canReroll else { continue }
            XCTAssertEqual(back.finished.first?.natural, old.natural)
            if told { XCTAssertFalse(back.seen.contains(.requestRoll), "有结果还去掷") }
        } } } } }
    }

    // MARK: 时间账

    private let gifts = (0..<4).map { DGBonus(id: $0, kind: .hp, value: 1, spoken: "") } + [DGBonus(id: 9, kind: .side, value: 2, spoken: "")]

    /// 网页真的掷一次量出来的，见 vectors/Run.json：算加成几毫秒、比出高下几毫秒。
    func testLedgerMatchesTheWeb() {
        let web: [(DGRollKind, Int, Int, Double, Double)] = [
            (.mid, 4, 0, 765, 1727), (.mid, 2, 3, 1039, 2494), (.mid, 11, 0, 1713, 2052), (.mid, 15, 0, 1311, 1590), (.mid, 20, 0, 298, 2413), (.end, 14, 0, 1053, 2797),
            (.end, 5, 0, 747, 2693), (.end, 12, 0, 747, 2797), (.end, 20, 0, 353, 3125), (.first, 15, 0, 182, 2086), (.first, 3, 0, 188, 2161), (.first, 20, 0, 189, 2741)]
        for (kind, n, luck, before, play) in web {
            let server = SRRunTestServer(kind, luck: luck, faces: [n]), bonuses = kind == .first ? [] : gifts
            server.roll()
            let receipt = server.saved!, line = SRDuelTimeline.make(receipt: receipt, bonuses: bonuses, need: server.need, kind: kind, reduced: false)
            let all = SRRunLedger.untilVerdict(receipt: receipt, bonuses: bonuses, need: server.need, kind: kind, reduced: false), late = line.handoffAt * 1000 - before
            XCTAssertLessThanOrEqual(late, kind == .first && n == 20 ? 80 : 0, "\(kind) \(n) 慢了")
            XCTAssertGreaterThanOrEqual(late, -100, "\(kind) \(n) 快了")
            XCTAssertEqual((all - line.handoffAt) * 1000, max(play, SRWinWord.least * 1000), accuracy: 50, "\(kind) \(n)")
        }
        XCTAssertEqual(DGRollKind.allCases.map { SRRunLedger.untilReady($0, fromStory: true) }.map { ($0 * 100).rounded() }, [138, 69, 116])
        XCTAssertEqual(SRRunLedger.untilReady(.first, fromStory: false), 0.78)
        XCTAssertEqual(SRRunLedger.untilGone(.first), 0.72, accuracy: 1e-9)
        XCTAssertEqual(SRRunLedger.untilGone(.mid), 0.46)
    }

    func testVerdictWithinFourSeconds() {
        for kind in DGRollKind.allCases { for hearts in 0...5 { for deeds in 0...3 { for extra in [false, true] { for n in 1...20 { for luck in [0, 1, 5] { for reduced in [false, true] {
            var bonuses: [DGBonus] = []
            if kind != .first {
                bonuses = (0..<hearts).map { DGBonus(id: $0, kind: .hp, value: 1, spoken: "") } + (0..<deeds).map { DGBonus(id: 10 + $0, kind: .deed, value: 1, spoken: "") }
                if extra { bonuses.append(DGBonus(id: 20, kind: kind == .mid ? .clue : .side, value: 2, spoken: "")) }
            }
            let server = SRRunTestServer(kind, luck: luck, faces: [n], plus: bonuses.reduce(0) { $0 + $1.value })
            server.roll()
            XCTAssertLessThanOrEqual(SRRunLedger.untilVerdict(receipt: server.saved!, bonuses: bonuses, need: server.need, kind: kind, reduced: reduced), 4, "\(kind) \(n)")
        } } } } } } }
    }

    // MARK: 开场以前算好的

    func testSetup() {
        let stats = DGStats(hp: 4, stamina: 6, luck: 4)
        XCTAssertEqual(DGRollKind.allCases.map { SRRunSetup.luck(kind: $0, stats: stats) }, [0, 4, 4])
        XCTAssertEqual(SRRunSetup.luck(kind: .mid, stats: DGStats(hp: 1, stamina: 1, luck: 9)), 5)
        for kind in DGRollKind.allCases {
            let input = SRRunSetup.input(pet: .mian, kind: kind, need: 13, bonuses: gifts, stats: stats, clue: " 半张船票\n", lines: nil, reduced: false)
            XCTAssertEqual(input.bonuses.isEmpty, kind == .first)
            XCTAssertEqual(input.clue, "半张船票", "路上那张小纸条也要写着它")
        }
        let camera = DGCamera(width: 390, height: 844)
        XCTAssertEqual(SRRunSetup.petTall(kind: .mid, camera: camera), 12.049, accuracy: 0.001)
        XCTAssertEqual(SRRunSetup.petTall(kind: .end, camera: camera), 13.215, accuracy: 0.001)
        // 屏高一点就大一点，矮就小：大小跟着屏高走
        XCTAssertEqual(SRRunSetup.petTall(kind: .mid, camera: DGCamera(width: 402, height: 874)), 11.763, accuracy: 0.001)
        for (y, want) in [(704.0, 731.0), (1200, 780), (-300, 200)] {
            let p = SRRunSetup.endOrigin(x: 24, y: y, width: 342, height: 54, screenHeight: 844)
            XCTAssertEqual([p.x, p.y, p.width], [195, want, 46])
        }
    }

    func testDropLandsOnTime() {
        XCTAssertEqual(SRRunDrop.at(0), 7); XCTAssertEqual(SRRunDrop.at(1), 0); XCTAssertEqual(SRRunDrop.at(2), 0)
        for i in 0..<10 { XCTAssertGreaterThan(SRRunDrop.at(Double(i) / 10), SRRunDrop.at(Double(i + 1) / 10)) }
    }

    func testMarkAfterwards() {
        func receipt(_ n: Int, passed: Bool, lucky: Bool = false) -> DGReceipt {
            DGReceipt(natural: n, total: n, passed: passed, lucky: lucky, critical: n == 20, rerolled: false, after: DGStats(hp: 1, stamina: 1, luck: 0))
        }
        XCTAssertEqual(SRRunMarkState.mark(receipt(2, passed: true, lucky: true)), .lucky(2))
        XCTAssertEqual(SRRunMarkState.mark(receipt(20, passed: true)), .passed(20))
        XCTAssertEqual(SRRunMarkState.mark(receipt(9, passed: false)), .failed(9))
    }

    func testEveryPetKeepsItsOwnName() {
        for pet in DGPet.allCases { for kind in DGRollKind.allCases {
            let lines = SRDuelLines.make(kind: kind, pet: pet, need: 11, lead: "跟{pet}摇骰子", say: "{pet}在等你")
            let input = SRRunSetup.input(pet: pet, kind: kind, need: 11, bonuses: [], stats: DGStats(hp: 1, stamina: 1, luck: 0), clue: "", lines: lines, reduced: false)
            XCTAssertEqual(input.pet, pet)
            XCTAssertTrue(input.lines.say.hasPrefix(pet.name))
            let draft = SRRunSetup.input(pet: pet, kind: kind, need: 11, bonuses: [], stats: input.stats, clue: "", lines: nil, reduced: false).lines
            let all = input.lines.lead + [input.lines.say, input.lines.lost, input.lines.deal, draft.say, draft.lost, draft.deal, draft.edge, draft.wait, draft.ask, draft.again, draft.give, draft.keep, draft.none]
            for other in DGPet.allCases where other != pet { XCTAssertFalse(all.contains { $0.contains(other.name) }, "\(pet) 说成了 \(other)") }
        } }
    }
}
