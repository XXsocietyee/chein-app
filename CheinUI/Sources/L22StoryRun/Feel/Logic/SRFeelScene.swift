import Foundation

/// 画上去的一笔。坐标按 390 宽的画面算，外面按屏宽放大。
struct SRFeelMark: Equatable, Sendable {
    enum Shape: Equatable, Sendable { case dot(SRFeelPoint, radius: Double), stroke([SRFeelPoint], width: Double) }
    var shape: Shape, alpha: Double, glow = 0.0
}

/// 网页的 ease-out，cubic-bezier(0, 0, .58, 1)。
enum SRFeelEase { static func out(_ t: Double) -> Double { SRFeelCurve.easeOut.at(t) } }

/// 掷出 20：二十道光，一面一道。扣、加、得幸运都由 `SRFeelMeter` 那一颗自己演，不在这里。
struct SRFeelScene: Equatable, Sendable {
    static let nova = 0.9
    let look: DGLook, center: SRFeelPoint, reduced: Bool
    init(look: DGLook, center: SRFeelPoint, reduced: Bool = false) { self.look = look; self.center = center; self.reduced = reduced }
    var duration: Double { reduced ? 0 : Self.nova }

    func marks(at time: Double) -> [SRFeelMark] {
        guard time >= 0, time < duration else { return [] }
        let t = time / Self.nova, e = 1 - pow(1 - t, 3), near = 70 + 250 * e * e, far = 70 + 330 * e
        return (0..<20).flatMap { i -> [SRFeelMark] in
            let a = Double(i) / 20 * 2 * .pi - .pi / 2
            func at(_ r: Double) -> SRFeelPoint { SRFeelPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r) }
            if look == .stardust { return (0..<5).map { j in SRFeelMark(shape: .dot(at(near + (far - near) * Double(j) / 4), radius: 2.6 - Double(j) * 0.4), alpha: 1 - t * t) } }
            return [SRFeelMark(shape: .stroke([at(near), at(far)], width: look == .paper ? 7 : 3), alpha: 1 - t * t, glow: look == .cyber ? 14 : 0)]
        }
    }
}

/// 题面不再让开了。`Questions/Shell/QZQuestionModel` 的 flinch 还拿这三个数让题面退到两成，那边删掉那三行，这一段就一起删。
/// 在那以前只退 0.03 秒，慢慢变的 0.25 秒才走了一点点，看不出来。
extension SRFeelScene {
    static let wait = 0.0, fly = 0.0
    static func breaking(_ look: DGLook) -> Double { 0.05 }
}
