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
