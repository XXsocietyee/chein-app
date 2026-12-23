import Foundation
import SRCore
import SRSkins

/// 收藏那一枚的尺寸和图案，照网页的 `.stamp` `.tok` `.pin` `.tkt`。背包里是小的，刚盖上那一下是大的。
public struct StoryStampSize: Equatable, Sendable {
    /// 一格多大，所有尺寸都是它的倍数。
    public var unit: Double, isBig: Bool
    public init(_ look: Look, big: Bool) {
        isBig = big
        unit = switch look { case .paper: big ? 15 : 8; case .stardust: big ? 1 : 0.5; case .survival: big ? 1 : 0.52; case .cyber: big ? 1 : 0.46 }
    }
}

/// 末世徽章上的天气，由配色定。
public enum StoryPinSky: String, CaseIterable, Sendable {
    case storm, rain, snow, clear, fog
    public init(_ palette: Palette) {
        self = switch palette { case .standard: .storm; case .red: .rain; case .blue: .snow; case .yellow: .clear; case .white: .fog }
    }
    /// 珐琅里从上到下三种颜色，中间那种在 55%。
    public var colors: [RGBA] {
        switch self {
        case .storm: [RGBA(0x1A2233), RGBA(0x10172A), RGBA(0x090D18)]
        case .rain: [RGBA(0x7C98B6), RGBA(0x557290), RGBA(0x3D566F)]
        case .snow: [RGBA(0xAFC4DF), RGBA(0x7D93AF), RGBA(0x5C7390)]
        case .clear: [RGBA(0x2D5A9C), RGBA(0x4E7DBC), RGBA(0xA6C0E2)]
        case .fog: [RGBA(0xBDB9AE), RGBA(0xC1C5C4), RGBA(0x7B8784)]
        }
    }
}

/// 星图徽章里那几颗星，同一站永远同一个样子，和网页同一套算法。坐标 0～100。
public struct StoryStarChart: Equatable, Sendable {
    public struct Star: Equatable, Sendable { public var x: Double, y: Double, r: Double }
    public var stars: [Star], branch: [Star], dust: [Star]

    /// `index` 从 0 起。
    public init(index: Int, name: String) {
        var a = UInt32(truncatingIfNeeded: index &* 977 &+ name.utf16.count &* 131 &+ 7)
        if a == 0 { a = 1 }
        func r() -> Double {
            a = a &+ 0x6D2B79F5
            var t = (a ^ a >> 15) &* (1 | a)
            t = (t &+ (t ^ t >> 7) &* (61 | t)) ^ t
            return Double(t ^ t >> 14) / 4294967296
        }
        let n = 5 + Int(r() * 3), start = r() * 6.28
        var points: [Star] = []
        for k in 0..<n {
            let turn = start + Double(k) / Double(n) * 5.6 + (r() - 0.5) * 0.5, far = 10 + r() * 22
            points.append(Star(x: 50 + cos(turn) * far, y: 50 + sin(turn) * far * 0.92, r: 0))
        }
        let end = Star(x: 50 + (r() - 0.5) * 12, y: 50 + (r() - 0.5) * 12, r: 0)
        branch = [points[n / 2], end]
        for k in points.indices { points[k].r = k == 0 ? 2.1 : 0.9 + r() }
        dust = (0..<14).map { _ in
            let turn = r() * 6.28, far = r() * 34, size = 0.25 + r() * 0.35
            _ = r()
            return Star(x: 50 + cos(turn) * far, y: 50 + sin(turn) * far, r: size)
        }
        stars = points
    }
}

public extension StoryStampFlight {
    /// 落下以后多久盖上那一下：邮戳、连线、扫光、打孔都从这里起。
    static let mark = 0.52
    /// 邮戳压下去 0.22 秒；连线晚 0.15 秒起、走 1 秒；扫光晚 0.1 秒起、走 0.9 秒；打孔 0.28 秒。
    static let press = 0.22, draw = 1.0, sweep = 0.9, punch = 0.28

    /// 一段动作走到几成。`t` 从盖上算起。
    static func part(_ t: Double, delay: Double = 0, over seconds: Double) -> Double { min(1, max(0, (t - delay) / seconds)) }

    /// 落进去时背包弹一下：先大到 1.25，再晃回来。
    static func bump(at t: Double) -> Double { 1 + 0.25 * (1 - spring(max(0, t), stiffness: 260, damping: 9)) }
}
