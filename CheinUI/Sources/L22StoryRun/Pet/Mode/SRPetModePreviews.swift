#if DEBUG && canImport(UIKit)
import SwiftUI
import UIKit

/// 预览用的假服务器：fails 次以后才通；有的站给提示，有的给幸运。
@MainActor private final class SRPetModeFake: SRPetModeServer {
    var fails: Int, gift: SRPetModeGift, deeds: [Int] = []
    init(fails: Int, gift: SRPetModeGift) { self.fails = fails; self.gift = gift }
    private func answer() async throws -> SRPetModeRecord {
        try await Task.sleep(for: .seconds(0.4))
        if fails > 0 { fails -= 1; throw URLError(.notConnectedToInternet) }
        return SRPetModeRecord(deeds: deeds, gifts: deeds.isEmpty ? [] : [gift])
    }
    func deed(stop: Int) async throws -> SRPetModeRecord { if fails == 0 { deeds = [stop] }; return try await answer() }
    func state() async throws -> SRPetModeRecord { try await answer() }
    func asked(stop: Int, line: Int) {}
}

private struct SRPetModeTry: View {
    let events: [SRPetModeEvent], ends: Bool?, asks: SRPetModeAsk?
    @State private var server: SRPetModeFake
    @StateObject private var stage: SRPetModeStage
    @State private var haptics = SRFeelHaptics(isEnabled: { true })

    init(_ look: DGLook, _ palette: DGPalette = .standard, pet: DGPet = .peng, object: String? = "radio", part: String? = "knob", game: String? = "turn", left: Int? = 200, total: Int? = 300, carry: SRPetModePaper = .note,
         count: Int? = 7, kit: SRPetModeKitContent? = nil, quiet: Bool = false, stowed: Bool = false, fails: Int = 0, gift: SRPetModeGift.Kind = .hint, n: Int = 1, ends: Bool? = nil, asks: SRPetModeAsk? = nil, _ events: [SRPetModeEvent] = []) {
        self.events = events; self.ends = ends; self.asks = asks
        _server = State(initialValue: SRPetModeFake(fails: fails, gift: SRPetModeGift(stop: 1, k: gift, n: n)))
        let stop = SRPetModeStop(number: 1, leg: SRPetModeLeg(hasGame: game != nil, object: object, part: part, game: game, metersLeft: left, metersTotal: total), carry: carry, count: count, kit: kit, isQuiet: quiet)
        _stage = StateObject(wrappedValue: SRPetModeStage(stop: stop, pet: pet, tone: .make(look: look, palette: palette), isStowed: stowed))
    }
    var body: some View {
        ZStack {
            stage.colors.ground.color.ignoresSafeArea()
            Text(String(repeating: "架子上的东西都挂着签。只有最里头那一件，没有。\n\n", count: 6)).font(.title3).foregroundStyle(stage.colors.ink.color).padding(24)
            SRPetModeHost(stage: stage, walksIn: true)
        }
        .environment(\.srPetBubble, .of(stage.tone.look))
        .task {
            stage.server = server; stage.feel = haptics
            for e in events { try? await Task.sleep(for: .seconds(0.6)); stage.send(e) }
            if let ends { try? await Task.sleep(for: .seconds(0.6)); stage.scene?.game?.previewEnd(ends) }
            if let asks { try? await Task.sleep(for: .seconds(1.2)); stage.scene?.ask(asks) }
        }
    }
}
private let playNow: [SRPetModeEvent] = [.open, .arrive, .pick]

