#if canImport(UIKit)
import SwiftUI

/// 城市进场：票像两扇门往两边开，走进雨夜的巷子，停在掷骰那一屏。
/// 街在后面，门在前面，真的阿蓬和骰子站在街上。
struct SREntranceCyber: SREntranceScene {
    static let length = SREntranceCyberPath.end
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose {
        guard SREntranceCyberKit.shared != nil else { return SREntrancePose() }
        let lens = SREntranceCyberPath.lens(at: ms, size: size)
        return SREntrancePose(scale: lens.scale, y: lens.y, seen: SREntranceCyberPath.smooth(SREntranceCyberPath.join, SREntranceCyberPath.join + 380, ms), eye: lens.eye)
    }
    /// 着色器现编、街现盖、料现画，票夹停着的时候先在后台做好。
    static func warm() { Task.detached(priority: .userInitiated) { _ = SREntranceCyberKit.shared } }

    let input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare

    var body: some View {
        Group {
            if let kit = SREntranceCyberKit.shared { SREntranceCyberMetal(kit: kit, input: input, ms: ms, layer: layer, share: share) } else if layer.hasFront { doors }
        }
        .frame(width: input.size.width, height: input.size.height)
        .allowsHitTesting(false)
    }

    /// 没有显卡：票夹页从正中分成两扇推开，后面就是掷骰那一屏。
    private var doors: some View {
        let half = input.size.width / 2, away = half * CGFloat(SREntranceCyberPath.smooth(SREntranceCyberPath.open, SREntranceCyberPath.join, ms))
        return ZStack {
            ForEach([-1.0, 1.0], id: \.self) { side in
                Image(decorative: input.page, scale: 1).resizable()
                    .mask(alignment: side < 0 ? .leading : .trailing) { Rectangle().frame(width: half) }
                    .offset(x: CGFloat(side) * away)
            }
        }
        .clipped()
    }
}

private struct SREntranceCyberMetal: UIViewRepresentable {
    let kit: SREntranceCyberKit, input: SREntranceInput, ms: Double, layer: SREntranceLayer, share: SREntranceShare
    func makeUIView(context: Context) -> SREntranceCyberSurface { SREntranceCyberSurface(kit: kit, input: input, share: share) }
    func updateUIView(_ view: SREntranceCyberSurface, context: Context) { view.show(ms, layer) }
}
#endif
