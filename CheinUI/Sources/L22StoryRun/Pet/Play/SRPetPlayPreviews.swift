#if DEBUG && canImport(UIKit)
import SwiftUI
import UIKit

private enum SRPetPlayMoment { case start, middle, won, lost }

/// 一局小游戏的三个时刻：开始、玩到一半、赢了。样例只用《最后一件失物》那几件东西。
private struct SRPetPlayTry: View {
    let moment: SRPetPlayMoment
    @StateObject private var stage: SRPetPlayStage
    @State private var haptics = SRFeelHaptics(isEnabled: { true })
    init(_ look: DGLook, _ palette: DGPalette, _ game: String, _ moment: SRPetPlayMoment, pet: DGPet = .peng, object: String = "radio", part: String? = "knob", carry: SRPetModePaper = .note, person: SRPetPlayPerson? = nil) {
        self.moment = moment
        let stop = SRPetModeStop(number: 3, leg: SRPetModeLeg(hasGame: true, object: object, part: part, game: game), carry: carry, count: 7)
        _stage = StateObject(wrappedValue: SRPetPlayStage(stop: stop, pet: pet, tone: .make(look: look, palette: palette), palette: palette, person: person, seed: 7))
    }
    var body: some View {
        SRPetPlayView(stage: stage).environment(\.srPetBubble, .of(stage.tone.look)).task {
            stage.feel = haptics
            stage.onWin = { stage.gift = SRPetModeGift(stop: 3, k: .hint, n: 1) }
            try? await Task.sleep(for: .seconds(0.8))
            switch moment {
            case .start: break
            // 替他玩几步，停在半路上。
            case .middle: for _ in 0..<9 { stage.assist(); try? await Task.sleep(for: .seconds(0.4)); if stage.meter.isHalf || stage.outcome != nil { break } }
            case .won: stage.previewEnd(true)
            case .lost: stage.previewEnd(false)
            }
        }
    }
}
private extension SRPetModeMeter { var isHalf: Bool { switch self { case .none: false; case .bar(let u): u >= 0.5; case .pips(let n, let all, let rival): rival == nil && n * 2 >= all || (rival ?? 0) + n > 0 && rival != nil } } }

private let person = SRPetPlayPerson(name: "套娃", way: .ask, facts: [
    SRPetPlayFact(id: "a", ask: "你在这儿多久了？", say: "比这排架子还久。", back: [SRPetPlayReply(text: "那你都看见了？", say: "看见不等于记得。", flag: "trust"), SRPetPlayReply(text: "辛苦了。", say: "头一回有人这么说。", flag: "kind")]),
    SRPetPlayFact(id: "b", ask: "谁把它放在最里头的？", say: "走得很慢的一个人。"), SRPetPlayFact(id: "c", ask: nil, say: "这把钥匙，我见过。", need: "key")
], things: [SRPetPlayThingShown(id: "key", name: "铜钥匙", part: "key"), SRPetPlayThingShown(id: "scarf", name: "一条旧围巾", part: nil)], roads: [SRPetPlayRoad(need: "c", text: "从后门走")])

