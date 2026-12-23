import SwiftUI
#if canImport(UIKit)
import UIKit

/// 收手的一层。两根手指要分开认（一上一下就是捏），iOS 17 的 SwiftUI 手势只认一根，所以用 UIKit。
struct QZChoiceBambooTouch: UIViewRepresentable {
    let model: QZChoiceBambooModel, origin: Double

    func makeUIView(context: Context) -> Pad {
        let pad = Pad(frame: .zero)
        pad.isMultipleTouchEnabled = true
        pad.backgroundColor = .clear
        pad.isAccessibilityElement = false
        pad.model = model; pad.origin = origin
        return pad
    }
    func updateUIView(_ pad: Pad, context: Context) { pad.model = model; pad.origin = origin }
    static func dismantleUIView(_ pad: Pad, coordinator: ()) { pad.model?.letAllGo() }

    final class Pad: UIView {
        weak var model: QZChoiceBambooModel?
        var origin = 0.0

        private func each(_ touches: Set<UITouch>, _ work: (Int, CGPoint) -> Void) {
            for touch in touches { work(ObjectIdentifier(touch).hashValue, touch.location(in: self)) }
        }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            each(touches) { id, at in model?.down(id, x: Double(at.x), y: Double(at.y) + origin) }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            each(touches) { id, at in model?.move(id, y: Double(at.y) + origin) }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            each(touches) { id, _ in model?.up(id, cancelled: false) }
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            each(touches) { id, _ in model?.up(id, cancelled: true) }
        }
    }
}
#else
/// 没有 UIKit 的地方（Mac 上编译、看预览）：一根手指。
struct QZChoiceBambooTouch: View {
    let model: QZChoiceBambooModel, origin: Double
    @GestureState private var isPressing = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($isPressing) { _, state, _ in state = true }
                    .onChanged { value in
                        model.down(1, x: Double(value.startLocation.x), y: Double(value.startLocation.y) + origin)
                        model.move(1, y: Double(value.location.y) + origin)
                    }
                    .onEnded { _ in model.up(1, cancelled: false) }
            )
            .onChange(of: isPressing) { _, on in if !on { model.letAllGo() } }
    }
}
#endif
