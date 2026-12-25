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

/// MP `playkit-reaction` stage colours (`.rx--wait` / `.rx--go` / `.rx--early` / `.rx--done`, `ds-ok`: the colour is the rule).
enum CYReactionPalette {
    /// 0 wait / idle #c5372f, 1 go #22c55e, 2 early #1b1b22, 3 done #0f172a.
    static func stage(_ tone: Int) -> Color {
        switch tone {
        case 1: return CYRGB(hex: 0x22C55E).swiftUIColor
        case 2: return CYRGB(hex: 0x1B1B22).swiftUIColor
        case 3: return CYRGB(hex: 0x0F172A).swiftUIColor
        default: return CYRGB(hex: 0xC5372F).swiftUIColor
        }
    }
}

/// MP `playkit-countdown` 一钟油: white face #fff, oil #0B0B0C.
enum CYCountdownPalette {
    static let face = CYRGB(hex: 0xFFFFFF).swiftUIColor
    static let oil = CYRGB(hex: 0x0B0B0C).swiftUIColor
}

/// MP `playkit-walk` amber LCD and stat tiles (`.wk__lcd` / `.wk__stat`, `ds-ok` prop colours).
enum CYWalkPalette {
    /// `.wk__n` / `.wk__bar-i` amber #F5A200.
    static let amber = CYRGB(hex: 0xF5A200).swiftUIColor
    /// `.wk__k` #C98A12 and `.wk__hint` / `.wk__sub` #8A6413.
    static let label = CYRGB(hex: 0xC98A12).swiftUIColor
    static let hint = CYRGB(hex: 0x8A6413).swiftUIColor
    /// `.wk__lcd` panel gradient #171106 → #0E0B04.
    static let panel = [CYRGB(hex: 0x171106).swiftUIColor, CYRGB(hex: 0x0E0B04).swiftUIColor]
    /// `.wk__stat` #141416 with a #202024 edge, `.wk__dt` #7C7C82, `.wk__dd` #F2F2F2.
    static let statFace = CYRGB(hex: 0x141416).swiftUIColor
    static let statEdge = CYRGB(hex: 0x202024).swiftUIColor
    static let statLabel = CYRGB(hex: 0x7C7C82).swiftUIColor
    static let statInk = CYRGB(hex: 0xF2F2F2).swiftUIColor
}

/// `playkit-stopwatch` 没停准: the app's error red, readable on the black task page and on a light look.
enum CYStopwatchPalette {
    static let miss = CYColor.dangerText
}