#Preview("星尘-默认-故事页右下角") { SRPetModeTry(.stardust) }
#Preview("纸本-红-收起来") { SRPetModeTry(.paper, .red, stowed: true) }
#Preview("城市-默认-这一站安静") { SRPetModeTry(.cyber, quiet: true) }
#Preview("星尘-默认-走着") { SRPetModeTry(.stardust, left: 250, [.open, .distance(200)]) }
#Preview("纸本-默认-问前面是什么") { SRPetModeTry(.paper, left: 250, asks: .ahead, [.open]) }
#Preview("星尘-蓝-问还有多远") { SRPetModeTry(.stardust, .blue, pet: .mian, left: 140, total: 160, asks: .far, [.open]) }
#Preview("城市-默认-转个圈") { SRPetModeTry(.cyber, pet: .gudu, left: 250, asks: .spin, [.open]) }
#Preview("末世-默认-没有图的零件") { SRPetModeTry(.survival, object: "旧棚子", part: "半截门票", game: "toss", left: 120, [.open]) }
#Preview("纸本-默认-刨到了") { SRPetModeTry(.paper, pet: .douya, left: 120, [.open]) }
#Preview("末世-蓝-带着那块") { SRPetModeTry(.survival, .blue, pet: .gudu, left: 120, [.open, .pick, .distance(70)]) }
#Preview("城市-红-到了") { SRPetModeTry(.cyber, .red, pet: .mashu, object: "gate", part: "ring", game: "code", left: 10, [.open]) }
#Preview("纸本-白-到了-没配玩法") { SRPetModeTry(.paper, .white, pet: .mian, object: "tree", part: nil, game: nil, left: 10, [.open]) }
#Preview("星尘-白-没有定位") { SRPetModeTry(.stardust, .white, object: "boat", part: "rope", game: "toss", left: nil, total: nil, [.open]) }
#Preview("星尘-红-摇") { SRPetModeTry(.stardust, .red, object: "gramo", part: "crank", playNow) }
#Preview("纸本-黄-敲") { SRPetModeTry(.paper, .yellow, object: "telegraph", game: "code", playNow) }
#Preview("城市-蓝-正点") { SRPetModeTry(.cyber, .blue, object: "clock", part: "hand", game: "strike", playNow) }
#Preview("末世-默认-接") { SRPetModeTry(.survival, object: "frame", game: "catch", carry: .stamp, playNow) }
#Preview("纸本-蓝-藏") { SRPetModeTry(.paper, .blue, object: "portico", part: "wing", game: "hide", playNow) }
#Preview("星尘-黄-拍") { SRPetModeTry(.stardust, .yellow, object: "camera", part: "film", game: "pose", playNow) }
#Preview("末世-黄-对") { SRPetModeTry(.survival, .yellow, object: "frame", part: "lens", game: "fit", playNow) }
#Preview("城市-黄-投") { SRPetModeTry(.cyber, .yellow, object: "mailbox", part: "stamp", game: "toss", carry: .letter, playNow) }
#Preview("末世-红-跳") { SRPetModeTry(.survival, .red, object: "seal", part: "brush", game: "hop", playNow) }
#Preview("星尘-蓝-木头人") { SRPetModeTry(.stardust, .blue, object: "robot", part: "windkey", game: "light", playNow) }
#Preview("纸本-默认-比大小") { SRPetModeTry(.paper, object: "doll", part: "coin", game: "dice", playNow) }
#Preview("末世-白-数秒") { SRPetModeTry(.survival, .white, object: "meter", part: "bulb", game: "watch", playNow) }
#Preview("城市-白-二十面骰") { SRPetModeTry(.cyber, .white, object: "safe", part: "key", game: "d20", playNow) }
#Preview("纸本-默认-拧") { SRPetModeTry(.paper, object: "crate", part: "key", game: "unpack", kit: .unpack(screws: 3, items: ["旧手套", "磨花的硬币", "手帕"]), playNow) }
#Preview("末世-默认-按") { SRPetModeTry(.survival, object: "radio", game: "trim", kit: .trim(text: "我们三个人都还活着在北边水塔上请快来", keep: 6, need: [SRPetModeNeed(has: ["水", "塔"], say: "你们在哪？"), SRPetModeNeed(has: ["三", "人"], say: "还有几个人？")]), playNow) }
#Preview("星尘-默认-对照") { SRPetModeTry(.stardust, object: "frame", part: "lens", game: "overlay", kit: .overlay(before: URL(fileURLWithPath: "/old"), after: URL(fileURLWithPath: "/new")), playNow) }
#Preview("城市-默认-拨") { SRPetModeTry(.cyber, object: "safe", part: "key", game: "dial", kit: .dial(rows: [SRPetModeRow(ask: "几把椅子", answer: 2), SRPetModeRow(ask: "几盏灯", answer: 3), SRPetModeRow(ask: "几扇窗", answer: 1)], known: nil, picture: nil), playNow) }
#Preview("纸本-红-拼") { SRPetModeTry(.paper, .red, object: "frame", part: "brush", game: "join", kit: .join(picture: URL(fileURLWithPath: "/map"), columns: 3, rows: 2, ratio: 0.66), playNow) }
#Preview("星尘-默认-做成了-提示") { SRPetModeTry(.stardust, object: "clock", part: "hand", game: "strike", ends: true, playNow) }
#Preview("纸本-默认-没做成") { SRPetModeTry(.paper, object: "mailbox", part: "stamp", game: "toss", ends: false, playNow) }
#Preview("城市-默认-做成了-断网") { SRPetModeTry(.cyber, object: "meter", game: "watch", fails: 2, gift: .luck, ends: true, playNow) }
#Preview("末世-默认-做成了-幸运满了") { SRPetModeTry(.survival, object: "meter", game: "watch", gift: .luck, n: 0, ends: true, playNow) }
#endif
