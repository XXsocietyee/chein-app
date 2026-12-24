#if canImport(UIKit)
import SwiftUI

// 开局后面那两屏：宠物交出线索（或者收着、或者分你几点），骰子碎成光，飞成三颗图形，分成三份。
extension SRDuelDirector {
    /// 屏幕底下留给按钮的那一条，和 SRDuelStage 里排的一样。
    var footPadding: Double { max(34, bottomInset) }

    // MARK: 赢了：它不情愿地把纸条从自己脚边推过来

    func showClue(_ text: String) {
        takeBack()
        setGlow(die: 0.4)
        speak(nil)
        paper = Paper(text: text)
        whenMeasured({ $0.paperSize.height > 0 }) { $0.pushPaper() }
    }

    /// 界面一量好就往下走，一般只差一帧；最多等三帧，不会卡住。
    private func whenMeasured(_ isReady: @escaping (SRDuelDirector) -> Bool, tries: Int = 3, _ run: @escaping (SRDuelDirector) -> Void) {
        clock.after(1 / 60, exact: true) { [weak self] in
            guard let self else { return }
            if isReady(self) || tries <= 1 { run(self) } else { whenMeasured(isReady, tries: tries - 1, run) }
        }
    }

    private func pushPaper() {
        guard phase == .clue, paper != nil else { return }
        let measured = paperSize.width > 0 && paperSize.height > 0
        let wide: Double = measured ? Double(paperSize.width) : min(334, camera.width - 48), tall: Double = measured ? Double(paperSize.height) : 112
        let size = (width: wide, height: tall)
        let endY = camera.height - footPadding - 72 - size.height / 2
        let start = pet.spot
        let path = SRDuelCluePath(camera: camera, home: home, from: start, die: dieSpot ?? DGGround(distance: 14.1, x: 0), dieRadius: SRDieGeometry.radius, paper: size, endY: endY, petHalf: 11 * SRPetShape.of(pet.pet).half)
        aim(back: path.back, pan: path.pan)
        guard !clock.reduced else { return paperArrived(endY) }

        var pushed = 0.0
        let lay: () -> Void = { [weak self] in
            guard let self, let old = paper, !old.isMine else { return }
            var next = old
            let p = path.pose(pet: pet.spot, push: pushed, camera: camera)
            next.x = p.x; next.y = p.y; next.scale = p.scale; next.tilt = p.tilt; next.degrees = p.degrees; next.isVisible = true
            if next != old { paper = next }
        }
        everyFrame = lay
        // 走两步，停下来舍不得，再走两步，最后一把推到你手里。
        walk(to: path.first, seconds: 0.35) { me in
            me.petHold(.walkr, 1)
            me.pet.lean(1)
            me.later(0.17) { me in
                me.walk(to: path.second, seconds: 0.27) { me in
                    me.petPlay(.sad, 0.26)
                    me.speak(me.input.lines.give, 1.3)
                    me.later(0.11) { me in
                        me.petPlay(.poke, 0.9)
                        me.pet.squash(-5)
                        me.buzz(.petHop)
                        me.clock.tween(0.34, { u in pushed = min(0.999, 1 - pow(1 - u, 2.6)) }, done: { [weak me] in
                            guard let me else { return }
                            me.everyFrame = nil
                            me.paperArrived(endY)
                            me.later(0.62) { me in
                                // 已经在分点了就别再抢它的动作。
                                guard me.deal == nil else { return }
                                me.walk(to: me.home, seconds: 0.7) { if $0.deal == nil { $0.petPlay(.sad) } }
                            }
                        })
                    }
                }
            }
        }
    }

    private func paperArrived(_ endY: Double) {
        guard phase == .clue, var next = paper else { return }
        next.x = camera.width / 2; next.y = endY; next.scale = 1; next.tilt = 0; next.degrees = -1.2; next.isVisible = true; next.isMine = true
        paper = next
        clock.calm()
        UIAccessibility.post(notification: .announcement, argument: next.text)
    }

