import Foundation

/// 颜色只用 0…255 的三个数来算，和网页同一套公式，两边才对得上。
public struct SRGroundRGB: Equatable, Sendable {
    public var r: Double, g: Double, b: Double
    public init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }

    public static let black = SRGroundRGB(0, 0, 0)
    public static let white = SRGroundRGB(255, 255, 255)

    /// 认 `#rgb` 和 `#rrggbb`；认不出的当中灰，和网页一样，不崩。
    public init(hex: String) {
        var text = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        if text.count == 3 { text = text.map { "\($0)\($0)" }.joined() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { self.init(136, 136, 136); return }
        self.init(Double((value >> 16) & 255), Double((value >> 8) & 255), Double(value & 255))
    }

    public var hex: String {
        let digits = Array("0123456789abcdef")
        var out = "#"
        for channel in [r, g, b] {
            let v = Int(min(255, max(0, channel)).rounded())
            out.append(digits[v / 16]); out.append(digits[v % 16])
        }
        return out
    }

    public func mixed(_ other: SRGroundRGB, _ t: Double) -> SRGroundRGB {
        SRGroundRGB(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t)
    }

    /// 相对亮度 0…1。
    public var luminance: Double {
        func line(_ channel: Double) -> Double {
            let v = channel / 255
            return v <= 0.04 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * line(r) + 0.7152 * line(g) + 0.0722 * line(b)
    }

    public static func contrast(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
    public func contrast(with other: SRGroundRGB) -> Double { Self.contrast(luminance, other.luminance) }

    /// 从自己往 target 挪，一步 2%，第一个合格的就停。
    func reach(_ target: SRGroundRGB, until ok: (SRGroundRGB) -> Bool) -> SRGroundRGB {
        for step in 0..<50 {
            let color = mixed(target, Double(step) * 0.02)
            if ok(color) { return color }
        }
        return target
    }
}

func srGroundSmooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
}
