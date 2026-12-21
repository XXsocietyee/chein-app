import SwiftUI

/// Colours of the native game-mode boards (城市大富翁, 城市迷雾, 城市定向), from the owner's finished games
/// (proto/games/monopoly.html, mist.html, world/) and their prototype pages (pages/gameplay/monopoly.js, city-fog.js,
/// orienteering.js). Token file: the only place these games define colours.
enum L19ModeColor {
    /// `.mono9-c` coin / rent bubble gold #F2B705, deep #E0A100.
    static let gold = Color(red: 242 / 255, green: 183 / 255, blue: 5 / 255)
    static let goldDeep = Color(red: 224 / 255, green: 161 / 255, blue: 0)
    static let goldSoft = Color(red: 255 / 255, green: 233 / 255, blue: 168 / 255)
    /// Awning stripes (`.mono9-tile .awn`): orange #F28C28 on the owner's v9 board, white between.
    static let awning = Color(red: 242 / 255, green: 140 / 255, blue: 40 / 255)
    /// House roofs #30A14E, hotel #D70015.
    static let house = Color(red: 48 / 255, green: 161 / 255, blue: 78 / 255)
    static let hotel = Color(red: 215 / 255, green: 0, blue: 21 / 255)
    /// Me: purple core with a breathing glow (#5E5CE6).
    static let me = Color(red: 94 / 255, green: 92 / 255, blue: 230 / 255)
    /// Apple-Maps nav blue #0A84FF (route, locate button, 继续导航).
    static let navBlue = Color(red: 10 / 255, green: 132 / 255, blue: 1)
    /// Rival players' avatar badges on the board (林 / 杰 / 周 …).
    static let rivals: [Color] = [
        Color(red: 142 / 255, green: 110 / 255, blue: 1),
        Color(red: 230 / 255, green: 30 / 255, blue: 120 / 255),
        Color(red: 1, green: 120 / 255, blue: 40 / 255),
        Color(red: 48 / 255, green: 176 / 255, blue: 199 / 255),
    ]
    /// Board ground behind the map while tiles load (#0e1218).
    static let board = Color(red: 14 / 255, green: 18 / 255, blue: 24 / 255)
    /// Pop-up graphite (CITY-MONOPOLY-PLAN §2.2: #2A2A2D → #1C1C1E, inner #2C2C2E).
    static let graphite = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
    static let graphiteInner = Color(red: 44 / 255, green: 44 / 255, blue: 46 / 255)
    /// Fog: green 出发 #30D158 (also 点亮 progress), fog veil rgba(7,7,10,.84).
    static let go = Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255)
    static let veil = Color(red: 7 / 255, green: 7 / 255, blue: 10 / 255)
    /// Fog finds glow #FFD60A, pause orange #FF9F0A.
    static let glow = Color(red: 1, green: 214 / 255, blue: 10 / 255)
    static let pause = Color(red: 1, green: 159 / 255, blue: 10 / 255)
    /// End / danger red text #FF6961 on the dark 结束导航 pill (#3A1F22).
    static let end = Color(red: 1, green: 105 / 255, blue: 97 / 255)
    static let endFill = Color(red: 58 / 255, green: 31 / 255, blue: 34 / 255)
    /// Finds' sticker colours (city-fog.js FINDS).
    static let finds: [Color] = [
        Color(red: 1, green: 159 / 255, blue: 10 / 255),
        Color(red: 10 / 255, green: 132 / 255, blue: 1),
        Color(red: 48 / 255, green: 209 / 255, blue: 88 / 255),
        Color(red: 46 / 255, green: 158 / 255, blue: 91 / 255),
        Color(red: 172 / 255, green: 142 / 255, blue: 104 / 255),
    ]
}