    /// 「收进背包」：纸折起来往下落，收干净了骰子才碎。
    func keepClue() {
        guard phase == .clue, let start = paper, start.isMine else { return }
        buzz(web: .clueKeep)
        var folded = start
        folded.isMine = false
        paper = folded
        clock.tween(0.3, { [weak self] u in
            let k = u * u
            folded.y = start.y + k * 330
            folded.degrees = -1.2 - k * 9
            folded.scale = 1 - k * 0.45
            folded.scaleY = 1 - 0.5 * min(1, u * 2)
            self?.paper = folded
        }, done: { [weak self] in
            self?.paper = nil
            self?.send(.clueTaken)
        })
    }

    /// 说好几秒走到，到时间就往下走：不靠宠物那边报信，免得卡住。赶路的时候后面那段从它当时站的地方接着走。
    private func walk(to spot: DGGround, seconds: Double, _ done: @escaping (SRDuelDirector) -> Void) {
        let goal = clear(spot), time = clock.rushing ? min(seconds, 0.04) : seconds
        post = spot
        petPlay(.walkf)
        if let walker = pet as? any SRDuelPetWalker { walker.walk(to: goal, seconds: time) } else {
            pet.walk(to: goal, speed: hypot(goal.distance - pet.spot.distance, goal.x - pet.spot.x) / time)
        }
        later(seconds, done)
    }

    // MARK: 输了：纸条在你眼前晃两下，再塞回屁股底下

    func tuckClue(_ then: @escaping (SRDuelDirector) -> Void) {
        guard !clock.reduced else {
            speak(input.lines.keep, 1.4)
            return later(0.12, then)
        }
        petPlay(.talk, 0.9)
        pet.hop(1)
        speak(input.lines.keep, 1.9)
        func put(_ closer: Double, _ side: Double, _ height: Double, _ radians: Double, _ scale: Double) {
            let p = camera.project(DGGround(distance: pet.spot.distance + closer, x: pet.spot.x + side), height: height)
            flights.card = .init(x: p.x, y: p.y, width: 4.6 * p.scale, radians: radians, scale: scale)
        }
        clock.tween(0.52, { u in put(-1.2, -4.9, 6.4 + sin(u * 13) * 0.5, sin(u * 13) * 0.34, min(1, u * 5)) }, done: { [weak self] in
            guard let self else { return }
            petPlay(.sniff, 0.5)
            then(self)
            clock.tween(0.22, { u in
                let k = SRDuelLayout.ease(u)
                put(-1.2 + 2.6 * k, -4.9 + 4.7 * k, 6.4 - 5 * k, k * 1.1, 1 - 0.35 * k)
            }, done: { [weak self] in
                guard let self else { return }
                flights.card = nil
                pet.squash(-8)
                dust(at: pet.spot, 4)
                buzz(web: .clueBack)
                // 已经在分点、正高兴着，就别打断它。
                if deal == nil { petPlay(.idle) }
            })
        })
    }

    // MARK: 太少了走不动：从它那颗里分几点光给你

    func share(_ points: Int, _ then: @escaping (SRDuelDirector) -> Void) {
        speak(input.lines.share(points), 1.9)
        petPlay(.poke, 1)
        guard let receipt = shownReceipt, points > 0 else { return later(0.26, then) }
        let from = rival?.onScreen ?? (x: camera.width * 0.67, y: camera.height * 0.45, radius: 40.0)
        var given = 0
        for i in 0..<points {
            later(0.26 + Double(i) * 0.13) { me in
                let id = me.addLoose(.spark, CGRect(x: from.x - 7, y: from.y - 7, width: 14, height: 14)), goal = me.die.onScreen
                me.pet.squash(-2.4)
                me.setGlow(rival: 0.8 - 0.5 * Double(i + 1) / Double(points))
                me.lob(from: (from.x, from.y), to: (goal.x, goal.y), seconds: 0.3, end: 0.5) { me, p in
                    me.moveLoose(id, x: from.x + p.x, y: from.y + p.y, scale: p.scale, degrees: 0)
                } done: { me in
                    me.flights.loose.removeAll { $0.id == id }
                    given += 1
                    me.die.setFace(String(receipt.natural + given), duration: 0.09)
                    me.setGlow(die: 1)
                    me.buzz(.bonusIn)
                    if given == points { me.later(0.26, then) }
                }
            }
        }
    }

