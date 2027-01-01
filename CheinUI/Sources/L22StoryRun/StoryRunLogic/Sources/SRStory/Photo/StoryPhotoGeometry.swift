import Foundation
import SRCore
// Mac 上 CGRect 的 width、midX 要靠 CoreGraphics；Linux 上由 Foundation 带着。
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// 看大图的几何：图停在哪里、从哪里长出来、放大之后能拖多远、下滑到哪里算关。
public enum StoryPhotoGeometry {
    public static let side: CGFloat = 18
    public static let radius: CGFloat = 18
    public static let maxZoom: CGFloat = 4
    public static let dismissPull: CGFloat = 120
    public static let dismissFling: CGFloat = 320

    /// 图在屏幕里最后停的位置：左右各留 18，上下让开安全区、关闭按钮和说明，按比例放到最大，居中。
    public static func target(aspect: CGFloat, in container: CGSize, top: CGFloat, bottom: CGFloat) -> CGRect {
        let a = aspect.isFinite && aspect > 0 ? aspect : 1
        let w = max(1, container.width - side * 2), h = max(1, container.height - max(0, top) - max(0, bottom))
        let size = w / a <= h ? CGSize(width: w, height: w / a) : CGSize(width: h * a, height: h)
        return CGRect(x: (container.width - size.width) / 2, y: max(0, top) + (h - size.height) / 2, width: size.width, height: size.height)
    }

    /// 图和下面那句话合成一块，在屏幕里居中（网页 `.lbx`：上 70、下 40、左右 18、中间 18，图最高 560）。
    public struct Rest: Equatable, Sendable { public var picture: CGRect, captionTop: CGFloat }
    public static let gap: CGFloat = 18, tallest: CGFloat = 560

    public static func rest(aspect: CGFloat, caption: CGFloat, in container: CGSize, safeTop: CGFloat, safeBottom: CGFloat) -> Rest {
        let words = caption > 0 ? caption + gap : 0
        let top = max(70, safeTop + 11), bottom = max(40, safeBottom + 6)
        // 手机竖着才有 560 的上限；横过来、平板上放得下多大就多大。
        let free = container.height - top - bottom - words, spare = container.width < 500 ? max(0, free - tallest) : 0
        let picture = target(aspect: aspect, in: container, top: top + spare / 2, bottom: bottom + words + spare / 2)
        return Rest(picture: picture, captionTop: picture.maxY + gap)
    }

    /// 正文里那张图没裁以前的框：比看得见的高，还跟着页面走了一点。从这里长出来，画面接得上。
    public static func picture(in frame: CGRect, drift: Double) -> CGRect {
        let h = frame.height * CGFloat(StoryImageReveal.pictureScale)
        return CGRect(x: frame.minX, y: frame.midY + frame.height * CGFloat(drift) - h / 2, width: frame.width, height: h)
    }

    public struct Flight: Equatable, Sendable {
        public var scale: CGFloat, dx: CGFloat, dy: CGFloat
        public init(scale: CGFloat, dx: CGFloat, dy: CGFloat) { self.scale = scale; self.dx = dx; self.dy = dy }
        /// 走了多少：0 在原来的位置，1 停好。弹簧会冲过 1，照算。
        public func at(_ p: CGFloat) -> Flight { .init(scale: 1 + (scale - 1) * (1 - p), dx: dx * (1 - p), dy: dy * (1 - p)) }
    }

    /// 从图片原来的位置出发。原位置不知道、是空的、或已经滑出屏幕，返回 nil：改成淡入淡出。
    public static func flight(from source: CGRect?, to target: CGRect, in container: CGSize) -> Flight? {
        guard let s = source, s.width > 1, s.height > 1, target.width > 1,
              s.maxX > 0, s.maxY > 0, s.minX < container.width, s.minY < container.height else { return nil }
        return Flight(scale: s.width / target.width, dx: s.midX - target.midX, dy: s.midY - target.midY)
    }

    // MARK: 放大和拖动

    /// 过了头还跟手，但越来越紧。
    public static func rubber(_ over: CGFloat, limit: CGFloat) -> CGFloat {
        limit <= 0 ? 0 : (over < 0 ? -1 : 1) * limit * (1 - 1 / (abs(over) * 0.55 / limit + 1))
    }
    public static func liveZoom(_ z: CGFloat) -> CGFloat {
        guard z.isFinite, z > 0 else { return 1 }
        if z > maxZoom { return maxZoom + rubber(z - maxZoom, limit: 1) }
        if z < 1 { return 1 + rubber(z - 1, limit: 0.3) }
        return z
    }
    public static func settledZoom(_ z: CGFloat) -> CGFloat { z.isFinite ? min(maxZoom, max(1, z)) : 1 }

    /// 放大 `zoom` 倍时，图心最多能离开原位多远：边不离开屏幕边。
    public static func reach(_ size: CGSize, zoom: CGFloat, in container: CGSize) -> CGSize {
        CGSize(width: max(0, (size.width * zoom - container.width) / 2), height: max(0, (size.height * zoom - container.height) / 2))
    }
    public static func settledPan(_ pan: CGSize, size: CGSize, zoom: CGFloat, in container: CGSize) -> CGSize {
        guard zoom > 1 else { return .zero }
        let r = reach(size, zoom: zoom, in: container)
        return CGSize(width: min(r.width, max(-r.width, pan.width)), height: min(r.height, max(-r.height, pan.height)))
    }
    /// 以两指中间那一点为中心放大：那一点下面的画面不动。`anchor` 从图心量起。
    public static func pan(_ pan: CGSize, zoomingFrom old: CGFloat, to new: CGFloat, about anchor: CGPoint) -> CGSize {
        guard old > 0 else { return pan }
        let k = new / old
        return CGSize(width: anchor.x - (anchor.x - pan.width) * k, height: anchor.y - (anchor.y - pan.height) * k)
    }

    // MARK: 下滑关闭

    /// 往下跟手，往上很紧。
    public static func pull(_ t: CGSize) -> CGSize { t.height >= 0 ? t : CGSize(width: rubber(t.width, limit: 40), height: rubber(t.height, limit: 40)) }
    /// 0 没拉，1 拉到底：背景跟着变淡，图跟着变小。
    public static func pullProgress(_ y: CGFloat) -> CGFloat { min(1, max(0, y / 320)) }
    public static func dismisses(translation: CGSize, predicted: CGSize) -> Bool {
        guard translation.height > 0, translation.height > abs(translation.width) else { return false }
        return translation.height > dismissPull || (translation.height > 24 && predicted.height > dismissFling)
    }
}

/// 大图开着还是关着。关两次只算一次；上一次动画的结尾不会影响后来的开关。
public struct StoryPhotoStage: Equatable, Sendable {
    public enum Phase: Equatable, Sendable { case closed, opening, open, closing }
    public private(set) var phase: Phase = .closed
    private var turn = 0
    public init() {}
    public var isVisible: Bool { phase != .closed }
    /// 能不能放大、拖动、关闭。
    public var isLive: Bool { phase == .opening || phase == .open }

    /// 返回这一次的号，动画走完时交回来；nil 表示不用动。
    public mutating func open() -> Int? {
        guard !isLive else { return nil }
        phase = .opening; turn += 1
        return turn
    }
    public mutating func close() -> Int? {
        guard isLive else { return nil }
        phase = .closing; turn += 1
        return turn
    }
    /// 真的关完了才返回 true。
    public mutating func finish(_ n: Int) -> Bool {
        guard n == turn else { return false }
        switch phase {
        case .opening: phase = .open; return false
        case .closing: phase = .closed; return true
        case .open, .closed: return false
        }
    }
}