#Preview("星尘-默认-摇-开始") { SRPetPlayTry(.stardust, .standard, "turn", .start, object: "gramo", part: "crank") }
#Preview("星尘-默认-摇-一半") { SRPetPlayTry(.stardust, .standard, "turn", .middle, object: "well", part: "bucket") }
#Preview("星尘-默认-摇-赢了") { SRPetPlayTry(.stardust, .standard, "turn", .won, object: "gramo", part: "crank") }
#Preview("纸本-黄-敲-开始") { SRPetPlayTry(.paper, .yellow, "code", .start, object: "telegraph") }
#Preview("纸本-黄-敲-一半") { SRPetPlayTry(.paper, .yellow, "code", .middle, object: "gate", part: "ring") }
#Preview("纸本-黄-敲-赢了") { SRPetPlayTry(.paper, .yellow, "code", .won, object: "gate", part: "ring") }
#Preview("城市-蓝-正点-开始") { SRPetPlayTry(.cyber, .blue, "strike", .start, object: "clock", part: "hand") }
#Preview("城市-蓝-正点-一半") { SRPetPlayTry(.cyber, .blue, "strike", .middle, object: "seal", part: "brush") }
#Preview("城市-蓝-正点-赢了") { SRPetPlayTry(.cyber, .blue, "strike", .won, object: "clock", part: "hand") }
#Preview("末世-默认-接-开始") { SRPetPlayTry(.survival, .standard, "catch", .start, object: "frame", part: nil, carry: .stamp) }
#Preview("末世-默认-接-一半") { SRPetPlayTry(.survival, .standard, "catch", .middle, object: "tree", part: "leaf", carry: .sketch) }
#Preview("末世-默认-接-赢了") { SRPetPlayTry(.survival, .standard, "catch", .won, object: "frame", part: nil, carry: .sketch) }
#Preview("纸本-蓝-藏-开始") { SRPetPlayTry(.paper, .blue, "hide", .start, pet: .douya, object: "portico", part: "wing") }
#Preview("纸本-蓝-藏-一半") { SRPetPlayTry(.paper, .blue, "hide", .middle, pet: .douya, object: "portico", part: "wing") }
#Preview("纸本-蓝-藏-赢了") { SRPetPlayTry(.paper, .blue, "hide", .won, pet: .douya, object: "portico", part: "wing") }
#Preview("星尘-黄-拍-开始") { SRPetPlayTry(.stardust, .yellow, "pose", .start, object: "camera", part: "film") }
#Preview("星尘-黄-拍-一半") { SRPetPlayTry(.stardust, .yellow, "pose", .middle, object: "camera", part: "film") }
#Preview("星尘-黄-拍-没成") { SRPetPlayTry(.stardust, .yellow, "pose", .lost, object: "camera", part: "film") }
#Preview("末世-黄-对-开始") { SRPetPlayTry(.survival, .yellow, "fit", .start, pet: .gudu, object: "frame", part: "lens") }
#Preview("末世-黄-对-一半") { SRPetPlayTry(.survival, .yellow, "fit", .middle, pet: .gudu, object: "frame", part: "lens") }
#Preview("末世-黄-对-赢了") { SRPetPlayTry(.survival, .yellow, "fit", .won, pet: .gudu, object: "frame", part: "lens") }
#Preview("城市-黄-投-开始") { SRPetPlayTry(.cyber, .yellow, "toss", .start, object: "mailbox", part: "stamp", carry: .letter) }
#Preview("城市-黄-投-一半") { SRPetPlayTry(.cyber, .yellow, "toss", .middle, object: "mailbox", part: "stamp", carry: .letter) }
#Preview("城市-黄-投-赢了") { SRPetPlayTry(.cyber, .yellow, "toss", .won, object: "mailbox", part: "stamp", carry: .letter) }
#Preview("末世-红-跳-开始") { SRPetPlayTry(.survival, .red, "hop", .start, pet: .mashu, object: "crate", part: "rope") }
#Preview("末世-红-跳-一半") { SRPetPlayTry(.survival, .red, "hop", .middle, pet: .mashu, object: "crate", part: "rope") }
#Preview("末世-红-跳-赢了") { SRPetPlayTry(.survival, .red, "hop", .won, pet: .mashu, object: "crate", part: "rope") }
#Preview("星尘-蓝-木头人-开始") { SRPetPlayTry(.stardust, .blue, "light", .start, object: "robot", part: "windkey") }
#Preview("星尘-蓝-木头人-一半") { SRPetPlayTry(.stardust, .blue, "light", .middle, object: "robot", part: "windkey") }
#Preview("星尘-蓝-木头人-赢了") { SRPetPlayTry(.stardust, .blue, "light", .won, object: "robot", part: "windkey") }
#Preview("纸本-默认-比大小-开始") { SRPetPlayTry(.paper, .standard, "dice", .start, pet: .mian, object: "doll", part: "coin") }
#Preview("纸本-默认-比大小-一半") { SRPetPlayTry(.paper, .standard, "dice", .middle, pet: .mian, object: "doll", part: "coin") }
#Preview("纸本-默认-比大小-赢了") { SRPetPlayTry(.paper, .standard, "dice", .won, pet: .mian, object: "doll", part: "coin") }
#Preview("末世-白-数秒-开始") { SRPetPlayTry(.survival, .white, "watch", .start, object: "meter", part: "bulb") }
#Preview("末世-白-数秒-一半") { SRPetPlayTry(.survival, .white, "watch", .middle, object: "meter", part: "bulb") }
#Preview("末世-白-数秒-赢了") { SRPetPlayTry(.survival, .white, "watch", .won, object: "meter", part: "bulb") }
#Preview("城市-白-二十面骰-开始") { SRPetPlayTry(.cyber, .white, "d20", .start, object: "safe", part: "key") }
#Preview("城市-白-二十面骰-掷了") { SRPetPlayTry(.cyber, .white, "d20", .middle, object: "safe", part: "key") }
#Preview("城市-白-二十面骰-赢了") { SRPetPlayTry(.cyber, .white, "d20", .won, object: "safe", part: "key") }
#Preview("纸本-红-问-开始") { SRPetPlayTry(.paper, .red, "", .start, object: "doll", person: person) }
#Preview("末世-蓝-问-赢了") { SRPetPlayTry(.survival, .blue, "", .won, object: "robot", person: person) }
#Preview("星尘-红-没有模型的东西") { SRPetPlayTry(.stardust, .red, "toss", .start, object: "旧棚子", part: nil) }

