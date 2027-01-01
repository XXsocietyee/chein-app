import Foundation
import SRCore

/// 五个站成一排，转一圈接得上头。长度单位是「宽 750 时的 1」，和小程序 `pet-picker/pick.wxs` 同一套数字。
public enum PetRow {
    public static let count = Pet.allCases.count
    public static let cell = (width: 370.0, height: 392.0)
    /// 脚底在格子高度的这个位置，缩放从这里算，五个才站在同一条地上。
    public static let foot = 0.93
    /// 手指拖多远算一格。
    public static let step = 150.0

    public struct Place: Equatable, Sendable { public var x, scale, opacity, front: Double }

    public static func wrap(_ d: Double) -> Double {
        let n = Double(count), r = d - (d / n).rounded() * n
        return r
    }
    public static func index(_ pos: Double) -> Int { ((Int(pos.rounded()) % count) + count) % count }

    /// 第 i 个，正中间是 `pos`（可以是小数，可以一直往一边加）。
    public static func place(_ i: Int, pos: Double) -> Place {
        let d = wrap(Double(i) - pos), a = abs(d)
        let x = a <= 1 ? 178 * a : 178 + 94 * (a - 1)
        let k = a <= 1 ? 1 - 0.53 * a : 0.47 - 0.10 * (a - 1)
        return Place(x: d < 0 ? -x : x, scale: k, opacity: a <= 2 ? 1 : max(0, 1 - (a - 2) * 2), front: -a)
    }
    /// 从 `pos` 走最近的路到第 i 个。
    public static func target(_ i: Int, from pos: Double) -> Double { pos + wrap(Double(i) - pos) }
}

extension Pet {
    public enum StillSize: String, Sendable { case stage, small }
    /// 不动的那张。
    public func still(_ size: StillSize) -> URL { PetSheet.base.appendingPathComponent("\(rawValue)/still@\(size.rawValue).webp") }
}
