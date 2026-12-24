#if canImport(UIKit)
import Combine
import QuartzCore
import SwiftUI

/// 掷骰这一场的导演：收 SRDuelMachine 的吩咐，指挥骰子、宠物、镜头、震动，把演完了的事送回去。
/// 点数、输赢、三个数都从服务器来，这里一个都不算。
@MainActor final class SRDuelDirector: ObservableObject {
    /// 加成那一排：平常、落在幸运面时压暗、收起来。
    enum Row: Equatable { case shown, hushed, gone }
    struct Paper: Equatable {
        var text: String, x = 0.0, y = 0.0, scale = 1.0, scaleY = 1.0, tilt = 0.0, degrees = 0.0
        var isVisible = false, isMine = false
    }
    struct Deal: Equatable {
        /// counted：光点还在落的时候三个数各数到几，落完是 nil。canGo：「出发」出来了没有。held：正拎着哪个把手。
        var stats: DGStats, bar: SRDuelBar, counted: DGStats?, canGo = false, held: Int? = nil
        var isReady: Bool { counted == nil }
    }

    let input: SRDuelInput, ink: SRDuelInk, skin: SRDieSkin
    /// 飞进去的先后，也是摆出来的先后。
    let bonuses: [DGBonus]
    let scene: SRDuelSceneModel, flights: SRDuelFlightModel, grains = SRDuelGrainModel()
    let clock = SRDuelClock()
    let die: SRDuelDie, pet: DGPetHandle
    let rival: SRDuelRival?, verdict: SRDuelVerdict?
    private let server: SRDuelServer
    weak var feel: DGFeelSink?

    /// 镜头每动一下都叫一次，骰子那块画布照着改。
    var onCamera: (DGCamera) -> Void = { _ in }
    /// 拎着骰子的时候关掉左边缘返回。
    var onHold: (Bool) -> Void = { _ in }
    /// 结果交回故事，这一刻故事那一页可以立起来了；这一场还要再淡四成多秒，全收干净叫 onGone。
    var onFinish: (DGReceipt) -> Void = { _ in }
    var onGone: () -> Void = {}
    /// 分法拨了一格。
    var onSplit: (DGStats) -> Void = { _ in }
    /// 玩到一半按了返回：这一刻故事那一页可以立起来，骰子正往回飞；全收干净同样叫 onGone。没有结果要交。
    var onBack: () -> Void = {}
    private var isRetreating = false

    @Published private(set) var phase = SRDuelPhase.enter
    /// 等服务器。
    @Published private(set) var isBusy = false
    @Published private(set) var isHeld = false
    /// 它正在问你：箭头先收着，等你看完，或者点一下、拎起来才出来。
    @Published private(set) var isAsking = false
    private var asked = 0
    @Published private(set) var row = Row.shown
    @Published private(set) var isLeadGone = false
    /// 手里几颗幸运；有值就是在问要不要重掷。
    @Published private(set) var askLuck: Int?
    @Published var paper: Paper?
    @Published var deal: Deal?
    @Published private(set) var isOut = false
    /// 示范走到第几秒；nil 是没在示范。
    @Published private(set) var hint: Double?

    /// 界面量好以后告诉导演，都是整屏坐标。
    var pieceFrames: [Int: CGRect] = [:], starFrames: [Int: CGRect] = [:]
    /// 这台手机有没有动作传感器；读不读得到。
    var hasSensor = false
    var canShake = false { didSet { if canShake != oldValue { guide.canShake = canShake; showGuide() } } }
    /// 底下那一句引导，单独放：示范晃的时候每帧都变，别的不跟着重算。
    let guideShown = SRDuelGuideModel()
    private var guide: SRDuelGuide
    /// 真轮到你了：骰子回到手边、站稳了才算。
    private var isMyTurn = false
    var barFrame = CGRect.zero, paperSize = CGSize.zero, bottomInset = 0.0

    private var machine: SRDuelMachine
    private let origin: (x: Double, y: Double, width: Double)?, known: DGReceipt?
    private(set) var isOver = false
    private var isStarted = false, hasPrompted = false, isFreshlyBurnt = false, throwWaits = false
    /// 正在摇手机：骰子是它拎着的，手指这时候不算。值是拎在屏幕上哪里。
    private var wave: SRDuelPoint?
    private var network: Task<Void, Never>?, timer: Task<Void, Never>?, acts: [Task<Void, Never>] = [], request = 0

    // 镜头要去的地方；两颗骰子肚子里的光现在多亮、要去多亮。
    private var push = 0.0, pan = 0.0, heat = 0.1, heatGoal = 0.1, foe = 0.0, foeGoal = 0.0, heatClock = 0.0
    // 宠物的站姿：拔高（正）缩（负）、歪，眼睛盯着骰子没有，正做着别的事到什么时候。
    private var stretch = 0.0, leaning = 0.0, isWatching = false, petBusyUntil = 0.0, seen = ""
    private var rollStart = 0.0, shuffleAt = 0.0, swing = 0.0, stepsLeft = false, tauntAt = Double.infinity, taunt = 0
    /// 骰子和宠物的光交给输赢那一层了。
    private var isHandedOver = false
    /// 结果没到，它正走过去要拨那颗骰子。眼睛抬多高：骰子飞过它头顶时跟着拔高。
    private var isReaching = false, lookUp = 0.0
    /// 松手那一刻的光。
    private var carriedHeat: Double?
    /// 点了「认了」，它正说着最后那一句；从什么时候开始说的，至少留多久。
    private var hasAccepted = false, saidAt = 0.0
    private static let readable = 1.2
    /// 宠物该站的地方。人还没走到就又往前挪一点时，从这儿接着算。
    var post: DGGround
    /// 手指按在离把手中心多远的地方。
    var grip = 0.0
    /// 什么时候按的「出发」。
    var setOffAt: Double?
    /// 靠加成越过门槛的那一把。
    private(set) var leaped = false
    private var landedAt = 0.0, askRun = 0, loose = 0, nudge = DGNudge()

    /// origin：故事里那颗骰子（中心、多宽），整屏坐标。known：上次走到一半，服务器上已经有的结果。
    init(input: SRDuelInput, look: DGLook, palette: DGPalette, camera: DGCamera, server: SRDuelServer, die: SRDuelDie, rival: SRDuelRival?,
         pet: DGPetHandle, verdict: SRDuelVerdict?, feel: DGFeelSink?, origin: (x: Double, y: Double, width: Double)? = nil, known: DGReceipt? = nil) {
        self.input = input
        ink = .make(look: look, palette: palette); skin = .make(look: look, palette: palette)
        bonuses = input.bonuses.enumerated().sorted { ($0.element.kind.rank, $0.offset) < ($1.element.kind.rank, $1.offset) }.map(\.element)
        self.server = server; self.die = die; self.rival = rival; self.pet = pet; self.verdict = verdict; self.feel = feel
        self.origin = origin; self.known = known; post = SRDuelLayout.home(camera)
        machine = SRDuelMachine(input: input)
        guide = SRDuelGuide(canShake: false, isOpen: input.kind != .first)
        scene = SRDuelSceneModel(SRDuelScene(camera: camera, light: SRGroundLight(die: nil, pet: pet.spot)))
        flights = SRDuelFlightModel(count: input.bonuses.count)
    }