/// 路尽头的二十二件，一屏看完，都在动。
private struct SRPetPlayShelf: View {
    let look: DGLook, palette: DGPalette
    var body: some View {
        let tone = SRGroundTone.make(look: look, palette: palette)
        TimelineView(.animation) { now in
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                    ForEach(SRPetModeThing.allCases, id: \.self) { thing in
                        VStack(spacing: 4) {
                            Canvas { c, size in
                                let t = now.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60), k = min(size.width / (thing.size.width * 1.35), size.height / (thing.size.height * 1.15))
                                var rig = SRPetPlayRig(thing), d = c
                                rig.step(t); for _ in 0..<30 { rig.turn(5, t.truncatingRemainder(dividingBy: 6) / 30) }
                                rig.lift(0.5 + 0.5 * sin(t)); if sin(t * 2) > 0 { rig.hit(true) }; rig.open(0.5 + 0.5 * sin(t)); rig.point(clock: t)
                                d.translateBy(x: size.width / 2, y: size.height - 6); d.scaleBy(x: k, y: -k)
                                SRPetPlaySketch.of(thing).draw(d, rig: rig)
                            }.frame(height: 130)
                            Text(thing.name).font(.caption).foregroundStyle(SRGroundRGB(hex: tone.ink).color)
                        }
                    }
                }.padding()
            }
        }.background(SRGroundRGB(hex: tone.ground).color)
    }
}
#Preview("纸本-默认-二十二件东西") { SRPetPlayShelf(look: .paper, palette: .standard) }
#Preview("末世-白-二十二件东西") { SRPetPlayShelf(look: .survival, palette: .white) }

