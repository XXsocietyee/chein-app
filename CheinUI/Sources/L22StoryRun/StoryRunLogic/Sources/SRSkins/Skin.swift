import SRCore

/// 0～1 的颜色，不依赖界面。A1-b 填满四套主题 × 五种配色。
public struct RGBA: Equatable, Sendable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(_ hex: UInt32, _ a: Double = 1) {
        r = Double(hex >> 16 & 255) / 255; g = Double(hex >> 8 & 255) / 255; b = Double(hex & 255) / 255; self.a = a
    }
}

public struct Skin: Equatable, Sendable {
    /// 骰子：底、数字、棱
    public struct Die: Equatable, Sendable { public var body: RGBA, number: RGBA, edge: RGBA }
    public var look: Look, palette: Palette
    public var ground: RGBA, ink: RGBA, dim: RGBA, line: RGBA, accent: RGBA
    public var right: RGBA, wrong: RGBA
    public var die: Die
}

extension Skin {
    /// 占位：A1-b 会换成完整的表，签名不变。
    public static func of(_ look: Look, _ palette: Palette) -> Skin {
        Skin(look: look, palette: palette, ground: RGBA(0x000000), ink: RGBA(0xffffff), dim: RGBA(0xffffff, 0.6), line: RGBA(0xffffff, 0.2), accent: RGBA(0xffffff),
             right: RGBA(0x22b455), wrong: RGBA(0xff3b30), die: .init(body: RGBA(0xe6e9ef), number: RGBA(0xffffff), edge: RGBA(0xffffff)))
    }
}
