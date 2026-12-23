#if canImport(UIKit) && DEBUG
import SwiftUI

/// 预览用的一场：五层照真的叠，停在给定的时刻，和网页同一时刻并排看。freeze 是 nil 就真的演一遍，点一下收场再来。
private struct SRWinBench: View {
    let look: DGLook, palette: DGPalette, tier: SRWinTier, kind: DGRollKind
    var freeze: Double?
    var again = false, luck = 1, reduced = false, pet = DGPet.peng
    @State private var actors: Stand?
    @State private var round = 0

    @MainActor private final class Stand {
        let win: SRWinStage, dice: SRDieStage, pet: SRPetController
        init(look: DGLook, palette: DGPalette, camera: DGCamera, pet: DGPet, need: Int, luck: Int) {
            win = SRWinStage(look: look, palette: palette, camera: camera)
            dice = SRDieStage(look: look, palette: palette, camera: camera, luck: luck, rival: need)
            self.pet = SRPetController(pet: pet, camera: camera, spot: DGGround(distance: camera.distance(atScreenY: camera.line(0.4)), x: -2.5))
            win.die = dice.player; win.rival = dice.rival; win.pet = self.pet; win.turnsPet = false
        }
    }

    private var need: Int { switch kind { case .first: 11; case .mid: 16; case .end: 22 } }
    private var receipt: DGReceipt {
        let total = switch tier { case .edge: need; case .win: need + 3; case .big: need + 7; case .crit: 20; case .near: need - 1; case .far: need - 8; case .lucky: 1 }
        let natural = switch tier { case .crit: 20; case .lucky: 1; default: min(19, total) }
        return DGReceipt(natural: natural, total: total, passed: tier.passed, lucky: tier == .lucky, critical: tier == .crit, rerolled: false,
                         after: DGStats(hp: 3, stamina: 5, luck: tier == .lucky ? luck : 0), canReroll: again)
    }

    var body: some View {
        GeometryReader { box in
            let camera = DGCamera(width: box.size.width, height: box.size.height), tone = SRGroundTone.make(look: look, palette: palette)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center)
                if let actors {
                    ZStack(alignment: .topLeading) {
                        SRGroundView(tone: tone, camera: camera, scroll: SRGroundScroll(), light: SRGroundLight(pet: actors.pet.spot))
                        SRWinLayer(stage: actors.win)
                        SRPetView(controller: actors.pet).winPetLight(actors.win)
                        SRDieLayer(stage: actors.dice, enabled: false)
                        SRWinFront(stage: actors.win)
                    }
                    .winLens(actors.win)
                }
            }
            .task(id: round) {
                guard box.size.width > 0 else { return }
                let s = actors ?? Stand(look: look, palette: palette, camera: camera, pet: pet, need: need, luck: tier == .lucky ? luck : 0)
                actors = s
                try? await Task.sleep(for: .milliseconds(500))     // 等画布起来
                s.dice.reduced = true
                s.dice.player.appear(falling: false)
                await s.dice.player.settle(on: receipt.natural, tense: 0)
                if receipt.total != receipt.natural { s.dice.player.setFace(String(receipt.total)) }
                s.dice.reduced = false
                if reduced { s.win.reduced = true }
                if let freeze { s.win.freeze(at: freeze, receipt: receipt, need: need, kind: kind, elapsed: 0.4, canReroll: again); return }
                await s.win.play(receipt: receipt, need: need, kind: kind, elapsed: 0.4, canReroll: again)
                try? await Task.sleep(for: .seconds(1))
                await s.win.leave()
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { s.dice.setRival(need); s.win.rival = s.dice.rival; s.dice.player.reset(); round += 1 }
            }
        }
        .ignoresSafeArea()
    }
}