    var camera: DGCamera { scene.value.camera }
    var look: DGLook { ink.look }
    var home: DGGround { SRDuelLayout.home(camera) }
    /// 正在演的那张回执。
    var shownReceipt: DGReceipt? { machine.receipt }
    private var plus: Int { bonuses.reduce(0) { $0 + $1.value } }
    /// 把手现在能不能拨、「出发」能不能按：交出去以后都收起来，没交成再还回来。
    var canDeal: Bool { phase == .dealing && !isBusy && deal?.isReady == true }
    /// 骰子这一层现在能不能摸。
    var canTouchDie: Bool { !isRetreating && (phase == .waiting || phase == .spent || phase == .asking && !isBusy) }
    /// 整块画面点一下就赶路。
    var canHurry: Bool { [.rolling, .summing, .judging, .clue, .dealing].contains(phase) }

    // MARK: 进、出

    /// 界面第一次量出大小时叫。
    func enter(reduced: Bool) {
        guard !isStarted, !isOver else { return }
        isStarted = true
        clock.reduced = reduced || input.reduced
        clock.onFrame = { [weak self] dt in self?.frame(dt) }
        clock.start()
        die.onBeat = { [weak self] beat in self?.dieBeat(beat) }
        die.inviting = false
        petPlay(.idle)
        pet.walk(to: home, speed: 40)
        if known == nil { giveWay(); var near = camera; near.push = push; show(near) }
        if !isCovered { readLead() }
        if ink.look == .survival, !clock.reduced {
            later(SRGroundFold.fallDuration * SRGroundFold.landing) { me in
                me.scene.value.light.pageLanded(now: CACurrentMediaTime()); me.buzz(web: .stageLand)
            }
        }
        if let known { _ = machine.send(.stateFetched(known)); return resume(known) }
        if input.kind == .end, !clock.reduced {   // 结尾它先一屁股坐下来，把自己那颗震亮
            later(0.33) { me in   // 和 Run/ 里它落下来那一段同时开始数，要晚一起晚
                me.buzz(web: .sitDown); me.dust(at: me.pet.spot, 7); me.pet.squash(-9); me.rival?.hop(12); me.foeGoal = 1
                me.later(0.42) { $0.foeGoal = 0.8 }
            }
        } else { foeGoal = 0.8 }
        if let origin { later(SRDuelLayout.enterLag + (input.kind == .end ? 0.42 : 0)) { $0.arrive(from: origin) } } else {
            die.appear(falling: true)
            later(SRDuelLayout.enterLag + readyDelay) { $0.greet() }
        }
    }

    /// 开局那两行大字读完了退下去，换成怎么掷。
    private func readLead() {
        guard input.kind == .first, !input.lines.lead.isEmpty else { guide.isOpen = true; return }
        clock.after(SRDuelGuide.reading(input.lines.lead, reduced: clock.reduced), exact: true) { [weak self] in
            guard let self, !isOver else { return }
            isLeadGone = true
            clock.after(SRDuelGuide.yield, exact: true) { [weak self] in self?.guide.isOpen = true }
        }
    }

    /// 上面还盖着进场：它张着手等，露出来才开口，两行大字也从这时候算起。
    var isCovered = false {
        didSet {
            guard !isCovered, oldValue else { return }
            if isStarted, !isOver { readLead() }
            if isGreeting { isGreeting = false; send(.ready) }
        }
    }
    private var isGreeting = false
    private func greet() {
        guard isCovered else { return send(.ready) }
        isGreeting = true
        petHold(.talk, 0)
    }

    /// 转屏、分屏。
    func resize(width: Double, height: Double) {
        guard width != camera.width || height != camera.height else { return }
        var next = DGCamera(width: width, height: height)
        next.push = camera.push; next.pan = camera.pan
        show(next)
        if phase == .enter && known == nil || phase == .waiting { giveWay() }
        guard isStarted, !isOver, phase == .waiting || phase == .asking else { return }
        go(to: home, speed: 9)
    }

    func setReduced(_ on: Bool) { clock.reduced = on || input.reduced }

    /// 中途离开：任务、钟、手势全部放开，没有人被挂住。
    func leave() {
        guard !isOver else { return }
        _ = machine.send(.leave)
        teardown()
    }

    /// 玩到一半按返回：进来那一下倒着放，骰子缩回故事里那个字后面。掷到一半的服务器记着，下次进来接着；
    /// 结果已经定死了就照算，直接交回故事。home 是故事里那颗现在在哪儿，没有就只淡掉。
    func retreat(to home: (x: Double, y: Double, width: Double)?) {
        guard isStarted, !isOver, !isOut, !isRetreating else { return }
        let settled = machine.receipt.flatMap { input.kind != .first && $0.settled && !$0.canReroll ? $0 : nil }
        isRetreating = true
        network = nil   // 已经问出去的不掐断：它算不算数由服务器说，下次进来看得见
        timer?.cancel()
        acts.forEach { $0.cancel() }
        everyFrame = nil; die.onBeat = nil; hint = nil
        isMyTurn = false; guide.hide(); showGuide()
        verdict?.leave()
        wave = nil
        if isHeld { isHeld = false; onHold(false) }
        speak(nil)
        let at = die.onScreen, wide = camera.width, seconds = clock.reduced ? 0 : 0.46
        die.hide()
        if let home, !clock.reduced, at.radius > 0, grains.value?.isBroken != true {
            let state: SRDieMark.State = settled.map { $0.lucky ? .lucky($0.total) : $0.passed ? .passed($0.total) : .failed($0.total) } ?? .waiting
            clock.tween(SRRunLedger.flyBack, { [weak self] u in
                let p = SRDuelLayout.depart(u, from: at, to: home, wide: wide)
                self?.flights.chip = .init(x: p.x, y: p.y, scale: p.scale, degrees: p.degrees, state: state)
            }, done: { [weak self] in self?.flights.chip = nil })
        }
        isOut = true
        if let settled { onFinish(settled) } else { onBack() }
        clock.after(seconds, exact: true) { [weak self] in
            guard let self, !isOver else { return }
            teardown()
            onGone()
        }
    }

    private func teardown() {
        isOver = true
        request += 1
        network?.cancel(); timer?.cancel()
        acts.forEach { $0.cancel() }
        acts.removeAll()
        clock.stop()
        everyFrame = nil
        die.onBeat = nil
        pet.say(nil, duration: nil)
        verdict?.leave()
        flights.clear()
        if isHeld { isHeld = false; onHold(false) }
    }

    private var readyDelay: Double { switch input.kind { case .first: 0.78; case .mid: 0.09; case .end: 0.14 } }