/// 动手模块：四套主题、三种材质。
private struct SRPetPlayKitTry: View {
    let look: DGLook, variant: Int, steps: [SRPetPlayKitView.Step]
    @State private var done = false
    init(_ look: DGLook, _ variant: Int = 0, _ steps: SRPetModeKitContent...) { self.look = look; self.variant = variant; self.steps = steps.map { SRPetPlayKitView.Step($0) } }
    var body: some View {
        let colors = SRPetModeColors(.make(look: look, palette: .standard))
        SRPetPlayKitView(steps: steps, look: look, colors: colors, variant: variant, feel: { _ in }, say: { _ in }, onSolved: { done = true })
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(colors.ground.color).opacity(done ? 0.4 : 1)
    }
}
private let unpack = SRPetModeKitContent.unpack(screws: 3, items: ["旧手套", "磨花的硬币", "手帕"])
private let trim = SRPetModeKitContent.trim(text: "流星只带得走六个字请你快一点想好", keep: 6, need: [SRPetModeNeed(has: ["六", "字"], say: "几个字？")])
private let dial = SRPetModeKitContent.dial(rows: [SRPetModeRow(ask: "几把椅子", answer: 2), SRPetModeRow(ask: "几盏灯", answer: 3), SRPetModeRow(ask: "几扇窗", answer: 1)], known: "7", picture: nil)
private let overlay = SRPetModeKitContent.overlay(before: URL(fileURLWithPath: "/old"), after: URL(fileURLWithPath: "/new"))
private let join = SRPetModeKitContent.join(picture: URL(fileURLWithPath: "/map"), columns: 3, rows: 2, ratio: 0.66)
#Preview("星尘-星图-拆开") { SRPetPlayKitTry(.stardust, 0, unpack) }
#Preview("星尘-神话-拆开") { SRPetPlayKitTry(.stardust, 1, unpack) }
#Preview("星尘-天文台-拆开") { SRPetPlayKitTry(.stardust, 2, unpack) }
#Preview("纸本-书信-拆开") { SRPetPlayKitTry(.paper, 0, unpack) }
#Preview("纸本-档案-拆开") { SRPetPlayKitTry(.paper, 1, unpack) }
#Preview("纸本-旧物-拆开") { SRPetPlayKitTry(.paper, 2, unpack) }
#Preview("末世-荒野-拆开") { SRPetPlayKitTry(.survival, 0, unpack) }
#Preview("末世-避难所-拆开") { SRPetPlayKitTry(.survival, 1, unpack) }
#Preview("末世-工厂-拆开") { SRPetPlayKitTry(.survival, 2, unpack) }
#Preview("城市-夜市-拆开") { SRPetPlayKitTry(.cyber, 0, unpack) }
#Preview("城市-机房-拆开") { SRPetPlayKitTry(.cyber, 1, unpack) }
#Preview("城市-街机-拆开") { SRPetPlayKitTry(.cyber, 2, unpack) }
#Preview("星尘-默认-删字") { SRPetPlayKitTry(.stardust, 0, trim) }
#Preview("纸本-默认-删字") { SRPetPlayKitTry(.paper, 0, trim) }
#Preview("末世-默认-删字") { SRPetPlayKitTry(.survival, 0, trim) }
#Preview("城市-默认-删字") { SRPetPlayKitTry(.cyber, 0, trim) }
#Preview("星尘-默认-对照") { SRPetPlayKitTry(.stardust, 0, overlay) }
#Preview("纸本-默认-对照") { SRPetPlayKitTry(.paper, 0, overlay) }
#Preview("末世-默认-对照") { SRPetPlayKitTry(.survival, 0, overlay) }
#Preview("城市-默认-对照") { SRPetPlayKitTry(.cyber, 0, overlay) }
#Preview("星尘-默认-数一数") { SRPetPlayKitTry(.stardust, 0, dial) }
#Preview("纸本-默认-数一数") { SRPetPlayKitTry(.paper, 0, dial) }
#Preview("末世-默认-数一数") { SRPetPlayKitTry(.survival, 0, dial) }
#Preview("城市-默认-数一数") { SRPetPlayKitTry(.cyber, 0, dial) }
#Preview("星尘-默认-拼合") { SRPetPlayKitTry(.stardust, 0, join) }
#Preview("纸本-默认-拼合") { SRPetPlayKitTry(.paper, 0, join) }
#Preview("末世-默认-拼合") { SRPetPlayKitTry(.survival, 0, join) }
#Preview("城市-默认-拼合") { SRPetPlayKitTry(.cyber, 0, join) }
#Preview("纸本-默认-连着玩") { SRPetPlayKitTry(.paper, 0, unpack, dial) }
#endif
