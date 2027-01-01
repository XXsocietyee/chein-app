#if DEBUG
import QuartzCore
import SwiftUI

/// 预览里垫在后面的底：真正用的时候是故事那张图。
private struct SRGroundStage: View {
    var tone: SRGroundTone, air = false, walks = false, ripples = false, fold: Double? = nil
    @State private var scroll = SRGroundScroll()
    @State private var light = SRGroundLight()

    var body: some View {
        GeometryReader { box in
            let camera = DGCamera(width: box.size.width, height: box.size.height)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [SRGroundRGB(hex: tone.sky).color, SRGroundRGB(hex: tone.ground).color], startPoint: .top, endPoint: .center)
                SRGroundView(tone: tone, camera: camera, scroll: scroll, light: light) { stand(camera) }
                stand(camera)
                if let fold {
                    Text(String(repeating: "架子上的东西都挂着签。只有最里头那一件，没有。\n", count: 9)).font(.title3).padding(24)
                        .foregroundStyle(SRGroundRGB(hex: tone.ink).color).groundFold(fold, look: tone.look, camera: camera)
                }
                Text("跟我摇骰子\n决定你的点数").font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                    .foregroundStyle(SRGroundRGB(hex: tone.ink).color).frame(width: camera.width).offset(y: camera.height * 0.85)
            }
        }
        .ignoresSafeArea()
        .task {
            light.air = air
            let start = CACurrentMediaTime()
            if ripples { light.ripple(SRGroundRipple(spot: DGGround(distance: 20, x: 0), strength: 1, born: start)) }
            while walks, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                scroll.walk(seconds: 0.016, spot: DGGround(distance: 15, x: 0), now: CACurrentMediaTime())
            }
        }
    }

    /// 宠物的替身，只为看倒影和远近。
    private func stand(_ camera: DGCamera) -> some View {
        let p = camera.project(light.pet), w = 8 * p.scale, h = 11 * p.scale
        return Capsule().fill(.orange).frame(width: w, height: h).offset(x: p.x - w / 2, y: p.y - h).frame(width: camera.width, height: camera.height, alignment: .topLeading)
    }
}

#Preview("星尘-默认-静止") { SRGroundStage(tone: .make(look: .stardust, palette: .standard)) }
#Preview("星尘-红-静止") { SRGroundStage(tone: .make(look: .stardust, palette: .red)) }
#Preview("星尘-黄-静止") { SRGroundStage(tone: .make(look: .stardust, palette: .yellow)) }
#Preview("星尘-蓝-静止") { SRGroundStage(tone: .make(look: .stardust, palette: .blue)) }
#Preview("星尘-白-静止") { SRGroundStage(tone: .make(look: .stardust, palette: .white)) }
#Preview("纸本-默认-静止") { SRGroundStage(tone: .make(look: .paper, palette: .standard)) }
#Preview("纸本-红-静止") { SRGroundStage(tone: .make(look: .paper, palette: .red)) }
#Preview("纸本-黄-静止") { SRGroundStage(tone: .make(look: .paper, palette: .yellow)) }
#Preview("纸本-蓝-静止") { SRGroundStage(tone: .make(look: .paper, palette: .blue)) }
#Preview("纸本-白-静止") { SRGroundStage(tone: .make(look: .paper, palette: .white)) }
#Preview("末世-默认-静止") { SRGroundStage(tone: .make(look: .survival, palette: .standard)) }
#Preview("末世-红-静止") { SRGroundStage(tone: .make(look: .survival, palette: .red)) }
#Preview("末世-黄-静止") { SRGroundStage(tone: .make(look: .survival, palette: .yellow)) }
#Preview("末世-蓝-静止") { SRGroundStage(tone: .make(look: .survival, palette: .blue)) }
#Preview("末世-白-静止") { SRGroundStage(tone: .make(look: .survival, palette: .white)) }
#Preview("城市-默认-静止") { SRGroundStage(tone: .make(look: .cyber, palette: .standard)) }
#Preview("城市-红-静止") { SRGroundStage(tone: .make(look: .cyber, palette: .red)) }
#Preview("城市-黄-静止") { SRGroundStage(tone: .make(look: .cyber, palette: .yellow)) }
#Preview("城市-蓝-静止") { SRGroundStage(tone: .make(look: .cyber, palette: .blue)) }
#Preview("城市-白-静止") { SRGroundStage(tone: .make(look: .cyber, palette: .white)) }

#Preview("星尘-默认-倒到一半") { SRGroundStage(tone: .make(look: .stardust, palette: .standard), fold: 0.5) }
#Preview("星尘-默认-砸出一圈波") { SRGroundStage(tone: .make(look: .stardust, palette: .standard), ripples: true) }
#Preview("星尘-默认-走路") { SRGroundStage(tone: .make(look: .stardust, palette: .standard), air: true, walks: true) }
#Preview("纸本-默认-倒到一半") { SRGroundStage(tone: .make(look: .paper, palette: .standard), fold: 0.5) }
#Preview("纸本-默认-砸出一圈波") { SRGroundStage(tone: .make(look: .paper, palette: .standard), ripples: true) }
#Preview("纸本-默认-走路") { SRGroundStage(tone: .make(look: .paper, palette: .standard), air: true, walks: true) }
#Preview("末世-默认-倒到一半") { SRGroundStage(tone: .make(look: .survival, palette: .standard), fold: 0.5) }
#Preview("末世-默认-砸出一圈波") { SRGroundStage(tone: .make(look: .survival, palette: .standard), ripples: true) }
#Preview("末世-蓝-走路") { SRGroundStage(tone: .make(look: .survival, palette: .blue), air: true, walks: true) }
#Preview("城市-默认-倒到一半") { SRGroundStage(tone: .make(look: .cyber, palette: .standard), fold: 0.5) }
#Preview("城市-默认-砸出一圈波") { SRGroundStage(tone: .make(look: .cyber, palette: .standard), ripples: true) }
#Preview("城市-默认-走路") { SRGroundStage(tone: .make(look: .cyber, palette: .standard), air: true, walks: true) }
#Preview("纸本-新配色-静止") { SRGroundStage(tone: .make(look: .paper, base: "#9cc4b2", ink: "#7a8a80")) }
#Preview("星尘-默认-没有 Metal") { SRGroundPlain(tone: .make(look: .stardust, palette: .standard), seed: 20, camera: DGCamera(width: 393, height: 852), scroll: 0, light: SRGroundLight()).background(.black) }
#endif
