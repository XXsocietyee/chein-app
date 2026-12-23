import SRCore
import SRStory
import SwiftUI
#if canImport(UIKit)
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// 只看手有没有碰到屏幕，从不认领手势：滚动、点按、边缘返回、拖题目都照常。
struct StoryCueTouchWatch: UIViewRepresentable {
    /// 真：手落在这件东西上。
    let onDown: (Bool) -> Void
    let onUp: () -> Void

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ view: Probe, context: Context) {
        view.watcher.onDown = onDown
        view.watcher.onUp = onUp
    }

    static func dismantleUIView(_ view: Probe, coordinator: ()) {
        view.watcher.onDown = { _ in }
        view.watcher.onUp = {}
        view.watcher.view?.removeGestureRecognizer(view.watcher)
    }

    final class Probe: UIView {
        let watcher = Watcher()

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            isAccessibilityElement = false
            watcher.target = self
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            watcher.view?.removeGestureRecognizer(watcher)
            window?.addGestureRecognizer(watcher)
        }
    }

    final class Watcher: UIGestureRecognizer, UIGestureRecognizerDelegate {
        var onDown: (Bool) -> Void = { _ in }
        weak var target: UIView?
        var onUp: () -> Void = {}
        private var down = false

        init() {
            super.init(target: nil, action: nil)
            cancelsTouchesInView = false
            delaysTouchesBegan = false
            delaysTouchesEnded = false
            delegate = self
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard !down else { return }
            down = true
            onDown(target.map { box in touches.contains { box.bounds.contains($0.location(in: box)) } } ?? false)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { lift(event) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { lift(event) }

        override func reset() {
            super.reset()
            finish()
        }

        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        /// 最后一根手指离开才算抬起。
        private func lift(_ event: UIEvent) {
            let left = event.touches(for: self)?.contains { $0.phase != .ended && $0.phase != .cancelled } ?? false
            guard !left else { return }
            finish()
            state = .failed
        }

        private func finish() {
            guard down else { return }
            down = false
            onUp()
        }
    }
}
#else
struct StoryCueTouchWatch: View {
    let onDown: (Bool) -> Void
    let onUp: () -> Void
    var body: some View { Color.clear }
}
#endif
