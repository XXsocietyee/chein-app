import SRCore
import SRStory
import SwiftUI

#if canImport(UIKit)
import UIKit

/// 找到外面那个滚动视图：知道滑到哪里、手指在不在，也能慢慢带它往下走。
/// SwiftUI 在 iOS 17 上拿不到手指落下和逐帧的位置，所以借 UIKit。
@MainActor
final class StoryEndingScroller: NSObject {
    var onPress: () -> Void = {}
    var onMove: (_ offset: Double, _ below: Double, _ dragging: Bool) -> Void = { _, _, _ in }
    var onTick: (_ offset: Double, _ limit: Double, _ touching: Bool) -> Double? = { _, _, _ in nil }

    private weak var scroll: UIScrollView?
    private var watch: NSKeyValueObservation?
    private var link: CADisplayLink?  // 验收放行 S09：减弱动态由 StoryEndingView 决定，不会叫它自己走

    func attach(from view: UIView) {
        var parent = view.superview
        while let current = parent, !(current is UIScrollView) { parent = current.superview }
        guard let found = parent as? UIScrollView, found !== scroll else { return }
        detach()
        scroll = found
        found.panGestureRecognizer.addTarget(self, action: #selector(panned))
        watch = found.observe(\.contentOffset) { [weak self] _, _ in
            Task { @MainActor in self?.moved() } // 位置可能在排版途中变，隔一拍再改界面
        }
    }

    func detach() {
        stop()
        watch?.invalidate()
        watch = nil
        scroll?.panGestureRecognizer.removeTarget(self, action: #selector(panned))
        scroll = nil
    }

    func start() {
        guard link == nil else { return }
        let made = CADisplayLink(target: self, selector: #selector(tick))
        made.add(to: .main, forMode: .common)
        link = made
    }

    func stop() { link?.invalidate(); link = nil }

    private func place(_ scroll: UIScrollView) -> (offset: Double, limit: Double) {
        let inset = scroll.adjustedContentInset
        return (scroll.contentOffset.y + inset.top, max(0, scroll.contentSize.height + inset.top + inset.bottom - scroll.bounds.height))
    }

    private func moved() {
        guard let scroll else { return }
        let at = place(scroll)
        onMove(at.offset, at.limit - at.offset, scroll.isDragging)
    }

    @objc private func panned(_ pan: UIPanGestureRecognizer) { if pan.state == .began { onPress() } }

    @objc private func tick() {
        guard let scroll else { return stop() }
        let at = place(scroll)
        guard let to = onTick(at.offset, at.limit, scroll.isTracking) else { return }
        scroll.contentOffset.y = to - scroll.adjustedContentInset.top
    }
}

struct StoryEndingProbe: UIViewRepresentable {
    let scroller: StoryEndingScroller

    final class Finder: UIView {
        weak var scroller: StoryEndingScroller?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { scroller?.attach(from: self) }
        }
    }

    func makeUIView(context: Context) -> Finder {
        let view = Finder()
        view.isUserInteractionEnabled = false
        view.scroller = scroller
        return view
    }
    func updateUIView(_ view: Finder, context: Context) {}
    static func dismantleUIView(_ view: Finder, coordinator: ()) { view.scroller?.detach() }
}
#else
/// Mac 上只为能编译：不自动带，也没有拉到底再走，点那行字去看纪念卡。
@MainActor
final class StoryEndingScroller {
    var onPress: () -> Void = {}
    var onMove: (_ offset: Double, _ below: Double, _ dragging: Bool) -> Void = { _, _, _ in }
    var onTick: (_ offset: Double, _ limit: Double, _ touching: Bool) -> Double? = { _, _, _ in nil }
    func start() {}
    func stop() {}
}

struct StoryEndingProbe: View {
    let scroller: StoryEndingScroller
    var body: some View { EmptyView() }
}
#endif