    // MARK: 骰子碎成光，飞成心、闪电、星，两根把手拨开三份

    /// 你那颗碎掉，它那颗收走，台上只剩它和这一条。
    func openDeal(points: Int, stats: DGStats) {
        let bar = SRDuelBar(points: points, available: camera.width - 48), at = die.onScreen, spot = dieSpot, isStill = clock.reduced
        speak(nil)
        aim(back: -SRDuelBar.push, pan: 0)   // 小程序这一屏是往前推，不是往后退
        centrePet()
        setGlow(die: 1)
        var g = SRDuelGrains(bar: bar, stats: stats, look: look, isLight: ink.isLight, seed: .random(in: .min ... .max))
        g.isStill = isStill
        if isStill { g.settle() }
        grains.value = g
        deal = Deal(stats: stats, bar: bar, counted: isStill ? nil : DGStats(hp: 0, stamina: 0, luck: 0), canGo: isStill)
        // 输赢都一样高兴：张手拍一下、跳一下，手放下来再看着你说话（在 stepGrains 里接）。
        petPlay(.cheer, isStill ? SRDuelDealTime.clap + SRDuelDealTime.chat : SRDuelDealTime.clap)
        UIAccessibility.post(notification: .announcement, argument: "一共 \(points) 点。\(SRDuelLines.spoken(stats))")
        guard !isStill else { die.hide(); rival?.shrink(0); return }
        clock.tween(0.35) { [weak self] u in self?.rival?.shrink(1 - SRDuelLayout.ease(SRDuelLayout.clamp((u * 0.35 - 0.05) / 0.3, 0, 1))) }
        let smash: (SRDuelDirector) -> Void = { me in
            me.die.hide()
            me.grains.value?.origin = (x: Double(me.barFrame.minX), y: Double(me.barFrame.minY))
            me.grains.value?.burst(x: at.x, y: at.y, radius: at.radius)
            me.buzz(web: .dieBreak)
            if let spot { me.dust(at: spot, 4) }
            me.pet.hop(1)
        }
        // 这时候界面早量好了；没量好才多等一两帧。
        later(SRDuelDealTime.crack) { me in
            if me.barFrame.height > 0 { smash(me) } else { me.whenMeasured({ $0.barFrame.height > 0 }, smash) }
        }
    }

    private func centrePet() {
        let spot = SRDuelBar.stand(home: home, camera: camera, foot: footPadding)
        post = spot
        if let walker = pet as? any SRDuelPetWalker { walker.slide(to: spot, quick: 5) } else { pet.walk(to: spot, speed: 9) }
    }

