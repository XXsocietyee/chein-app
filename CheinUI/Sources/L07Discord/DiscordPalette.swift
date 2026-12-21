import SwiftUI

/// Letter-avatar colours from the prototype (`CH.people` / channel-admin.js `COLORS`, proto/pages/channel/_shared.js).
/// Lane-private until U10 adds a shared avatar palette to CheinDesign (kit request in the G3 PR).
enum DiscordPalette {
    static let green = Color(red: 47 / 255, green: 94 / 255, blue: 58 / 255)
    static let navy = Color(red: 58 / 255, green: 76 / 255, blue: 122 / 255)
    static let maroon = Color(red: 122 / 255, green: 58 / 255, blue: 58 / 255)
    static let brown = Color(red: 141 / 255, green: 90 / 255, blue: 43 / 255)
    static let indigo = Color(red: 94 / 255, green: 92 / 255, blue: 230 / 255)
    static let rose = Color(red: 194 / 255, green: 24 / 255, blue: 91 / 255)
    static let grey = Color(red: 85 / 255, green: 85 / 255, blue: 85 / 255)

    static let all: [Color] = [green, navy, maroon, brown, indigo, rose, grey]

    /// `ROLE_COL` (zz-social.js): orange, blue, green, light grey, purple, salmon, cyan.
    static let role: [Color] = [
        Color(red: 255 / 255, green: 179 / 255, blue: 64 / 255),
        Color(red: 100 / 255, green: 168 / 255, blue: 255 / 255),
        Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255),
        Color(red: 199 / 255, green: 199 / 255, blue: 199 / 255),
        Color(red: 191 / 255, green: 90 / 255, blue: 242 / 255),
        Color(red: 255 / 255, green: 105 / 255, blue: 97 / 255),
        Color(red: 90 / 255, green: 200 / 255, blue: 250 / 255)
    ]

    /// The prototype person behind a letter avatar keeps its own colour everywhere (陈 brown, 野 green, 墨 indigo,
    /// 柚 rose, 北 navy); other letters fall back to the palette by index.
    static func avatar(letter: String, index: Int) -> Color {
        switch letter {
        case "陈": brown
        case "野": green
        case "墨": indigo
        case "柚": rose
        case "北": navy
        case "圣": maroon
        default: all[((index % all.count) + all.count) % all.count]
        }
    }
}

/// Prototype `.state-box .ico` (proto.js `ui.empty` / c7-kit-1219e.js): 160° gradient #2C2C2E → #1C1C1E,
/// a 0.5 pt white-14% inner stroke, a black-40% drop shadow and two faint white ring halos.
enum DiscordStatePalette {
    static let tileTop = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    static let tileBottom = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let tileStroke = Color.white.opacity(0.14)
    static let tileShadow = Color.black.opacity(0.4)
    static let innerRing = Color.white.opacity(0.07)
    static let outerRing = Color.white.opacity(0.035)
}
