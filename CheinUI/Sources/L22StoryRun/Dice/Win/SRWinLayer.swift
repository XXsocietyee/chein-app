#if canImport(UIKit)
import QuartzCore
import SwiftUI
import UIKit

/// 第 2 层：天、地、格子、赢了漫开的那一圈。铺满，透明底，垫在宠物和骰子下面。大小和 stage.camera 的宽高一样。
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

/// 骰子前面、字下面：骰子周围的光晕、放开那一下。正在演的时候点一下就往下走。
struct SRWinFront: View {
    @ObservedObject var stage: SRWinStage

    var body: some View {
        SRWinSheet(stage: stage, part: .front)
            .contentShape(Rectangle())
            .onTapGesture { stage.tap() }
            .allowsHitTesting(stage.isPlaying)
    }
}

/// 输赢大字现在写着什么、什么时候出来的、什么时候开始退的。时刻是系统那只钟，切后台回来也对得上。
@MainActor final class SRWinWordModel: ObservableObject {
    struct Shown: Equatable { var word: SRWinWord, place: SRWinWord.Place, since: Double, leaving: Double? }
    @Published private(set) var shown: Shown?
    private var timer: Task<Void, Never>?

    func show(_ word: SRWinWord, at place: SRWinWord.Place) {
        shown = Shown(word: word, place: place, since: CACurrentMediaTime(), leaving: nil)
        UIAccessibility.post(notification: .announcement, argument: word.spoken)
        // 光还在演，它停够了也自己退。
        timer?.cancel()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(SRWinWord.enter + SRWinWord.rest))
            if !Task.isCancelled { self?.hide() }
        }
    }
    func hide() {
        timer?.cancel()
        if shown != nil, shown?.leaving == nil { shown?.leaving = CACurrentMediaTime() }
    }
    func clear() { timer?.cancel(); shown = nil }
}

/// 输赢那一行大字和比分。铺满，点不到。
struct SRWinWordView: View {
    @ObservedObject var model: SRWinWordModel
    let look: DGLook, palette: DGPalette, width: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if let one = model.shown { SRWinWordLines(one: one, ink: SRWinWord.ink(look: look, palette: palette, passed: one.word.passed), isStill: reduceMotion) }
        }
        .frame(width: CGFloat(width), alignment: .top)
        .frame(maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)   // 出来的时候已经念过了
    }
}

private struct SRWinWordLines: View {
    let one: SRWinWordModel.Shown, ink: SRWinWord.Ink, isStill: Bool
    /// 进来的那一小段走完了，钟就停。
    @State private var isSettled = false

    var body: some View {
        let isLeaving = one.leaving != nil
        TimelineView(.animation(paused: isStill || isSettled)) { _ in
            let p = SRWinWord.pose(at: isStill || isSettled ? .infinity : CACurrentMediaTime() - one.since, passed: one.word.passed), size = CGFloat(one.place.size)
            VStack(spacing: CGFloat(SRWinWord.gap)) {
                lit(HStack(spacing: size * 0.02) {
                    ForEach(Array(one.word.text.enumerated()), id: \.offset) { Text(String($0.element)).font(SRDuelFont.heavy(size, $0.element)) }
                }
                .fixedSize().frame(height: (size * SRWinWord.line).rounded()).id(one.word.text))
                .scaleEffect(CGFloat(p.word.scale)).offset(y: CGFloat(p.word.y)).opacity(p.word.opacity)
                if !one.word.note.isEmpty {
                    lit(Text(one.word.note).font(.system(size: CGFloat(SRWinWord.note), weight: .bold)).monospacedDigit().fixedSize().frame(height: CGFloat(SRWinWord.note)))
                        .offset(y: CGFloat(p.note.y)).opacity(p.note.opacity)
                }
            }
            .foregroundStyle(Color(duel: ink.color))
        }
        .offset(y: CGFloat(one.place.y) + (isLeaving && !isStill ? 10 : 0))
        .opacity(isLeaving ? 0 : 1)
        .animation(isStill ? nil : .easeIn(duration: SRWinWord.leave), value: isLeaving)
        .task(id: one.since) {
            isSettled = false
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { isSettled = true }
        }
    }

