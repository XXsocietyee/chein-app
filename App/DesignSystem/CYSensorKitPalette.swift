import SwiftUI

// G8 sensor kits (docs/parity-g8/kits-parts/sensor.md): the MP `ds-ok` signal colours the kits paint themselves.
/// MP kit-owned signal colours (`ds-ok` values in playkit-compass / quiethold / shout wxss).
enum NativeSensorTone {
    /// ballshake field ground without a look (`--pk-embed-bg` fallback #0a0a0b).
    static let field = CYRGB(hex: 0x0A0A0B).swiftUIColor
    /// 对准绿 / 绿档 / 过线绿 #3ecf8e.
    static let ok = CYRGB(hex: 0x3ECF8E).swiftUIColor
    /// 目标针红 and 北 #ff6b6b.
    static let needle = CYRGB(hex: 0xFF6B6B).swiftUIColor
    /// 提醒黄 #f5b95f (low accuracy, drift).
    static let caution = CYRGB(hex: 0xF5B95F).swiftUIColor
    /// quiethold 黄档 #d9a327 / 红档 #e0464c and its ink #e8f0ea.
    static let quietMid = CYRGB(hex: 0xD9A327).swiftUIColor
    static let quietHot = CYRGB(hex: 0xE0464C).swiftUIColor
    static let quietInk = CYRGB(hex: 0xE8F0EA).swiftUIColor
    /// `.qt` / `.qt--mid` / `.qt--hot` card gradients (top → bottom).
    static func quietGround(_ band: Int) -> [Color] {
        switch band {
        case 2: return [CYRGB(hex: 0x2A0F10).swiftUIColor, CYRGB(hex: 0x120607).swiftUIColor]
        case 1: return [CYRGB(hex: 0x1A1408).swiftUIColor, CYRGB(hex: 0x0A0805).swiftUIColor]
        default: return [CYRGB(hex: 0x0D1512).swiftUIColor, CYRGB(hex: 0x050A08).swiftUIColor]
        }
    }
}