    /// 从故事里那个字后面飞过来。
    private func arrive(from: (x: Double, y: Double, width: Double)) {
        let goal = die.onScreen
        clock.tween(0.6, { [weak self] u in
            guard let self else { return }
            // 镜头还没收好，骰子这时还低一点，落在它那儿才接得上。
            let p = SRDuelLayout.arrive(u, from: from, to: (goal.x, goal.y + SRDuelLayout.entryDrop(scene.value.entry, height: camera.height)))
            flights.chip = .init(x: p.x, y: p.y, scale: p.scale, degrees: p.degrees, state: .waiting)
        }, done: { [weak self] in
            guard let self else { return }
            flights.chip = nil
            die.appear(falling: false)
            buzz(web: input.kind == .end ? .arriveEnd : .arrive)
            flinch(input.kind == .end ? 1 : 0.6)
            later(readyDelay) { $0.send(.ready) }
        })
    }

    /// 上次已经掷过了：骰子直接停在那个数上，接着往下问。
    private func resume(_ receipt: DGReceipt) {
        foeGoal = 0.8; isLeadGone = true
        die.appear(falling: false)
        act { me in
            await me.die.settle(on: receipt.natural, tense: 0)
            guard !me.isOver else { return }
            if receipt.total != receipt.natural { me.die.setFace(String(receipt.total)) }
            for i in me.flights.pieces.indices where !receipt.critical && !receipt.lucky { me.flights.pieces[i].isUsed = true }
            if receipt.critical || receipt.lucky { me.row = .gone }
            me.send(.ready)
        }
        later(0.03) { $0.die.skip() }
    }

    // MARK: 手

    /// 骰子那一层报上来：拎起来了、放下了。
    func held(_ on: Bool) {
        guard isHeld != on, !isOver, !isRetreating else { return }
        isHeld = on
        onHold(on)
        if on { send(.grab) } else if phase == .waiting {
            die.inviting = true; homeward(4)
            // 先当成放回去了：眼睛挪开、光暗下来。要是其实扔出去了，tossed 马上把光还回来。
            unwatch()
            carriedHeat = heatGoal
            heatGoal = 0.1
        }
    }

    /// 松手扔出去了；骰子已经在滚。
    func tossed() {
        // 从「再掷」那一屏直接拎起来扔的：幸运还没烧完，等烧完再去问。
        if phase == .spent { throwWaits = true; return }
        if let carriedHeat { heatGoal = carriedHeat }
        carriedHeat = nil
        send(.release(vx: 0, vy: 0))
    }

    /// 现在能不能掷：轮到你、手里没拎着、骰子也站稳了。
    private var canThrow: Bool {
        phase == .waiting && !isHeld && !isBusy && !isOver && !isRetreating && (die as? any SRDuelShakenDie)?.canBeThrown != false
    }
    /// 现在摇手机算不算：能掷，或者骰子正是摇起来的。手指按着的时候不算。
    var canHearShake: Bool { wave != nil ? isHeld && phase == .waiting && !isOver && !isRetreating : canThrow }
    /// 没到掷的力气：灯跟着晃一下。
    func slosh(x: Double, y: Double) { (die as? any SRDuelShakenDie)?.slosh(x: x, y: y) }

    /// 摇手机：拎起来、跟着晃、停手掷出去，走的都是手指那一套，点数还是服务器定。
    func shaken(_ heard: SRDuelShakeRule.Heard) {
        guard canHearShake else { return }
        switch heard {
        case .begin(let x, let y):
            guard wave == nil else { return }
            let at = die.onScreen
            die.grab()
            die.carry(to: at.x, at.y)
            wave = (at.x, at.y - SRDuelShakeRule.lift)
            held(true)
            swayDie(x, y)
        case .move(let x, let y): swayDie(x, y)
        case .end: shakeStopped()
        case .toss(let v):
            guard wave != nil else { return }
            wave = nil
            held(false)
            if let carriedHeat { heatGoal = carriedHeat }
            carriedHeat = nil
            send(.release(vx: v.x, vy: v.y))
        }
    }
    /// 手里那颗跟着晃：手停了它就回到拎着的地方。减弱动态只拎着，不晃。
    private func swayDie(_ x: Double, _ y: Double) {
        guard let wave else { return }
        let to = clock.reduced ? wave : SRDuelShakeRule.swayed(x: x, y: y, from: wave)
        die.carry(to: to.x, to.y)
    }
    /// 没摇够就停了，或者摇到一半切后台、按返回：骰子放回手边，什么都不发。
    func shakeStopped() {
        guard wave != nil else { return }
        wave = nil
        guard isHeld, !isOver, !isRetreating else { return }
        (die as? any SRDuelShakenDie)?.putDown()
        held(false)
    }

    /// 系统自己认的「摇一摇」只要一下就报，走着路也会报：读得到动作的手机不听它，只给模拟器用。
    func shakenOutside() {
        guard !hasSensor else { return }
        throwByButton()
    }

    /// 要不要听摇手机：轮到你掷才听，掷出去就关。
    var wantsShake: Bool { phase == .waiting && !isOut && !isOver && !isRetreating }

    /// 旁白的「掷」：替玩家扔一下。
    func throwByButton() {
        guard canThrow else { return }
        isAsking = false
        buzz(.tap)
        send(.release(vx: 0.15, vy: -1.3))
    }

    func tap() {
        if isAsking { return heard() }
        guard canHurry else { return }
        if phase == .clue || phase == .dealing { if clock.isBusy || grains.value?.isPouring == true { clock.hurry() } } else { send(.tap) }
    }
    func acceptTapped() {
        guard !isBusy else { return }
        buzz(.tap)
        send(.accept)
        // 问完了，它才说「归我了」。
        guard phase == .asking, !input.lines.lost.isEmpty else { return }
        hasAccepted = true; saidAt = clock.now
        speak(input.lines.lost, nil)
        petPlay(.talk)
    }
    func rerollTapped() { guard !isBusy else { return }; send(.reroll) }

    // MARK: 往下走

    func send(_ event: SRDuelEvent) {
        guard !isOver, !isRetreating else { return }
        let effects = machine.send(event)
        if phase != machine.phase { phase = machine.phase; nudge.reset(); hint = nil }
        if isBusy != machine.isWaitingForServer { isBusy = machine.isWaitingForServer }
        perform(effects[...])
    }

