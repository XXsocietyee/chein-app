#if canImport(UIKit)
import SwiftUI

// 开局后面那两屏：宠物交出线索（或者收着、或者分你几点），点数落成横杠分成三份。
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
        let path = SRDuelCluePath(camera: camera, home: home, from: start, die: dieSpot ?? DGGround(distance: 14.1, x: 0), dieRadius: SRDieGeometry.radius, paper: size, endY: endY)
        cluePan = path.pan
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
                                // 已经按了「出发」就别再抢它的动作。
                                guard me.setOffAt == nil else { return }
                                me.walk(to: me.home, seconds: 0.7) { if $0.setOffAt == nil { $0.petPlay(.sad) } }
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

    /// 「收进背包」：纸折起来往下落，横杠同时出来。
    func keepClue() {
        guard phase == .clue, let start = paper, start.isMine else { return }
        buzz(web: .clueKeep)
        var folded = start
        folded.isMine = false
        paper = folded
        send(.clueTaken)
        clock.tween(0.3, { [weak self] u in
            let k = u * u
            folded.y = start.y + k * 330
            folded.degrees = -1.2 - k * 9
            folded.scale = 1 - k * 0.45
            folded.scaleY = 1 - 0.5 * min(1, u * 2)
            self?.paper = folded
        }, done: { [weak self] in self?.paper = nil })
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
                petPlay(.idle)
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

    // MARK: 点数落成一条横杠，两个把手拨开三份

    func openDeal(points: Int, stats: DGStats) {
        let bar = SRDuelBar(points: points, available: camera.width - 48)
        setGlow(die: clock.reduced ? 0.1 : 1)
        deal = Deal(stats: stats, bar: bar, poured: clock.reduced ? nil : 0)
        UIAccessibility.post(notification: .announcement, argument: "一共 \(points) 点。\(SRDuelLines.spoken(stats))")
        whenMeasured({ $0.dealFrame.height > 0 }) { $0.pour() }
    }

    private func pour() {
        guard phase == .dealing, let now = deal else { return }
        let top = dealFrame.height > 0 ? Double(dealFrame.minY) : camera.height - footPadding - 64 - 156
        aim(back: SRDuelLayout.pullBack(camera: camera, dieDistance: dieSpot?.distance ?? 14.1, dieRadius: SRDieGeometry.radius, top: top), pan: cluePan)
        guard now.poured != nil else { return showLuck(now.stats.luck, 0.01) }
        // 骰子里的光一点一点漏下来，光漏完，骰子就暗了。
        let total = now.bar.pourTime, points = now.bar.points
        var landed = 0
        clock.tween(total, { [weak self] u in
            guard let self, deal != nil else { return }
            let t = u * total, count = now.bar.landed(at: t)
            deal?.poured = t
            guard count > landed else { return }
            let luck = SRDuelBar.counted(count, now.stats).luck
            if luck > SRDuelBar.counted(landed, now.stats).luck { showLuck(luck, 0.15) }
            landed = count
            setGlow(die: 1 - 0.92 * Double(count) / Double(points))
            buzz(web: .barDrip)
        }, done: { [weak self] in
            self?.deal?.poured = nil
            self?.clock.calm()
        })
    }

    /// 幸运有几颗，台上那颗就有几个数变暖；转过来给你看，拖满就是金的。
    private func showLuck(_ count: Int, _ seconds: Double) {
        die.setLuck(count, duration: seconds, burn: false)
        turnDie(count, seconds + 0.09)
    }

    func moveHandle(_ handle: Int, to value: Int) {
        guard canDeal, let now = deal else { return }
        let next = SRDeal.move(handle: handle, to: value, stats: now.stats, points: now.bar.points)
        guard next != now.stats else { return }
        deal?.stats = next
        buzz(web: .barStep)
        if next.luck != now.stats.luck { showLuck(next.luck, 0.17) }
    }

    /// 键盘左右键、读屏上下划：拨一格。
    func nudgeHandle(_ handle: Int, by step: Int) {
        guard let now = deal else { return }
        // 当成碰了一下，示范停掉，五秒重新数。
        isTouchingBar = true
        later(0.05) { $0.isTouchingBar = false }
        moveHandle(handle, to: (handle == 0 ? now.stats.hp : now.stats.hp + now.stats.stamina) + step)
    }

    func setOff() {
        guard canDeal, let now = deal else { return }
        buzz(.tap)
        // 不等服务器，按下去它就跳。
        petPlay(.poke, 0.9)
        pet.hop(1)
        setOffAt = clock.now
        send(.dealt(now.stats))
    }
}
#endif