/// 没有 Metal 的样子，直接看二维画法。
private struct SRWinPlainBench: View {
    @State private var stage = SRWinStage(look: .paper, palette: .white, camera: DGCamera(width: 393, height: 852))
    var body: some View {
        ZStack {
            Color(white: 0.92)
            SRWinPlain(stage: stage, part: .back)
            SRWinPlain(stage: stage, part: .front)
        }
        .frame(width: 393, height: 852)
        .task {
            let receipt = DGReceipt(natural: 9, total: 14, passed: false, lucky: false, critical: false, rerolled: false, after: DGStats(hp: 3, stamina: 5, luck: 0))
            stage.freeze(at: 1.3, receipt: receipt, need: 16, kind: .mid, elapsed: 0.4, canReroll: false)
        }
    }
}

#Preview("星尘-默认-险胜") { SRWinBench(look: .stardust, palette: .standard, tier: .edge, kind: .first, freeze: 1.55) }
#Preview("星尘-红-赢") { SRWinBench(look: .stardust, palette: .red, tier: .win, kind: .mid, freeze: 0.9) }
#Preview("星尘-黄-大胜") { SRWinBench(look: .stardust, palette: .yellow, tier: .big, kind: .end, freeze: 0.75) }
#Preview("星尘-蓝-掷出 20") { SRWinBench(look: .stardust, palette: .blue, tier: .crit, kind: .first, freeze: 1.2) }
#Preview("星尘-白-差一点") { SRWinBench(look: .stardust, palette: .white, tier: .near, kind: .mid, freeze: 1.3) }
#Preview("星尘-默认-差很多") { SRWinBench(look: .stardust, palette: .standard, tier: .far, kind: .end, freeze: 1.2) }
#Preview("星尘-红-幸运") { SRWinBench(look: .stardust, palette: .red, tier: .lucky, kind: .mid, freeze: 1.4) }

#Preview("纸本-白-险胜") { SRWinBench(look: .paper, palette: .white, tier: .edge, kind: .first, freeze: 1.55) }
#Preview("纸本-默认-赢") { SRWinBench(look: .paper, palette: .standard, tier: .win, kind: .mid, freeze: 0.9) }
#Preview("纸本-红-大胜") { SRWinBench(look: .paper, palette: .red, tier: .big, kind: .end, freeze: 0.75) }
#Preview("纸本-黄-掷出 20") { SRWinBench(look: .paper, palette: .yellow, tier: .crit, kind: .first, freeze: 1.2) }
#Preview("纸本-蓝-差一点") { SRWinBench(look: .paper, palette: .blue, tier: .near, kind: .mid, freeze: 1.3) }
#Preview("纸本-白-差很多") { SRWinBench(look: .paper, palette: .white, tier: .far, kind: .end, freeze: 1.2) }
#Preview("纸本-默认-幸运") { SRWinBench(look: .paper, palette: .standard, tier: .lucky, kind: .mid, freeze: 1.4) }

#Preview("末世-默认-险胜") { SRWinBench(look: .survival, palette: .standard, tier: .edge, kind: .first, freeze: 1.55) }
#Preview("末世-蓝-赢") { SRWinBench(look: .survival, palette: .blue, tier: .win, kind: .mid, freeze: 0.9) }
#Preview("末世-黄-大胜") { SRWinBench(look: .survival, palette: .yellow, tier: .big, kind: .end, freeze: 0.75) }
#Preview("末世-红-掷出 20") { SRWinBench(look: .survival, palette: .red, tier: .crit, kind: .first, freeze: 1.2) }
#Preview("末世-白-差一点") { SRWinBench(look: .survival, palette: .white, tier: .near, kind: .mid, freeze: 1.3) }
#Preview("末世-默认-差很多") { SRWinBench(look: .survival, palette: .standard, tier: .far, kind: .end, freeze: 1.2) }
#Preview("末世-蓝-幸运") { SRWinBench(look: .survival, palette: .blue, tier: .lucky, kind: .mid, freeze: 1.4) }

