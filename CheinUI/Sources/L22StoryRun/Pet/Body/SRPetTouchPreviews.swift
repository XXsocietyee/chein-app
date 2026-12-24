#if canImport(UIKit) && DEBUG
import SwiftUI
import UIKit

/// 预览用的假手指：五只一起，按同一个动作走一遍，隔一会儿再来一遍。走的就是真手势那条路，不另写一套。
@MainActor private final class SRPetTouchShow: ObservableObject {
    enum Act { case stand, press, right, upward, release, head, belly, many, foot, lift, toss, drop, sleep, wander, talk }
    let stages: [SRPetTouchStage]

    init(look: DGLook, tone: SRGroundTone, camera: DGCamera) {
        // 前排三只，后排两只，互相不挡。
        let far = camera.distance(atScreenY: camera.height * 0.58), close = camera.distance(atScreenY: camera.height * 0.86)
        let places = [DGGround(distance: close, x: -0.33), DGGround(distance: close, x: 0), DGGround(distance: close, x: 0.33), DGGround(distance: far, x: -0.24), DGGround(distance: far, x: 0.24)]
        stages = zip(DGPet.allCases, places).map { pet, at in
            let spot = DGGround(distance: at.distance, x: at.x * camera.width / camera.scale(at: at.distance)), body = SRPetController(pet: pet, camera: camera, spot: spot)
            body.tall = 118 / camera.scale(at: at.distance); body.wet = tone.wet
            let stage = SRPetTouchStage(controller: body, home: spot, look: look)
            stage.roams = false
            return stage
        }
    }

    func run(_ act: Act) async {
        while !Task.isCancelled {
            for s in stages { Task { await self.play(act, s) } }
            try? await Task.sleep(for: .seconds(act == .stand || act == .sleep ? 60 : 4.5))
        }
    }
    /// 它身上这一处在屏幕哪里，按它自己的个子算。
    private func at(_ s: SRPetTouchStage, _ u: Double, _ v: Double) -> CGPoint {
        let c = s.controller, p = c.camera.project(c.spot, height: c.body.height + v * c.tall * c.shape.tall)
        return CGPoint(x: p.x + u * c.tall * p.scale, y: p.y)
    }
    private func wait(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
    private func tap(_ s: SRPetTouchStage, _ u: Double, _ v: Double) async { let p = at(s, u, v); s.down(p); await wait(60); s.up(p) }
    private func rub(_ s: SRPetTouchStage, dx: Double, dy: Double, times: Int, lets: Bool) async {
        var p = at(s, 0, 0.55); s.down(p)
        for i in 0..<times {
            let sign = i / 8 % 2 == 0 ? 1.0 : -0.6
            p.x += dx * sign; p.y += dy * sign; s.move(p); await wait(16)
        }
        if lets { s.up(p) } else { await wait(900); s.cancel() }
    }
    private func raise(_ s: SRPetTouchStage, _ steps: Int, _ dy: Double) async -> CGPoint {
        var p = at(s, 0, 0.6); s.down(p); await wait(420)
        for _ in 0..<steps { p.y -= dy; s.move(p); await wait(16) }
        return p
    }
    private func play(_ act: Act, _ s: SRPetTouchStage) async {
        switch act {
        case .stand: break
        case .press: let p = at(s, 0.1, 0.5); s.down(p); await wait(300); s.cancel()
        case .right: await rub(s, dx: 5, dy: 0, times: 44, lets: false)
        case .upward: await rub(s, dx: 0, dy: -4, times: 44, lets: false)
        case .release: await rub(s, dx: 6, dy: 0, times: 40, lets: true)
        case .head: await tap(s, 0, 0.93)
        case .belly: await tap(s, 0.12, 0.5)
        case .many: for _ in 0..<4 { await tap(s, 0.1, 0.5); await wait(520) }
        case .foot: await tap(s, 0, 0.08)
        case .lift: var p = await raise(s, 24, 5); for i in 0..<90 { p.x += cos(Double(i) / 9) * 5; s.move(p); await wait(16) }; await wait(140); s.up(p)
        case .toss: var p = await raise(s, 12, 4); for _ in 0..<6 { p.x += 2; p.y -= 9; s.move(p); await wait(16) }; s.up(p)
        case .drop: let p = await raise(s, 40, 7); await wait(700); s.up(p)
        case .sleep: s.controller.play(.sleep, duration: nil)
        case .wander:
            s.controller.walk(to: DGGround(distance: s.home.distance + 6, x: s.home.x + 1.5), speed: 24)
            await wait(1100); s.controller.play(.sniff, duration: 1.3); await wait(1300); s.controller.walk(to: s.home, speed: 20)
        case .talk: s.speak("左边一点……")
        }
    }
}

private struct SRPetTouchDemo: View {
    let look: DGLook, act: SRPetTouchShow.Act
    @State private var show: SRPetTouchShow?
    private var tone: SRGroundTone { .make(look: look, palette: .standard) }
    var body: some View {
        GeometryReader { box in
            let camera = DGCamera(width: box.size.width, height: box.size.height)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center)
                SRGroundView(tone: tone, camera: camera, scroll: SRGroundScroll(), light: SRGroundLight())
                if let show {
                    // 后排的先画。真手指也能碰。
                    ForEach(Array(show.stages.indices.reversed()), id: \.self) { i in
                        SRPetView(controller: show.stages[i].controller); SRPetTouchView(stage: show.stages[i])
                    }
                }
            }
            .onAppear { if show == nil { show = SRPetTouchShow(look: look, tone: tone, camera: camera) } }
            .task(id: show == nil) { await show?.run(act) }
            .onDisappear { show?.stages.forEach { $0.close() } }
        }.ignoresSafeArea().environment(\.srPetBubble, .of(look))
    }
}

