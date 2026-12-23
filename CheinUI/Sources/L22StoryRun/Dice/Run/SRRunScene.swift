#if canImport(UIKit)
import SwiftUI

/// 掷骰整场：骰子、宠物、地面、输赢、反馈都在里面，故事页盖上它就能玩。
///
/// 放法：故事那一页套 `.duelPage(isRolling:look:camera:)`，这个铺在它上面、铺满全屏；故事的底图留在最后面。
/// - onFinish：结果定了，故事那页可以立起来。只叫一次。
/// - onGone：全收干净了，可以把这个 View 拿掉。提前拿掉也行，等于中途离开，不会有人被挂住。
struct SRRunScene: View {
    let pet: DGPet, look: DGLook, palette: DGPalette, kind: DGRollKind, need: Int
    var bonuses: [DGBonus] = []
    let stats: DGStats
    /// 开局赢了给看的线索；没有就空着。
    var clue = ""
    /// 发布者写的话；nil 用草稿。
    var lines: SRDuelLines?
    let server: any SRDuelServer
    /// 从故事里哪儿飞起来（整屏坐标，SRDieMarkButton 给的那个）；nil 是从上面掉下来。
    var origin: CGRect?
    /// 上次走到一半、服务器上已经有的这一掷；有就直接演结果，不再扔。
    var known: DGReceipt?
    /// 震动开关。
    var hapticsEnabled: () -> Bool = { true }
    /// 摇一摇：外面每摇一次加一。
    var shake = 0
    var picture: (String) -> Image? = { _ in nil }
    /// 拎着骰子：这时关掉左边缘返回。
    @Binding var isHolding: Bool
    /// 飞回去的那颗落到字后面了，故事里那颗这时换成结果的样子。
    var onLanded: (DGReceipt) -> Void = { _ in }
    let onFinish: (DGReceipt) -> Void
    let onGone: () -> Void

    @State private var kit: SRRunKit?
    @State private var isFinished = false

    var body: some View {
        GeometryReader { g in
            ZStack { if let kit { stage(kit) } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear { build(g) }
                .onChange(of: g.size) { _, _ in build(g) }
                .onDisappear { kit?.close(); isFinished = isFinished || kit?.isFinished == true; kit = nil }
        }
    }

    /// 故事那页的 `.duelPage` 要和这一场用同一个镜头：整屏多大就传多大。
    static func camera(_ screen: CGSize) -> DGCamera { DGCamera(width: Double(screen.width), height: Double(screen.height)) }

    private func stage(_ kit: SRRunKit) -> some View {
        SRDuelStage(director: kit.director, isHolding: $isHolding, shake: shake, picture: picture) { scene in
            SRGroundView(look: look, palette: palette, camera: scene.camera, scroll: SRGroundScroll(), light: scene.light).winLens(kit.win)
        } win: { scene in
            SRWinLayer(stage: kit.win).id(scene.camera.height).winLens(kit.win)   // 它自己不看镜头变没变，转屏时重铺
        } pet: { _ in
            SRPetView(controller: kit.pet, top: 112).winPetLight(kit.win).winLens(kit.win)
        } die: { _ in
            ZStack {
                SRDieLayer(stage: kit.dice, enabled: kit.director.canTouchDie, onHold: { kit.director.held($0) }, onToss: { kit.director.tossed() })
                SRWinFront(stage: kit.win)
            }
            .winLens(kit.win)
        }
    }

    /// 被别的页盖住再回来，会重新开一场：掷过的那一次服务器记着，再扔还是那张回执。
    private func build(_ g: GeometryProxy) {
        guard kit == nil, g.size.width > 0, g.size.height > 0 else { return }
        if isFinished { return onGone() }   // 结果早就交出去了，不再演第二遍
        let edge = g.safeAreaInsets, at = g.frame(in: .global)
        let screen = CGSize(width: g.size.width + edge.leading + edge.trailing, height: g.size.height + edge.top + edge.bottom)
        let from = origin.map { (x: Double($0.midX - at.minX + edge.leading), y: Double($0.midY - at.minY + edge.top), width: Double($0.width)) }
        kit = SRRunKit(self, screen: screen, origin: from)
    }
}
#endif