#Preview("城市-默认-险胜") { SRWinBench(look: .cyber, palette: .standard, tier: .edge, kind: .first, freeze: 1.55) }
#Preview("城市-白-赢") { SRWinBench(look: .cyber, palette: .white, tier: .win, kind: .mid, freeze: 0.9) }
#Preview("城市-红-大胜") { SRWinBench(look: .cyber, palette: .red, tier: .big, kind: .end, freeze: 0.75) }
#Preview("城市-黄-掷出 20") { SRWinBench(look: .cyber, palette: .yellow, tier: .crit, kind: .first, freeze: 1.2) }
#Preview("城市-蓝-差一点") { SRWinBench(look: .cyber, palette: .blue, tier: .near, kind: .mid, freeze: 1.3) }
#Preview("城市-默认-差很多") { SRWinBench(look: .cyber, palette: .standard, tier: .far, kind: .end, freeze: 1.2) }
#Preview("城市-白-幸运") { SRWinBench(look: .cyber, palette: .white, tier: .lucky, kind: .mid, freeze: 1.4) }
#Preview("星尘-默认-幸运满五颗") { SRWinBench(look: .stardust, palette: .standard, tier: .lucky, kind: .end, freeze: 2, luck: 5) }
#Preview("纸本-白-幸运满五颗") { SRWinBench(look: .paper, palette: .white, tier: .lucky, kind: .end, freeze: 2, luck: 5) }
#Preview("末世-蓝-幸运满五颗") { SRWinBench(look: .survival, palette: .blue, tier: .lucky, kind: .end, freeze: 2, luck: 5) }
#Preview("城市-默认-幸运满五颗") { SRWinBench(look: .cyber, palette: .standard, tier: .lucky, kind: .end, freeze: 2, luck: 5) }
#Preview("末世-蓝-光正倒着流回来") { SRWinBench(look: .survival, palette: .blue, tier: .lucky, kind: .first, freeze: 0.78) }
#Preview("星尘-默认-光正往前走") { SRWinBench(look: .stardust, palette: .standard, tier: .edge, kind: .first, freeze: 0.5) }
#Preview("城市-默认-放开那一下") { SRWinBench(look: .cyber, palette: .standard, tier: .edge, kind: .mid, freeze: 0.9) }
#Preview("纸本-默认-差一点还能重掷") { SRWinBench(look: .paper, palette: .standard, tier: .near, kind: .mid, freeze: 1.6, again: true) }
#Preview("星尘-蓝-结尾输了走过来") { SRWinBench(look: .stardust, palette: .blue, tier: .far, kind: .end, freeze: 2.2, pet: .gudu) }
#Preview("星尘-默认-减弱动态赢") { SRWinBench(look: .stardust, palette: .standard, tier: .win, kind: .mid, freeze: 0, reduced: true) }
#Preview("城市-红-减弱动态输") { SRWinBench(look: .cyber, palette: .red, tier: .near, kind: .mid, freeze: 0, reduced: true) }
#Preview("星尘-默认-从头演") { SRWinBench(look: .stardust, palette: .standard, tier: .edge, kind: .first) }
#Preview("纸本-红-从头演") { SRWinBench(look: .paper, palette: .red, tier: .lucky, kind: .mid, luck: 5, pet: .douya) }
#Preview("末世-蓝-从头演") { SRWinBench(look: .survival, palette: .blue, tier: .crit, kind: .end, pet: .mashu) }
#Preview("城市-默认-从头演输") { SRWinBench(look: .cyber, palette: .standard, tier: .near, kind: .end, pet: .mian) }
#Preview("星尘-黄-豆芽的影子") { SRWinBench(look: .stardust, palette: .yellow, tier: .win, kind: .mid, freeze: 0.9, pet: .douya) }
#Preview("纸本-白-咕嘟的影子") { SRWinBench(look: .paper, palette: .white, tier: .win, kind: .mid, freeze: 0.9, pet: .gudu) }
#Preview("末世-蓝-麻薯的影子") { SRWinBench(look: .survival, palette: .blue, tier: .win, kind: .mid, freeze: 0.9, pet: .mashu) }
#Preview("城市-默认-绵绵的影子") { SRWinBench(look: .cyber, palette: .standard, tier: .win, kind: .mid, freeze: 0.9, pet: .mian) }
#Preview("纸本-白-没有 Metal") { SRWinPlainBench() }
#endif