#Preview("星尘-默认-站") { SRPetTouchDemo(look: .stardust, act: .stand) }
#Preview("星尘-默认-按住") { SRPetTouchDemo(look: .stardust, act: .press) }
#Preview("星尘-默认-往右摸") { SRPetTouchDemo(look: .stardust, act: .right) }
#Preview("星尘-默认-往上摸") { SRPetTouchDemo(look: .stardust, act: .upward) }
#Preview("星尘-默认-松手") { SRPetTouchDemo(look: .stardust, act: .release) }
#Preview("星尘-默认-点头") { SRPetTouchDemo(look: .stardust, act: .head) }
#Preview("星尘-默认-点肚子") { SRPetTouchDemo(look: .stardust, act: .belly) }
#Preview("星尘-默认-连点") { SRPetTouchDemo(look: .stardust, act: .many) }
#Preview("星尘-默认-点脚") { SRPetTouchDemo(look: .stardust, act: .foot) }
#Preview("星尘-默认-拎") { SRPetTouchDemo(look: .stardust, act: .lift) }
#Preview("星尘-默认-扔") { SRPetTouchDemo(look: .stardust, act: .toss) }
#Preview("星尘-默认-摔") { SRPetTouchDemo(look: .stardust, act: .drop) }
#Preview("星尘-默认-睡") { SRPetTouchDemo(look: .stardust, act: .sleep) }
#Preview("星尘-默认-溜达") { SRPetTouchDemo(look: .stardust, act: .wander) }
#Preview("星尘-默认-说话") { SRPetTouchDemo(look: .stardust, act: .talk) }
#Preview("纸本-默认-站") { SRPetTouchDemo(look: .paper, act: .stand) }
#Preview("纸本-默认-按住") { SRPetTouchDemo(look: .paper, act: .press) }
#Preview("纸本-默认-往右摸") { SRPetTouchDemo(look: .paper, act: .right) }
#Preview("纸本-默认-往上摸") { SRPetTouchDemo(look: .paper, act: .upward) }
#Preview("纸本-默认-松手") { SRPetTouchDemo(look: .paper, act: .release) }
#Preview("纸本-默认-点头") { SRPetTouchDemo(look: .paper, act: .head) }
#Preview("纸本-默认-点肚子") { SRPetTouchDemo(look: .paper, act: .belly) }
#Preview("纸本-默认-连点") { SRPetTouchDemo(look: .paper, act: .many) }
#Preview("纸本-默认-点脚") { SRPetTouchDemo(look: .paper, act: .foot) }
#Preview("纸本-默认-拎") { SRPetTouchDemo(look: .paper, act: .lift) }
#Preview("纸本-默认-扔") { SRPetTouchDemo(look: .paper, act: .toss) }
#Preview("纸本-默认-摔") { SRPetTouchDemo(look: .paper, act: .drop) }
#Preview("纸本-默认-睡") { SRPetTouchDemo(look: .paper, act: .sleep) }
#Preview("纸本-默认-溜达") { SRPetTouchDemo(look: .paper, act: .wander) }
#Preview("纸本-默认-说话") { SRPetTouchDemo(look: .paper, act: .talk) }
#endif