    private func perform(_ effects: ArraySlice<SRDuelEffect>) {
        var rest = effects
        while let effect = rest.popFirst() {
            let tail = rest
            switch effect {
            case .requestRoll: ask(limit: SRDieMotion.patience, late: .rollTimedOut) { .receipt(try await $0.roll()) }
            case .requestReroll: ask(limit: SRDieMotion.patience, late: .rollTimedOut) { .receipt(try await $0.reroll()) }
            case .acceptResult: ask(limit: 8, late: .networkFailed) { .receipt(try await $0.accept()) }
            case .submitDeal(let stats): ask(limit: 8, late: .networkFailed) { .dealAccepted(try await $0.submit(stats)) }
            case .refetchState:   // 正滚着就只等到够 SRDieMotion.patience 秒为止，不从头再等
                ask(limit: phase == .rolling ? max(0.1, min(4, SRDieMotion.patience - (clock.now - rollStart))) : 4, late: .networkFailed) { .stateFetched(try await $0.current()) }

            case .prompt: prompt()
            case .hold: lift()
            case .toss(let x, let y): thrown(x, y)
            case .settle(let receipt): settle(receipt)
            case .returnToHand:   // 没掷成：骰子回到手里，宠物凑近看一眼，再请你扔
                guide.isRetry = true; isReaching = false
                petPlay(.sniff, 1.3)
                act { me in
                    await me.die.returnToHand()
                    if !me.isOver { UIAccessibility.post(notification: .announcement, argument: SRDuelGuide.again); me.perform(tail) }
                }
                return
            case .hurry:
                if phase == .rolling { die.skip() }
                if phase == .judging { verdict?.hurry() }
                clock.hurry()
            case .addBonuses(let receipt): addBonuses(receipt)
            case .judge(let receipt): judge(receipt)
            case .ask(let luck):
                hasAccepted = false
                askAgain(luck)
            case .burnLuck(let luck): burn(luck)

            case .showClue(let text): showClue(text)
            case .tuckClue: takeBack(); tuckClue { $0.perform(tail) }; return
            case .consoleNoClue:
                takeBack()
                speak(input.lines.none, 1.5)
                later(0.7) { $0.perform(tail) }
                return
            case .shareLight(let points): takeBack(); share(points) { $0.perform(tail) }; return
            case .openDeal(let points, let stats):
                takeBack()
                // 过了、又没有线索可拿：停一口气再分点。
                if paper == nil, let receipt = shownReceipt, receipt.passed, receipt.extra == 0 { later(0.12) { $0.openDeal(points: points, stats: stats) } } else { openDeal(points: points, stats: stats) }
            case .finish(let receipt): finish(receipt)
            case .abandon: teardown()
            }
        }
    }

