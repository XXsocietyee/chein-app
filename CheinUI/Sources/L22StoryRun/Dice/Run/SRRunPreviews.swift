#if canImport(UIKit) && DEBUG
import SwiftUI

/// 预览用的一局：故事那一页、段尾那颗小骰子、假服务器。从点开玩到回来，再点一次重来。
private struct SRRunBench: View {
    let look: DGLook, palette: DGPalette, kind: DGRollKind
    var pet = DGPet.peng, luck = 3, faces: [Int] = [], deal = DGStats(hp: 4, stamina: 6, luck: 3)
    /// 一进来就开着；不然停在故事里等人点。
    var opens = true
    @State private var game: Game?
    @State private var isRolling = false
    @State private var isHolding = false
    @State private var mark = SRRunMarkState.waiting
    @State private var round = 0

    private struct Game { var server: SRDuelFakeServer, origin: CGRect? }
    private var need: Int { switch kind { case .first: 11; case .mid: 16; case .end: 22 } }
    private var stats: DGStats { DGStats(hp: deal.hp, stamina: deal.stamina, luck: luck) }
    private var bonuses: [DGBonus] {
        guard kind != .first else { return [] }
        var all = (0..<deal.hp).map { DGBonus(id: $0, kind: .hp, value: 1, spoken: "一颗心，加 1") }
        all.append(DGBonus(id: 20, kind: .deed, value: 1, spoken: "一起做成的事，加 1"))
        all.append(kind == .mid ? DGBonus(id: 21, kind: .clue, value: 2, spoken: "开局赢来的线索，加 2") : DGBonus(id: 22, kind: .side, value: 2, spoken: "支线，加 2"))
        return all
    }

    var body: some View {
        GeometryReader { g in
            let edge = g.safeAreaInsets, screen = CGSize(width: g.size.width, height: g.size.height + edge.top + edge.bottom), tone = SRGroundTone.make(look: look, palette: palette)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center).ignoresSafeArea()
                if screen.width > 0 {
                    page(tone, top: edge.top, screen: screen)
                        .duelPage(isRolling: isRolling, look: look, camera: SRRunScene.camera(screen))
                        .offset(y: -edge.top)
                }
                if let game {
                    SRRunScene(pet: pet, look: look, palette: palette, kind: kind, need: need, bonuses: bonuses, stats: stats, clue: "最里头那一件，没有挂签。",
                               server: game.server, origin: game.origin, isHolding: $isHolding,
                               onLanded: { mark = .result(SRRunMarkState.mark($0)) },
                               onFinish: { mark = .returning(SRRunMarkState.mark($0)); isRolling = false },
                               onGone: { self.game = nil })
                        .id(round)
                }
            }
            .task {
                guard opens else { return }
                try? await Task.sleep(for: .milliseconds(400))
                if !Task.isCancelled { open(from: kind == .end ? end(screen) : nil) }
            }
        }
    }

    private func page(_ tone: SRGroundTone, top: CGFloat, screen: CGSize) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(String(repeating: "架子上的东西都挂着签。只有最里头那一件，没有。\n", count: 5))
            HStack(spacing: 5) {
                Text("老板没有抬头")
                SRRunMark(skin: .make(look: look, palette: palette), state: mark, ask: "那边好像有东西，要不要看看？") { open(from: $0) }
            }
            Button("再来一次") { mark = .waiting; if kind != .mid { open(from: kind == .end ? end(screen) : nil) } }
                .frame(minHeight: 44).disabled(game != nil)
            Spacer(minLength: 0)
        }
        .font(.title3).foregroundStyle(SRGroundRGB(hex: tone.ink).color)
        .padding(.horizontal, 24).padding(.top, top + 24)
    }

    private func end(_ screen: CGSize) -> CGRect {
        let p = SRRunSetup.endOrigin(x: 24, y: Double(screen.height) - 140, width: Double(screen.width) - 48, height: 54, screenHeight: Double(screen.height))
        return CGRect(x: p.x - p.width / 2, y: p.y - p.width / 2, width: p.width, height: p.width)
    }

    private func open(from origin: CGRect?) {
        guard game == nil else { return }
        round += 1
        mark = .away
        game = Game(server: SRDuelFakeServer(kind: kind, need: need, bonus: bonuses.reduce(0) { $0 + $1.value }, stats: stats, faces: faces), origin: origin)
        isRolling = true
    }
}

#Preview("星尘-默认-开局整场") { SRRunBench(look: .stardust, palette: .standard, kind: .first) }
#Preview("星尘-默认-路上整场") { SRRunBench(look: .stardust, palette: .standard, kind: .mid) }
#Preview("星尘-默认-结尾整场") { SRRunBench(look: .stardust, palette: .standard, kind: .end) }
#Preview("星尘-蓝-从故事点开到回来") { SRRunBench(look: .stardust, palette: .blue, kind: .mid, faces: [11], opens: false) }
#Preview("纸本-白-从故事点开到回来") { SRRunBench(look: .paper, palette: .white, kind: .mid, pet: .douya, faces: [2], opens: false) }
#Preview("末世-蓝-从故事点开到回来") { SRRunBench(look: .survival, palette: .blue, kind: .mid, pet: .gudu, faces: [4, 12], opens: false) }
#Preview("城市-默认-从故事点开到回来") { SRRunBench(look: .cyber, palette: .standard, kind: .mid, pet: .mashu, faces: [20], opens: false) }
#Preview("纸本-红-开局整场") { SRRunBench(look: .paper, palette: .red, kind: .first, pet: .mian, faces: [15]) }
#Preview("末世-黄-结尾整场输") { SRRunBench(look: .survival, palette: .yellow, kind: .end, luck: 0, faces: [5]) }
#Preview("城市-红-开局整场补点") { SRRunBench(look: .cyber, palette: .red, kind: .first, faces: [2]) }
#endif
