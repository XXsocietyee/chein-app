#if canImport(UIKit) && DEBUG
import SwiftUI

/// 预览用的一场：自己当服务器，手一松过一会儿给点数。
private struct SRDieBench: View {
    enum Scene { case waiting, luck(Int), rolling, settled(Int), light(Int, DGDieLight), burn, total(String), back, live }

    let look: DGLook, palette: DGPalette, scene: Scene
    var reduced = false
    @State private var stage: SRDieStage?

    var body: some View {
        GeometryReader { g in
            ZStack {
                Color(.sRGB, red: ground.x, green: ground.y, blue: ground.z).ignoresSafeArea()
                if let stage {
                    SRDieLayer(stage: stage, onToss: { answer(stage) })
                }
            }
            .task {
                guard stage == nil, g.size.width > 0 else { return }
                let s = SRDieStage(look: look, palette: palette, camera: DGCamera(width: g.size.width, height: g.size.height), luck: luck, rival: 16)
                stage = s
                try? await Task.sleep(for: .milliseconds(500))     // 等画布起来
                if reduced { s.reduced = true }
                await play(s)
            }
        }
    }

    private var ground: SIMD3<Double> {
        SRDieSkin.rgb(look == .paper || palette == .white ? "#d9cdb4" : "#14161c")
    }

    private var luck: Int {
        switch scene { case .luck(let n): n; case .burn: 5; case .light(_, .lucky): 4; default: 0 }
    }

    private func answer(_ s: SRDieStage) {
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            await s.player.settle(on: Int.random(in: 1...20), tense: 0.6)
        }
    }

    private func play(_ s: SRDieStage) async {
        let p = s.player
        p.appear(falling: true)
        try? await Task.sleep(for: .milliseconds(1300))
        switch scene {
        case .waiting, .live: break
        case .luck(let n): await p.turn(toLuck: n, duration: 0.46)
        case .rolling: p.inviting = false; p.toss(velocityX: 0.6, velocityY: -1.6)
        case .settled(let n): await roll(p, n)
        case .light(let n, let o): await roll(p, n); try? await Task.sleep(for: .milliseconds(700)); p.light(o)
        case .burn: p.setLuck(0, duration: 0.6, burn: true)
        case .total(let t): await roll(p, 14); p.setFace(t)
        case .back: p.toss(velocityX: -0.8, velocityY: -1.8); try? await Task.sleep(for: .seconds(2)); await p.returnToHand()
        }
    }

    private func roll(_ p: SRDieController, _ n: Int) async {
        p.toss(velocityX: 0.5, velocityY: -1.7)
        await p.settle(on: n, tense: 0.8)
    }
}

#Preview("星尘-默认-等着拎") { SRDieBench(look: .stardust, palette: .standard, scene: .waiting) }
#Preview("星尘-蓝-拎起来扔") { SRDieBench(look: .stardust, palette: .blue, scene: .live) }
#Preview("星尘-默认-落定") { SRDieBench(look: .stardust, palette: .standard, scene: .settled(14)) }
#Preview("星尘-红-过了") { SRDieBench(look: .stardust, palette: .red, scene: .light(18, .passed)) }
#Preview("星尘-白-幸运五颗") { SRDieBench(look: .stardust, palette: .white, scene: .luck(5)) }
#Preview("星尘-黄-翻盘") { SRDieBench(look: .stardust, palette: .yellow, scene: .light(3, .lucky)) }
#Preview("纸本-白-等着拎") { SRDieBench(look: .paper, palette: .white, scene: .waiting) }
#Preview("纸本-默认-点数还没到") { SRDieBench(look: .paper, palette: .standard, scene: .rolling) }
#Preview("纸本-红-没过") { SRDieBench(look: .paper, palette: .red, scene: .light(4, .failed)) }
#Preview("纸本-黄-幸运三颗") { SRDieBench(look: .paper, palette: .yellow, scene: .luck(3)) }
#Preview("纸本-蓝-幸运烧光") { SRDieBench(look: .paper, palette: .blue, scene: .burn) }
#Preview("末世-黄-掷出二十") { SRDieBench(look: .survival, palette: .yellow, scene: .light(20, .critical)) }
#Preview("末世-默认-加成以后") { SRDieBench(look: .survival, palette: .standard, scene: .total("23")) }
#Preview("末世-白-幸运五颗") { SRDieBench(look: .survival, palette: .white, scene: .luck(5)) }
#Preview("末世-红-回到手里") { SRDieBench(look: .survival, palette: .red, scene: .back) }
#Preview("末世-蓝-落定") { SRDieBench(look: .survival, palette: .blue, scene: .settled(9)) }
#Preview("城市-默认-过了") { SRDieBench(look: .cyber, palette: .standard, scene: .light(17, .passed)) }
#Preview("城市-白-等着拎") { SRDieBench(look: .cyber, palette: .white, scene: .waiting) }
#Preview("城市-红-翻盘") { SRDieBench(look: .cyber, palette: .red, scene: .light(2, .lucky)) }
#Preview("城市-黄-幸运两颗") { SRDieBench(look: .cyber, palette: .yellow, scene: .luck(2)) }
#Preview("城市-蓝-减弱动态落定") { SRDieBench(look: .cyber, palette: .blue, scene: .settled(6), reduced: true) }
#Preview("城市-默认-静态画法") { SRDieFallbackBench() }

/// 没有 Metal 的样子，直接看静态画法。
private struct SRDieFallbackBench: View {
    @State private var stage = SRDieStage(look: .cyber, palette: .standard, camera: DGCamera(width: 393, height: 759), luck: 2, rival: 16)
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            SRDieStill(stage: stage)
        }
        .task {
            stage.reduced = true
            stage.player.appear(falling: false)
            await stage.player.settle(on: 14, tense: 0)
            stage.player.light(.passed)
        }
    }
}
#endif
