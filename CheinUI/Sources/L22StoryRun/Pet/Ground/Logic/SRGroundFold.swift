import Foundation

/// 正在读的这一页绕着底边倒下去，成了地面；掷完再立起来。四种材料四种倒法，起来是同一条路倒着走。
public struct SRGroundFold: Equatable, Sendable {
    public static let fallDuration = 0.56, riseDuration = 0.52
    /// 这一刻页面拍到地上，雨地溅起两圈水。
    public static let landing = 0.58
    public init() {}

    /// progress 0 立着、1 倒平。angle 是度；dissolve 是字散掉了多少，怎么散由主题定（糊、渗、冲、卷帘）。
    public func pose(at progress: Double, look: DGLook) -> (angle: Double, textOpacity: Double, dissolve: Double) {
        let p = progress.isFinite ? min(1, max(0, progress)) : 0
        switch look {
        case .stardust:
            return (90 * ease(p), 1 - srGroundSmooth(0.35, 0.95, p), p * p)
        case .paper:
            let angle = p < 0.74 ? 90 * pow(p / 0.74, 2.4) : 90 - 5 * sin((p - 0.74) / 0.26 * .pi) * (1 - p) * 3
            return (angle, 1 - srGroundSmooth(0.62, 1, p), srGroundSmooth(0.62, 1, p))
        case .survival:
            return (p < 0.58 ? 90 * pow(p / 0.58, 2) : 90, 1 - srGroundSmooth(0.8, 1, p), min(1, max(0, (p - 0.3) / 0.7)))
        case .cyber:
            return (90 * ease(min(1, (p * 7).rounded() / 7)), 1 - srGroundSmooth(0.85, 1, p), p)
        }
    }

    private func ease(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }

    /// 末世：水从上往下冲，每一列冲到哪（0 顶、1 底）。一共 41 列。
    public static func washLine(column: Int, dissolve: Double) -> Double {
        let i = Double(column), wave = 0.5 + 0.3 * sin(i / 40 * 9.4 + 0.6) + 0.2 * sin(i / 40 * 20 + 2)
        return min(1, max(0, dissolve * 1.6 - wave * 0.6))
    }

    /// 城市：卷帘 11 片，第几片还剩多厚（1 是整片都在）。
    public static func slat(_ index: Int, dissolve: Double) -> Double {
        let top = Double(index) / 11
        return 1 - min(1, max(0, dissolve * 1.9 - (1 - top) * 0.9))
    }

    /// 绕屏幕底边转、从地平线那一点看过去，写成 3×3 的矩阵（一行一行排，点是行向量）。
    /// 网页的视距是 603，正好等于镜头的焦距，所以倒平以后和地面严丝合缝；这里直接用镜头的焦距。
    public static func matrix(angle: Double, camera: DGCamera) -> [Double] {
        let a = angle * .pi / 180, c = cos(a), s = sin(a) / camera.focal
        let h = camera.height, cx = camera.width / 2, hz = camera.horizon
        // w = 1 + (h - y)·s；x' = (x - cx)/w + cx；y' = (h + (y - h)·c - hz)/w + hz
        return [1, 0, 0,
                -cx * s, c - hz * s, -s,
                cx * h * s, h - h * c + hz * h * s, 1 + h * s]
    }

    public static func apply(_ m: [Double], x: Double, y: Double) -> (x: Double, y: Double) {
        let w = m[2] * x + m[5] * y + m[8]
        return ((m[0] * x + m[3] * y + m[6]) / w, (m[1] * x + m[4] * y + m[7]) / w)
    }
}