    /// 问一次服务器。回来得晚的不作废：骰子还在滚、或者已经还到手里，它仍然是这一掷的结果。
    private func ask(limit: Double, late: SRDuelEvent, _ call: @escaping @MainActor (SRDuelServer) async throws -> SRDuelEvent) {
        request += 1
        let mine = request, server = self.server
        let old = network
        timer?.cancel()
        network = Task { [weak self] in
            var event = SRDuelEvent.networkFailed
            do { event = try await call(server) } catch {}
            guard !Task.isCancelled, let self, !self.isOver else { return }
            // 上一问的「还没结果」晚到了，说的不是正在滚的这一把，不理它。
            let isEmpty = event == .networkFailed || event == .stateFetched(nil)
            guard mine == self.request || !isEmpty && (self.phase == .rolling || self.phase == .waiting) else { return }
            if mine == self.request { self.timer?.cancel() }
            self.send(event)
        }
        if let old { acts.append(old) }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(limit))
            guard !Task.isCancelled, let self, mine == self.request else { return }
            self.send(late)
        }
    }

    // MARK: 等你扔

    /// 等你掷的时候，加成那一排挪到引导上面，镜头退一点给它让地方。
    private func giveWay() { push = pieces.isEmpty ? 0 : -SRDuelRowRule.shy(camera: camera, bottom: bottomInset) }

    private func prompt() {
        clock.calm()
        pan = 0
        giveWay()
        isMyTurn = true
        die.inviting = true
        tauntAt = clock.now + 2
        heatGoal = max(heatGoal, 0.1)
        if isFreshlyBurnt { isFreshlyBurnt = false; return }   // 「还来？」还没说完，不抢它的话
        speak(input.lines.say, nil)
        petPlay(.talk, 1.3)
        if input.kind != .first {
            isAsking = true; asked += 1
            later(1.3 + Double(input.lines.say.count) * 0.12) { [turn = asked] me in if me.asked == turn { me.heard() } }
        }
        // 幸运是哪几面，先转过来给你看。
        if input.kind != .first, !hasPrompted, input.stats.luck > 0 { turnDie(input.stats.luck, 0.46) }
        hasPrompted = true
    }

    private func heard() {
        guard isAsking else { return }
        isAsking = false
        if phase == .waiting, !isHeld { speak(nil) }
    }

    private func lift() {
        isAsking = false
        isLeadGone = true   // 手一按上，两行大字和引导马上退
        guide.touch(byShake: wave != nil)
        die.inviting = false
        speak(nil)
        petPlay(.idle)
        watch()
        step(-1.6, speed: 4)
        stretch = -0.06
    }

    private func thrown(_ x: Double, _ y: Double) {
        isAsking = false
        clock.calm()
        die.inviting = false
        isLeadGone = true
        isMyTurn = false; guide.isOpen = true; guide.isRetry = false; guide.hide(); showGuide()
        push = 0
        speak(nil)
        rollStart = clock.now; shuffleAt = 0; isReaching = false
        // 滚的时候里面的光停在松手那一刻：摇得越凶，飞出去越亮。
        die.setHeat(heat)
        die.toss(velocityX: x, velocityY: y)   // 手里扔出来的已经在飞了，这一句不起作用
        petPlay(.idle)
        watch()
        step(-1.6, speed: 5)
        stretch = 0.04
        foeGoal = 0.45
    }

    /// 骰子立着转、结果还没到：它走过去，再过 left 秒骰子要倒，伸手正好碰到。给力的是骰子那边，碰到的那一刻叫 flick。
    private func reach(_ left: Double) {
        guard phase == .rolling, !clock.rushing, !clock.reduced, let spot = dieSpot else { return }
        isReaching = true
        leaning = 0; stretch = 0
        let wind = 0.24   // 「戳」那个动作从抬手到身子探到头用这么久（18 帧一秒的第 4、5 帧）
        petPlay(.walkf, max(0.1, left - wind))
        // 站在骰子后面一点、偏左，手够得着，也不挡它。
        go(to: DGGround(distance: spot.distance + 3.4, x: spot.x - 2.6), speed: 5)
        later(max(0, left - wind)) { me in
            guard me.isReaching, me.phase == .rolling else { return }
            // 身子跟着往前一探，看得出是它给的力。
            me.petPlay(.poke, 0.8)
            me.go(to: DGGround(distance: spot.distance + 2.2, x: spot.x - 1.8), speed: 9)
        }
    }
    /// 正要拨，结果到了：收手，退回去接着看。
    private func withdraw() {
        guard isReaching else { return }
        isReaching = false
        watch()
        petBusyUntil = 0
        step(-1.6, speed: 5)
    }

    private func settle(_ receipt: DGReceipt) {
        withdraw()
        let tense = SRDuelTimeline.tense(receipt: receipt, need: input.need)
        // 另一台手机已经重掷过：这里先看见幸运烧光，再落到新的数上。
        let burnt = machine.isReroll ? nil : receipt.previous?.luck
        act { me in
            if let burnt, burnt > 0 {
                me.buzz(.luckBurn)
                me.die.setLuck(0, duration: 0.6, burn: true)
                me.speak(me.input.lines.again, 1.1)
                try? await Task.sleep(for: .milliseconds(me.clock.reduced ? 120 : 600))
            }
            await me.die.settle(on: receipt.natural, tense: tense)
            if !me.isOver, !Task.isCancelled { me.send(.landed) }
        }
    }

    /// 地上荡一圈波。
    func ripple(_ spot: DGGround, _ strength: Double) { scene.value.light.ripple(SRGroundRipple(spot: spot, strength: strength, born: CACurrentMediaTime())) }

    private func dieBeat(_ beat: SRDieBeat) {
        guard !isOver else { return }
        switch beat {
        case .hit(let i, let k, let wall, let x, let z, _):
            // 波、灰、它缩那一下都跟着这一下的力：重就重，轻就轻。
            if !wall {
                let spot = DGGround(distance: -z, x: x)
                ripple(spot, max(0.12, k))
                if k > 0.2 { dust(at: spot, 1 + Int(5 * k)) }
            }
            guard phase == .rolling, !clock.rushing else { return }
            flinch(max(0.1, k))
            if i == 0 { rival?.hop(4) }
        case .spin: if phase == .rolling, !clock.rushing { stretch = 0.1 }   // 结果还没到，它盯着看
        case .reach(let ms): reach(ms / 1000)
        case .flick:
            guard phase == .rolling else { return }
            isReaching = false
            pet.squash(4)
            watch()
            step(-1.6, speed: 5)
        case .slow(let near):
            guard phase == .rolling, !clock.rushing, let receipt = machine.receipt else { return }
            push = 0.2 + 0.35 * SRDuelTimeline.tense(receipt: receipt, need: input.need)
            // 还在争的几个数里有的够、有的不够，它就慌了。
            let luck = input.kind == .first || machine.isReroll ? 0 : input.stats.luck
            let enough = near.map { $0 + plus >= input.need || $0 <= luck }
            if enough.contains(true), enough.contains(false) {
                stretch = 0.2
                step(-3, speed: 5)
                speak(input.lines.edge, 0.9)
            } else { stretch = 0.1 }
        case .shaken: flinch(0.18)   // 拎着晃，它跟着缩
        case .landed(let strength):
            if strength > 0.3 { flinch(strength * 0.6) }
        default: break
        }
    }

    // MARK: 落定、加成、比

    private func addBonuses(_ receipt: DGReceipt) {
        landedAt = clock.now
        centre()
        if receipt.critical { buzz(.crit) }   // 二十这一下，停稳就知道
        leaning = 0
        // 滚的时候它左右倒脚，停稳了一律站回靠左那一脚，不挨着自己那颗
        if !clock.reduced { go(to: DGGround(distance: post.distance, x: home.x - 0.95), speed: 5) }
        speak(nil)
        heatGoal = 1
        UIAccessibility.post(notification: .announcement, argument: SRDuelLines.spoken(receipt))
        flights.plus = nil
        landed = 0; gathered = 0
        let plan = SRDuelRowPlan(receipt: receipt, count: pieces.count, need: input.need, kind: input.kind)
        leaped = plan.crosses && !receipt.lucky
        if receipt.lucky { return gloat(receipt) }
        if !plan.isSure, plus > 0 {
            stretch = -0.05
            petPlay(.sniff)
        } else { watch() }
        switch plan.course {
        case .bare: later(plan.hold) { $0.handOver(plan) }
        case .twenty:   // 什么都不用加，那一排自己退下去
            row = .gone
            later(plan.hold) { $0.send(.bonusesDone) }
        case .fly:
            later(plan.hold) { me in
                for i in me.pieces.indices { me.later(Double(i) * plan.step) { $0.fly(i, receipt, plan) } }
            }
        }
    }

    /// 小得可怜，加成一颗没动，看着就是输：它先得意，再全场停一口气。
    private func gloat(_ receipt: DGReceipt) {
        row = .hushed
        heatGoal = 0; foeGoal = 1; stretch = 0
        unwatch()
        homeward(7)
        speak(input.lines.fooled(receipt.natural), 0.74)
        let plan = SRDuelTimeline.make(receipt: receipt, bonuses: bonuses, need: input.need, kind: input.kind, reduced: clock.reduced)
        for beat in plan.beats {
            clock.after(beat.at, exact: true) { [weak self] in
                guard let self, !isOver, !isRetreating else { return }
                switch beat.beat {
                case .gloat:
                    petPlay(.talk, 0.62)
                    pet.squash(3)
                    rival?.hop(8)
                case .stare: petHold(.idle, 8)
                default: break
                }
            }
        }
        clock.after(plan.handoffAt, exact: true) { [weak self] in
            self?.row = .gone
            self?.send(.bonusesDone)
        }
    }

    /// 摆出来的几样，几颗心算一样。
    private(set) lazy var pieces = SRDuelPiece.merge(bonuses)
    /// 到了几样、攒了几点。
    private var landed = 0, gathered = 0

    /// 一样东西飞到骰子肩上，后面拖一点尾巴。
    private func fly(_ i: Int, _ receipt: DGReceipt, _ plan: SRDuelRowPlan) {
        guard let frame = pieceFrames[i], flights.pieces.indices.contains(i) else { return taken(i, receipt, plan) }
        let to = SRDuelRowRule.target(die.onScreen, width: camera.width), x = Double(frame.midX), y = Double(frame.midY)
        var tails = 0
        clock.tween(plan.flight, { [weak self] u in
            guard let self, !isRetreating else { return }
            let p = SRDuelRowRule.flight(look, u, dx: to.x - x, dy: to.y - y)
            flights.pieces[i] = .init(x: p.x, y: p.y, scale: p.scale, opacity: p.opacity)
            if !clock.reduced, u * 7 > Double(tails), u < 0.9 { tails += 1; flights.trail(x: x + p.x, y: y + p.y, at: clock.now) }
        }, done: { [weak self] in
            guard let self, !isOver, !isRetreating else { return }
            taken(i, receipt, plan)
        })
    }

    /// 到了一样：「+N」往上加，弹一下。到齐了才往骰子里并。
    private func taken(_ i: Int, _ receipt: DGReceipt, _ plan: SRDuelRowPlan) {
        if flights.pieces.indices.contains(i) { flights.pieces[i].isUsed = true }
        landed += 1
        gathered += pieces[i].value
        let isLast = landed == pieces.count
        // 最后那个数以服务器的总数为准。
        let value = isLast ? receipt.total - receipt.natural : gathered
        clock.tween(SRDuelRowPlan.pop) { [weak self] u in self?.showPlus(value, scale: SRDuelRowRule.pop(u)) }
        buzz(.bonusIn)
        heat = 0.8
        if !plan.isSure {
            flinch(0.4)
            go(to: DGGround(distance: post.distance + 0.3, x: post.x - 0.06), speed: 7)
        }
        guard isLast else { return }
        later(plan.gather) { me in if plan.crosses { me.hush(receipt, plan) } else { me.merge(receipt, plan) } }
    }

    private func showPlus(_ value: Int, inward: Double = 0, scale: Double, opacity: Double = 1) {
        guard !isOver, !isRetreating else { return }
        // 两下弹叠在一起时，先开始的那个不许把数改回去。
        let p = SRDuelRowRule.plus(die.onScreen, width: camera.width, inward: inward)
        flights.plus = .init(value: max(value, flights.plus?.value ?? value), x: p.x, y: p.y, scale: scale, opacity: opacity)
    }

    /// 「+N」缩着钻进骰子，骰子的数换成总数。
    private func merge(_ receipt: DGReceipt, _ plan: SRDuelRowPlan) {
        clock.tween(SRDuelRowPlan.merge, { [weak self] u in
            let m = SRDuelRowRule.merge(u)
            self?.showPlus(receipt.total - receipt.natural, inward: m.inward, scale: m.scale, opacity: m.opacity)
        }, done: { [weak self] in
            guard let self, !isOver, !isRetreating else { return }
            flights.plus = nil
            die.setFace(String(receipt.total), duration: SRDuelRowPlan.face)
            heat = 1.3
            buzz(plan.crosses ? .bonusLeap : .bonusIn)
            if plan.crosses {
                if let spot = dieSpot { dust(at: spot, 5) }
                rival?.hop(9)
                foeGoal = 0.3
                go(to: DGGround(distance: home.distance + 3, x: home.x - 0.8), speed: 9)
                pet.squash(-7)
                push = 0
                petHold(.idle, 10)
            }
            later(SRDuelRowPlan.shown) { $0.handOver(plan) }
        })
    }

    private func handOver(_ plan: SRDuelRowPlan) { later(plan.ending) { $0.send(.bonusesDone) } }

    /// 这一下并进去就过了：它先慌，停一口气。
    private func hush(_ receipt: DGReceipt, _ plan: SRDuelRowPlan) {
        heatGoal = 0.4; foeGoal = 1
        speak(input.lines.wait, 0.62)
        petHold(.walkb, 1)
        stretch = -0.12
        later(SRDuelRowPlan.glance) { $0.petHold(.walkq, 1); $0.stretch = 0 }
        later(SRDuelRowPlan.breath) { me in me.heatGoal = 1; me.merge(receipt, plan) }
    }

    private func judge(_ receipt: DGReceipt, isFirst: Bool = true) {
        push = 0
        let ask = SRDuelVerdictInput(receipt: receipt, need: input.need, kind: input.kind, elapsed: clock.now - landedAt, leaped: leaped, reduced: clock.reduced)
        // 大字不等镜头；再叫一遍也只出一次。
        verdict?.call(ask)
        if isFirst {
            clock.calm()
            speak(nil)
            // 输了马上接一句。还能再掷就先不说「归我了」，等问完再说。
            if !receipt.passed, !receipt.canReroll || receipt.rerolled, !input.lines.lost.isEmpty {
                clock.after(SRWinWord.talk, exact: true) { [weak self] in
                    guard let self, !isOver, !isRetreating, phase == .judging else { return }
                    speak(input.lines.lost, nil)
                }
            }
        }
        // 镜头还在把骰子带回中间：等它停，光才从对的地方出来。
        guard abs(camera.pan - pan) < 0.02 else { return later(0.03) { $0.judge(receipt, isFirst: false) } }
        stretch = 0; leaning = 0
        unwatch()
        isHandedOver = true
        clock.calm()
        act { me in
            if let verdict = me.verdict { await verdict.play(ask) } else { me.die.light(receipt.lucky ? .lucky : receipt.critical ? .critical : receipt.passed ? .passed : .failed) }
            guard !me.isOver, !Task.isCancelled else { return }
            me.clock.calm()
            me.send(.verdictDone)
        }
    }

    // MARK: 认了、再掷

    private func askAgain(_ luck: Int) {
        guard askLuck == nil else { return speak(input.lines.ask, nil) }   // 「认了」没送到：按钮本来就还在，它接着问
        isHandedOver = false   // 骰子里还留着的那点光不收
        push = 0
        starFrames = [:]
        askLuck = luck
        speak(input.lines.ask, nil)
        heatGoal = 0.55
        seen = ""
        askRun += 1
        creep(0, run: askRun)
    }

    /// 它一步一步过来收你的骰子。
    private func creep(_ n: Int, run: Int) {
        let beat = SRDuelLayout.creepBeat(n)
        later(beat.wait) { me in
            guard run == me.askRun, me.phase == .asking else { return }
            let s = beat.step, goal = SRDuelLayout.creep(home: me.home, rival: me.rival?.onScreen, camera: me.camera), k = Double(s) / 5
            let spot = DGGround(distance: me.home.distance + (goal.distance - me.home.distance) * k, x: me.home.x + (goal.x - me.home.x) * k)
            me.go(to: spot, speed: 4)
            me.petPlay(s < 5 ? .walkf : .idle, s < 5 ? 0.42 : 0.9)
            me.pet.squash(-1.5)
            me.heatGoal = 0.55 - Double(s) * 0.07
            me.creep(n + 1, run: run)
        }
    }

    private func burn(_ luck: Int) {
        askRun += 1
        let count = max(1, min(5, luck)), from = (0..<count).map { starFrames[$0] ?? SRDuelAskType.star($0, of: count, width: camera.width, bottom: camera.height - footPadding) }
        askLuck = nil
        buzz(.luckBurn)
        verdict?.leave()
        clock.calm()
        petPlay(.poke, 0.7)
        pet.hop(1)
        homeward(9)
        speak(input.lines.again, 1.1)
        returnPieces()
        die.setFace(nil)
        die.reset()
        if !isHeld { turnDie(luck, 0.24) }   // 先看清手里有什么，再烧掉
        // 手里几颗就飞几颗，最后一颗到了，金色烧掉。
        var left = count
        let stars = from.map { addLoose(.star, $0) }   // 按钮一收，星星全留在原来的位置，再一颗颗起飞
        for i in 0..<count {
            later(Double(i) * 0.034) { me in
                let goal = me.die.onScreen, id = stars[i], start = (Double(from[i].midX), Double(from[i].midY))
                me.lob(from: start, to: (goal.x, goal.y), seconds: me.isHeld ? 0.2 : 0.34, end: 0.5) { me, p in
                    me.moveLoose(id, x: start.0 + p.x, y: start.1 + p.y, scale: p.scale, degrees: p.degrees)
                } done: { me in
                    me.flights.loose.removeAll { $0.id == id }
                    me.heat = 1.2
                    left -= 1
                    if left == 0 { me.burnt() }
                }
            }
        }
    }

    private func burnt() {
        die.setLuck(0, duration: 0.6, burn: true)
        heat = 1; heatGoal = 0.2; foeGoal = 0.8
        let go = throwWaits
        throwWaits = false
        isFreshlyBurnt = true
        send(.ready)
        if go { send(.release(vx: 0, vy: 0)); return }   // 早就扔出去了，补上这一问
        tauntAt = clock.now + 2.2
        if isHeld { die.inviting = false; return }
        later(0.7) { me in if me.phase == .waiting, !me.isHeld { me.turnDie(0, 0.32) } }
    }

    /// 飞走的那几样原路回来。
    private func returnPieces() {
        row = .shown
        flights.plus = nil
        for i in flights.pieces.indices {
            let from = flights.pieces[i]
            // 没飞过的（接着上次来的、不许动的）直接摆回去。
            guard !clock.reduced, from.x != 0 || from.y != 0 else { flights.pieces[i] = .init(); continue }
            flights.pieces[i].isUsed = false
            flights.pieces[i].opacity = 0
            later(Double(i) * 0.026) { me in
                me.clock.tween(0.3) { [weak me] u in
                    let e = SRDuelLead.back(u), r = 1 - e
                    me?.flights.pieces[i] = .init(x: from.x * r, y: from.y * r, degrees: from.degrees * r, scale: from.scale + (1 - from.scale) * e, opacity: e)
                }
            }
        }
    }

    // MARK: 回到故事

    private func finish(_ receipt: DGReceipt) {
        askLuck = nil
        // 认了以后那一句让人读完。
        if hasAccepted, clock.now < saidAt + Self.readable { return clock.after(saidAt + Self.readable - clock.now, exact: true) { [weak self] in if let self, !isOver, !isRetreating { finish(receipt) } } }
        if input.kind == .first {
            // 按下去那一刻它已经跳过了，这里只把剩下的等完。
            later(SRDuelLayout.farewell(since: setOffAt, now: clock.now)) { $0.close(receipt) }
            return
        }
        guard input.kind == .mid, let origin, !clock.reduced else { return close(receipt) }
        // 路上那颗再飞回它原来那个字后面。
        let from = die.onScreen, wide = camera.width, state: SRDieMark.State = receipt.lucky ? .lucky(receipt.total) : receipt.passed ? .passed(receipt.total) : .failed(receipt.total)
        die.hide()
        clock.tween(SRRunLedger.flyBack, { [weak self] u in
            let p = SRDuelLayout.depart(u, from: from, to: origin, wide: wide)
            self?.flights.chip = .init(x: p.x, y: p.y, scale: p.scale, degrees: p.degrees, state: state)
        }, done: { [weak self] in self?.flights.chip = nil })
        close(receipt)
    }

    private func close(_ receipt: DGReceipt) {
        if !hasAccepted { speak(nil) }   // 那一句跟着这一屏一起淡
        isOut = true
        onFinish(receipt)
        clock.after(0.46, exact: true) { [weak self] in
            guard let self, !isOver else { return }
            teardown()
            onGone()
        }
    }

    // MARK: 每一帧

    private func frame(_ dt: Double) {
        let now = clock.now
        settleIn(now)
        moveCamera(dt)
        if isHeld { heatGoal = SRDuelLayout.heldHeat(charge: die.charge) }
        glow(dt)
        if !clock.reduced, !isHandedOver { posture(dt, now) }
        if isWatching, now >= petBusyUntil { gaze(die.onScreen.x) }
        crane(dt)
        if phase == .waiting, !isHeld, !clock.reduced, now > tauntAt { tauntAt = now + Double.random(in: 2.3...3.6); teaseOnce() }
        everyFrame?()
        lightGround()
        flights.tick(now)
        stepGrains(dt)
        demonstrate(dt, now)
        stepGuide(dt, now)
        clock.lively = phase == .rolling || phase == .summing || phase == .judging || phase == .spent || isHeld || flights.isBusy || grains.value?.isBusy == true || hint != nil || guide.lean != 0 || scene.value.entry > 0 || camera.push != push || camera.pan != pan
    }

    /// 刚进来那半秒多：镜头收好，宠物长到平常大。
    private func settleIn(_ now: Double) {
        let entry = clock.reduced ? 0 : SRDuelLayout.entry(now)
        if scene.value.entry != entry { scene.value.entry = entry }
    }

    /// 骰子停得太靠边：镜头横着跟过去，让它落在中间三分之一里。
    private func centre() {
        guard let spot = dieSpot else { return }
        pan = camera.pan + SRDuelLayout.astray(x: die.onScreen.x, width: camera.width) / camera.scale(at: spot.distance)
    }

    private func moveCamera(_ dt: Double) {
        guard camera.push != push || camera.pan != pan else { return }
        var next = camera
        next.push += (push - next.push) * (clock.reduced ? 1 : 1 - exp(-dt * (push < 0 ? 5 : 3.2)))
        next.pan += (pan - next.pan) * (clock.reduced ? 1 : 1 - exp(-dt * (phase == .summing || phase == .judging ? 9 : 5)))
        if abs(next.push - push) < 0.002 { next.push = push }
        if abs(next.pan - pan) < 0.002 { next.pan = pan }
        show(next)
    }
    private func show(_ next: DGCamera) { scene.value.camera = next; onCamera(next) }

    private func glow(_ dt: Double) {
        heat += (heatGoal - heat) * (1 - exp(-dt * 13))
        foe += (foeGoal - foe) * (1 - exp(-dt * 11))
        heatClock += dt
        guard !isHandedOver, heatClock > 0.032 else { return }
        heatClock = 0
        if phase != .rolling { die.setHeat(heat) }
        rival?.setHeat(min(1, max(0, foe * (phase == .waiting && !clock.reduced ? 0.9 + sin(clock.now / 0.42) * 0.1 : 1))))
    }

    private func posture(_ dt: Double, _ now: Double) {
        if phase == .rolling {   // 越滚越坐不住：来回倒脚，越倒越快
            let e = min(1, (now - rollStart) / 2.6)
            swing += (5 + e * 9) * dt
            leaning = isReaching ? 0 : sin(swing) * (0.05 + 0.1 * e)
            if now > shuffleAt, !isReaching {
                shuffleAt = now + 0.42 - 0.2 * e
                stepsLeft.toggle()
                go(to: DGGround(distance: post.distance, x: home.x - 0.4 + (stepsLeft ? -0.55 : 0.55)), speed: 5)
                pet.squash(-0.9 - e)
            }
        }
        // 一直顶着的劲儿：身子是弹簧，每一帧推一点才停得住。
        let tall = stretch + lookUp * 0.14
        if tall > 0.001 || stretch != 0 { pet.squash(tall * 210 * dt) }
        if leaning != 0 { pet.lean(leaning * 62.5 * dt) }
    }

    /// 轮到你、你还没动手时：碰碰自己那颗、探头看你、摊手。隔两三秒换一样。
    private func teaseOnce() {
        taunt += 1
        switch taunt % 3 {
        case 1:
            petPlay(.poke, 1.05)
            rival?.hop(7)
            foeGoal = 1
            later(0.5) { $0.foeGoal = 0.8 }
        case 2:
            petPlay(.sniff, 1.3)
            go(to: DGGround(distance: home.distance - 2.4, x: home.x + 0.4), speed: 3)
            later(1.3) { me in if me.phase == .waiting { me.homeward(3) } }
        default:
            petPlay(.talk, 1.1)
            pet.hop(0)
        }
    }

    private func lightGround() {
        var light = scene.value.light
        light.die = grains.value?.isBroken == true ? nil : dieSpot   // 碎了，脚下那一摊也跟着没
        light.dieRests = !isHeld
        light.pet = pet.spot
        if light != scene.value.light { scene.value.light = light }
    }

    /// 没人动手就自己动一下：再掷、收进背包。骰子的示范归骰子自己，把手的归光点那一条。
    private func demonstrate(_ dt: Double, _ now: Double) {
        if let t = hint { hint = t + dt < SRDuelLayout.hintLength ? t + dt : nil }
        let waiting = askLuck != nil || paper?.isMine == true
        guard waiting, !clock.reduced else { return }
        if nudge.tick(now: now, busy: isBusy || hint != nil) { hint = 0 }
    }
    /// 怎么掷那一句：轮到你就出，手一碰就退；能摇的时候小手机和骰子一起晃，四秒没动再晃一次。
    private func stepGuide(_ dt: Double, _ now: Double) {
        let mine = isMyTurn && phase == .waiting && !isOut && (isHeld || canThrow), was = guide.lean
        if guide.step(dt, mine: mine, held: isHeld, reduced: clock.reduced), now >= petBusyUntil {
            petHold(.idle, 8)   // 它看你一眼
            petBusyUntil = now + SRDuelGuide.glance
        }
        if guide.lean != was { nodDie(guide.lean) }
        showGuide()
    }
    private func showGuide() {
        let next = SRDuelGuideModel.Shown(text: guide.text, hasPhone: guide.canShake, isOn: guide.isOn, lean: guide.lean)
        if next != guideShown.shown { guideShown.shown = next }
    }
    private func nodDie(_ lean: Double) { (die as? any SRDuelShakenDie)?.nod(lean * SRDuelGuide.sway) }
    /// 纸条跟着宠物走的那几秒用。
    var everyFrame: (() -> Void)?

    // MARK: 小动作

    /// 结果演完，宠物和骰子还给我。
    func takeBack() {
        guard isHandedOver else { return }
        verdict?.leave()
        isHandedOver = false
        push = 0
    }

    func later(_ seconds: Double, _ run: @escaping (SRDuelDirector) -> Void) {
        clock.after(seconds) { [weak self] in if let self, !self.isOver, !self.isRetreating { run(self) } }
    }

    private func act(_ work: @escaping @MainActor (SRDuelDirector) async -> Void) {
        acts.append(Task { [weak self] in if let self, !self.isOver, !self.isRetreating { await work(self) } })
    }

    /// 一样东西照这套主题的走法飞过去，后面拖一点尾巴。交出去的是离起点多远。
    func lob(from: SRDuelPoint, to: SRDuelPoint, seconds: Double, end: Double, _ move: @escaping (SRDuelDirector, (x: Double, y: Double, degrees: Double, scale: Double)) -> Void,
             done: @escaping (SRDuelDirector) -> Void = { _ in }) {
        var tails = 0
        clock.tween(seconds, { [weak self] u in
            guard let self else { return }
            let p = SRDuelPath.offset(look, t: u, dx: to.x - from.x, dy: to.y - from.y)
            move(self, (p.x, p.y, p.degrees, SRDuelLayout.flightScale(u, end: end)))
            if !clock.reduced, u * 7 > Double(tails), u < 0.9 { tails += 1; flights.trail(x: from.x + p.x, y: from.y + p.y, at: clock.now) }
        }, done: { [weak self] in if let self { done(self) } })
    }

    func addLoose(_ kind: SRDuelFlightModel.Loose.Kind, _ frame: CGRect) -> Int {
        loose += 1
        flights.loose.append(.init(id: loose, kind: kind, x: frame.midX, y: frame.midY, scale: 1, degrees: 0, size: frame.width))
        return loose
    }
    func moveLoose(_ id: Int, x: Double, y: Double, scale: Double, degrees: Double) {
        guard let i = flights.loose.firstIndex(where: { $0.id == id }) else { return }
        flights.loose[i].x = x; flights.loose[i].y = y; flights.loose[i].scale = scale; flights.loose[i].degrees = degrees
    }

    func dust(at spot: DGGround, _ count: Int) {
        guard !clock.reduced else { return }
        let p = camera.project(spot, height: 0.3)
        flights.puff(.init(x: p.x, y: p.y, unit: p.scale, born: clock.now, seed: .random(in: .min ... .max), count: count))
    }

    func buzz(_ name: DGFeel) { feel?.feel(name, strength: 1) }
    /// 网页里的某一处，毫秒照抄。
    func buzz(web name: SRFeelBuzz) { feel?.buzz(name) }
    func turnDie(_ luck: Int, _ seconds: Double) { act { await $0.die.turn(toLuck: luck, duration: seconds) } }

    /// 骰子现在在地上哪里；没摆出来就是 nil。
    var dieSpot: DGGround? {
        let p = die.onScreen
        guard phase != .enter || isGreeting, p.radius > 0 else { return nil }
        return SRDuelLayout.ground(x: p.x, y: p.y, height: SRDieGeometry.inner * SRDieGeometry.radius, camera: camera)
    }

    func speak(_ text: String?, _ seconds: Double? = 0) {
        guard let text else { pet.say(nil, duration: nil); return }
        pet.say(text, duration: seconds == 0 ? 1.6 + Double(text.count) * 0.11 : seconds)
    }
    func petPlay(_ clip: DGPetClip, _ seconds: Double? = nil) {
        seen = ""
        petBusyUntil = seconds.map { clock.now + $0 } ?? 0
        pet.play(clip, duration: seconds)
    }
    func petHold(_ clip: DGPetClip, _ frame: Int) {
        let key = "\(clip.rawValue)\(frame)"
        guard seen != key else { return }
        seen = key
        isWatching = false
        pet.hold(clip, frame: frame)
    }
    private func watch() { isWatching = true; seen = "" }
    private func unwatch() { isWatching = false; seen = "" }

    /// 眼睛跟着骰子：在它左边、右边、正前面。
    private func gaze(_ x: Double) {
        let away = x - camera.project(pet.spot).x, clip: DGPetClip = away < -34 ? .walk : away > 46 ? .walkr : .walkf
        guard seen != clip.rawValue else { return }
        seen = clip.rawValue
        pet.hold(clip, frame: 1)
    }

    /// 骰子飞得比它头顶还高：跟着拔高身子抬头，落下来再放松。
    private func crane(_ dt: Double) {
        let at = die.onScreen, goal = phase == .rolling && !isReaching && !clock.reduced && at.radius > 0 ? min(1, max(0, (pet.headOnScreen.y - at.y) / 120)) : 0
        lookUp += (goal - lookUp) * (1 - exp(-dt * 9))
    }

    private func flinch(_ v: Double) {
        guard !clock.reduced else { return }
        pet.squash(-3.2 * v)
        pet.lean((Bool.random() ? -1 : 1) * 0.33 * v)
    }
    private func step(_ closer: Double, speed: Double) { go(to: DGGround(distance: home.distance + closer, x: home.x), speed: speed) }
    func homeward(_ speed: Double) { stretch = 0; leaning = 0; go(to: home, speed: speed) }
    /// speed 是网页那种「多快贴过去」。
    private func go(to spot: DGGround, speed: Double) {
        post = spot
        let to = clear(spot)
        if let pet = pet as? any SRDuelPetWalker { pet.slide(to: to, quick: speed); return }
        pet.walk(to: to, speed: SRDuelLayout.pace(speed, distance: hypot(to.distance - pet.spot.distance, to.x - pet.spot.x)))
    }
    func clear(_ spot: DGGround) -> DGGround {
        guard let rival else { return spot }
        let radius = rival.onScreen.radius / camera.scale(at: rival.spot.distance)
        return SRDuelLayout.clear(spot, rival: rival.spot, rivalRadius: radius, camera: camera)
    }

    /// 开局后两屏要用的镜头和光。
    func aim(back: Double, pan side: Double) { push = -back; pan = side }
    func setGlow(die value: Double) { heatGoal = value }
    func setGlow(rival value: Double) { foeGoal = value }
}
#endif
