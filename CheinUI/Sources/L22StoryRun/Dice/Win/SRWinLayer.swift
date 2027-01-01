#if canImport(UIKit)
import SwiftUI

/// 第 2 层：天、地、格子、掷出 20 的二十片光。铺满，透明底，垫在宠物和骰子下面。大小和 stage.camera 的宽高一样。
struct SRWinLayer: View {
    let stage: SRWinStage
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        SRWinSheet(stage: stage, part: .back)
            .allowsHitTesting(false)
            .onAppear { stage.appear() }
            .onDisappear { stage.disappear() }
            .onChange(of: reduced, initial: true) { _, on in stage.reduced = on }
    }
}

/// 骰子前面、字下面：骰子周围的光晕、尘、雪、放开那一下。正在演的时候点一下就往下走。
struct SRWinFront: View {
    @ObservedObject var stage: SRWinStage

    var body: some View {
        SRWinSheet(stage: stage, part: .front)
            .contentShape(Rectangle())
            .onTapGesture { stage.tap() }
            .allowsHitTesting(stage.isPlaying)
    }
}

private struct SRWinSheet: View {
    let stage: SRWinStage, part: SRWinSurface.Part
    @State private var kit: SRWinKit?
    @State private var isPlain = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let kit {
                let bleed = SRWinSurface.bleed
                SRWinMetal(kit: kit, part: part, stage: stage)
                    .frame(width: stage.camera.width + bleed * 2, height: stage.camera.height + bleed * 2)
                    .offset(x: -bleed, y: -bleed)
            } else if isPlain { SRWinPlain(stage: stage, part: part) }
        }
        .frame(width: stage.camera.width, height: stage.camera.height, alignment: .topLeading)
        .accessibilityHidden(true)
        .task {
            let made = await Task.detached(priority: .userInitiated) { SRWinKit.shared }.value
            kit = made; isPlain = made == nil
        }
    }
}

/// 没有 Metal 时的画法：同一个时刻的数，暗下去、格子、脚下的光、光晕、铺开的那一圈，流程照走。
struct SRWinPlain: View {
    @ObservedObject var stage: SRWinStage
    let part: SRWinSurface.Part

    var body: some View {
        Canvas { context, size in
            _ = stage.revision
            guard let light = stage.light else { return }
            if part == .back { back(context, size, light) } else { front(context, light) }
        }
    }

    private func back(_ context: GraphicsContext, _ size: CGSize, _ l: SRWinLight) {
        let ink = l.isGold ? SRWinInk.gold : SRWinInk.make(stage.look), camera = stage.camera
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(min(0.92, l.dim))))
        if l.lit > 0.01, l.reach > 0.5 { pool(context, stage.mine.ground, min(60, l.reach), ink.base.color, 0.5 * l.lit) }
        if l.gold > 0.01, l.goldReach > 0.5 { pool(context, stage.mine.ground, min(60, l.goldReach), ink.base.color, 0.4 * min(1, l.gold)) }
        pool(context, stage.mine.ground, 7, ink.bright.color, 0.5 * min(1, l.mineFloor))
        pool(context, stage.his.ground, 7, SRWinInk.rival.color, 0.5 * min(1, l.petFloor))
        guard l.steps > 0.004 else { return }
        let need = Double(stage.cells.count { $0.height == 0 })
        for (i, cell) in stage.cells.enumerated() {
            let n = Double(i), on = max(min(1, max(0, l.head - n)), min(1, max(0, n + 1 - (need - l.back)))), isPast = n > need - 0.5
            let isMissing = n + 0.5 >= l.missingFrom && !isPast, scale = camera.scale(at: cell.ground.distance)
            let w = min(4.5, max(2.4, 0.2 * scale)) * (isMissing ? 1 + 0.22 * l.ember : 1), box = CGRect(x: cell.x - w, y: cell.y - w * 0.7, width: w * 2, height: w * 1.4)
            let shape = stage.look == .paper || stage.look == .cyber ? Path(box) : Path(ellipseIn: box)
            if !isPast { context.stroke(shape, with: .color((isMissing && l.ember > 0.3 ? SRWinInk.missing.color : .white).opacity(0.6 * (1 - on) * l.steps)), lineWidth: 1) }
            context.fill(shape, with: .color(ink.bright.color.opacity(on * l.steps * min(1, l.bright))))
        }
    }

    private func front(_ context: GraphicsContext, _ l: SRWinLight) {
        let ink = l.isGold ? SRWinInk.gold : SRWinInk.make(stage.look), r = stage.mine.radius * 2.2, at = CGPoint(x: stage.mine.x, y: stage.mine.y)
        let clear = ink.base.color.opacity(0), glow = ink.base.color.opacity(0.55 * min(1, l.core))
        // 中间让出来，不盖住点数。
        let stops: [Gradient.Stop] = [.init(color: clear, location: 0), .init(color: clear, location: 0.36), .init(color: glow, location: 0.48), .init(color: clear, location: 1)]
        context.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .radialGradient(Gradient(stops: stops), center: at, startRadius: 0, endRadius: r))
    }

    private func pool(_ context: GraphicsContext, _ spot: DGGround, _ reach: Double, _ color: Color, _ alpha: Double) {
        let p = stage.camera.project(spot), rx = max(1, reach * p.scale), ry = max(4, rx * DGCamera.eye / max(1, spot.distance - stage.camera.push))
        var layer = context
        layer.translateBy(x: p.x, y: p.y); layer.scaleBy(x: 1, y: ry / rx)
        layer.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)),
                   with: .radialGradient(Gradient(colors: [color.opacity(alpha), color.opacity(alpha * 0.45), color.opacity(0)]), center: .zero, startRadius: 0, endRadius: rx))
    }
}

extension View {
    /// 镜头凑近：套在一到四层外面（地面、光、宠物、骰子），字和按钮不套。
    func winLens(_ stage: SRWinStage) -> some View { modifier(SRWinLensModifier(stage: stage)) }
    /// 宠物身上的明暗：只套在宠物那一层上。
    func winPetLight(_ stage: SRWinStage) -> some View { modifier(SRWinPetModifier(stage: stage)) }
}
private struct SRWinLensModifier: ViewModifier {
    @ObservedObject var stage: SRWinStage
    func body(content: Content) -> some View {
        content.scaleEffect(stage.outside.zoom, anchor: stage.outside.focus).offset(y: stage.outside.shake)
    }
}
/// 掷骰那一场的地：跟着输赢那一下一起暗。
struct SRWinGround: View {
    @ObservedObject var stage: SRWinStage
    let look: DGLook, palette: DGPalette, scene: SRDuelScene
    var body: some View {
        var light = scene.light
        light.townDim = stage.outside.townDim
        return SRGroundView(look: look, palette: palette, camera: scene.camera, scroll: SRGroundScroll(), light: light).picture(palette).winLens(stage)
    }
}
private struct SRWinPetModifier: ViewModifier {
    @ObservedObject var stage: SRWinStage
    func body(content: Content) -> some View {
        content.colorMultiply(Color(white: 1 - stage.outside.petDim)).brightness(stage.outside.isPetPainted ? 0 : 0.12 * stage.outside.petLight)
    }
}
#endif