    /// 字背后垫一层，赢了的星尘再加一圈绿光。
    private func lit(_ content: some View) -> some View {
        content.shadow(color: ink.isDark ? .white.opacity(0.7) : .black.opacity(0.5), radius: 4, y: 1)
            .shadow(color: Color(duel: "#6df0a8").opacity(ink.glows ? 0.45 : 0), radius: 8)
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
        for one in [l.ring, l.second] where one.bright > 0.01 && one.reach > 0.5 { spread(context, one, (l.isGold || l.isTwenty ? SRWinInk.gold.base : SRWinInk.ring(stage.look)).color) }
        pool(context, stage.mine.ground, 7, ink.bright.color, 0.5 * min(1, l.mineFloor))
        pool(context, stage.his.ground, 7, SRWinInk.rival.color, 0.5 * min(1, l.petFloor))
        guard l.steps > 0.004 else { return }
        let need = Double(stage.cells.count)
        for (i, cell) in stage.cells.enumerated() {
            let n = Double(i), on = max(min(1, max(0, l.head - n)), min(1, max(0, n + 1 - (need - l.back))))
            let isMissing = n + 0.5 >= l.missingFrom, scale = camera.scale(at: cell.ground.distance)
            let w = min(4.5, max(2.4, 0.2 * scale)) * (isMissing ? 1 + 0.22 * l.ember : 1), box = CGRect(x: cell.x - w, y: cell.y - w * 0.7, width: w * 2, height: w * 1.4)
            let shape = stage.look == .paper || stage.look == .cyber ? Path(box) : Path(ellipseIn: box)
            context.stroke(shape, with: .color((isMissing && l.ember > 0.3 ? SRWinInk.missing.color : .white).opacity(0.6 * (1 - on) * l.steps)), lineWidth: 1)
            context.fill(shape, with: .color((l.isTwenty ? SRWinInk.gold : ink).bright.color.opacity(on * l.steps * min(1, l.bright))))
        }
    }

    private func front(_ context: GraphicsContext, _ l: SRWinLight) {
        let ink = l.isGold ? SRWinInk.gold : SRWinInk.make(stage.look), r = stage.mine.radius * 2.2, at = CGPoint(x: stage.mine.x, y: stage.mine.y)
        let clear = ink.base.color.opacity(0), glow = ink.base.color.opacity(0.55 * min(1, l.core))
        // 中间让出来，不盖住点数。
        let stops: [Gradient.Stop] = [.init(color: clear, location: 0), .init(color: clear, location: 0.36), .init(color: glow, location: 0.48), .init(color: clear, location: 1)]
        context.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)), with: .radialGradient(Gradient(stops: stops), center: at, startRadius: 0, endRadius: r))
    }

    /// 贴着地漫开的一圈：里外都是软的。
    private func spread(_ context: GraphicsContext, _ ring: SRWinLight.Ring, _ color: Color) {
        let p = stage.camera.project(stage.mine.ground), wide = 1.2 + ring.reach * 0.17, out = ring.reach + wide * 2, rx = max(1, out * p.scale), ry = max(4, rx * DGCamera.eye / max(1, stage.mine.ground.distance - stage.camera.push))
        let stops: [Gradient.Stop] = [.init(color: color.opacity(0), location: max(0, (ring.reach - wide * 2) / out)), .init(color: color.opacity(0.62 * min(1, ring.bright)), location: ring.reach / out), .init(color: color.opacity(0), location: 1)]
        var layer = context
        layer.translateBy(x: p.x, y: p.y); layer.scaleBy(x: 1, y: ry / rx)
        layer.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)), with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: rx))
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
        return SRGroundView(look: look, palette: palette, camera: scene.camera, scroll: SRGroundScroll(), light: light).winLens(stage)
    }
}
private struct SRWinPetModifier: ViewModifier {
    @ObservedObject var stage: SRWinStage
    func body(content: Content) -> some View {
        content.colorMultiply(Color(white: 1 - stage.outside.petDim)).brightness(stage.outside.isPetPainted ? 0 : 0.12 * stage.outside.petLight)
    }
}
#endif