    /// 每一帧往下走。一帧太长就切成几小步，掉帧时也落在同一个地方。
    func stepGrains(_ dt: Double) {
        guard var g = grains.value, deal != nil else { return }
        var isChanged = g.isStill != clock.reduced
        g.isStill = clock.reduced
        if g.opened < SRDuelDealTime.clap {
            isChanged = true
            if g.pass(dt, mark: SRDuelDealTime.clap), phase == .dealing, !isBusy, !isOut {
                if !clock.reduced { petPlay(.talk, SRDuelDealTime.chat) }
                speak(SRDuelDealWords.line(input.pet), SRDuelDealTime.said)
            }
        }
        if g.isSent, canDeal {   // 没交成：把手、点数都还在原处
            isChanged = true
            g.fail()
            UIAccessibility.post(notification: .announcement, argument: "没交成，\(SRDuelDealWords.retry)")
        }
        if phase == .done, !g.isLeaving { isChanged = true; g.leave() }
        if clock.reduced {   // 半路上才开的减弱动态也直接摆好
            if !g.isLive {
                isChanged = true
                g.settle()
                die.hide(); rival?.shrink(0)
                deal?.counted = nil; deal?.canGo = true
            }
            if isChanged { grains.value = g }
            return
        }
        guard g.isBroken else { grains.value = g; return }
        g.origin = (x: Double(barFrame.minX), y: Double(barFrame.minY))
        let wasLive = g.isLive, before = g.counted
        var left = min(0.25, dt * (clock.rushing && !g.isLive ? 4 : 1)), popped = 0
        while left > 1e-6 { let h = min(left, 1.0 / 120); popped += g.step(h); left -= h }
        grains.value = g
        guard !wasLive else { return }
        if popped > 0 { buzz(web: .barDrip) }
        if g.counted != before { deal?.counted = g.counted }
        guard g.isLive else { return }
        // 全停稳了：能拨，把手晃一下；再过一会儿按钮才浮上来，在那以前那块地方是空的。
        deal?.counted = nil
        clock.calm()
        clock.after(SRDuelDealTime.soon) { [weak self] in
            guard let self, !isOver else { return }
            clock.calm()
            deal?.canGo = true
        }
    }

    // MARK: 拨

    /// 按下去：近的那个把手归你。按在把手边上就从原地拨，按得远它跳到手指底下。
    func grabHandle(at x: Double) -> Int? {
        guard canDeal, let now = deal, grains.value != nil else { return nil }
        let j = now.bar.nearest(to: x, stats: now.stats), h = now.bar.handles(now.stats), at = j == 0 ? h.first : h.second
        grip = abs(x - at) < 26 ? x - at : 0
        grains.value?.hold(j, at: at)
        deal?.held = j
        buzz(web: .barStep)
        return j
    }

    /// 把手跟着手指走，过了线才换一格；到头了只让出一点。
    func pullHandle(_ j: Int, to x: Double) {
        guard canDeal, let now = deal else { return }
        let want = SRDuelLayout.clamp(x - grip, 0, now.bar.width)
        moveHandle(j, to: now.bar.value(at: want, handle: j))
        grains.value?.hold(j, at: want)
    }

    func releaseHandle() {
        guard deal?.held != nil else { return }
        deal?.held = nil
        grains.value?.letGo()
    }

    func moveHandle(_ handle: Int, to value: Int) {
        guard canDeal, let now = deal else { return }
        let next = SRDeal.move(handle: handle, to: value, stats: now.stats, points: now.bar.points)
        guard next != now.stats else { return }
        deal?.stats = next
        onSplit(next)
        grains.value?.deal(next)
        buzz(web: .barStep)
    }

    /// 键盘左右键、读屏上下划：拨一格。
    func nudgeHandle(_ handle: Int, by step: Int) {
        guard let now = deal else { return }
        grains.value?.touch()
        moveHandle(handle, to: (handle == 0 ? now.stats.hp : now.stats.hp + now.stats.stamina) + step)
    }

    /// 按钮上写什么：没交成就是「再试一次」。
    var goTitle: String { grains.value?.hasFailed == true ? SRDuelDealWords.retry : SRDuelDealWords.go }

    func setOff() {
        // 等的时候再点：不重发，轻轻应一下。
        if phase == .dealing, isBusy { return buzz(web: .barStep) }
        guard canDeal, let now = deal, now.canGo else { return }
        buzz(.tap)
        // 不等服务器，按下去它就收了话、跳一下。
        speak(nil)
        petPlay(.poke, 0.9)
        pet.hop(1)
        setOffAt = clock.now
        releaseHandle()
        grains.value?.send()
        send(.dealt(now.stats))
    }
}
#endif
