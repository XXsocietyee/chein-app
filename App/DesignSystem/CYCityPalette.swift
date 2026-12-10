import SwiftUI

/// City Monopoly literal colours (Figma `District` collection 426:1237, `Moment/Art`, owner Q1/Q11).
/// The only place the City kit (`App/CityKit`) reads raw colour values; views use `CityTokens`.
enum CYCityPalette {
    /// `district/1…6` dark-mode band colours; index 0 is `surface-3` (no district / unlit).
    static func district(_ index: Int) -> Color {
        switch index {
        case 1: return Color(red: 0.310, green: 0.525, blue: 0.918)   // 武康路 blue: the only blue on the map (Q1)
        case 2: return Color(red: 0.180, green: 0.741, blue: 0.627)   // teal
        case 3: return Color(red: 0.941, green: 0.584, blue: 0.290)   // orange
        case 4: return Color(red: 0.902, green: 0.400, blue: 0.420)   // coral
        case 5: return Color(red: 0.820, green: 0.741, blue: 0.290)   // mustard
        case 6: return Color(red: 0.443, green: 0.722, blue: 0.341)   // green
        default: return Color(red: 0.235, green: 0.235, blue: 0.247)
        }
    }
    /// `ink-inv` on a district band (5.6–10.5:1 on bands 1–6).
    static let bandInk = Color(red: 0.039, green: 0.039, blue: 0.039)
    /// "You" on the map: the primary-button white (Q1).
    static let mine = Color(red: 0.961, green: 0.961, blue: 0.969)
    /// The 积分 coin and the gold of the die and seal (`Moment/Art`).
    static let coin = Color(red: 0.965, green: 0.773, blue: 0.267)
    static let gold = Color(red: 0.86, green: 0.55, blue: 0.10)
    /// The lost die (grey, sinks).
    static let lostTop = Color(white: 0.55)
    static let lostBottom = Color(white: 0.32)

    // MARK: City Monopoly game screen (approved prototype, city-monopoly-plan.md §2.2)

    /// Store-type colours: colour means store type only. Keys are `CityMonoType` raw values.
    static func monoType(_ key: String) -> Color {
        switch key {
        case "restaurant": return Color(red: 1.000, green: 0.624, blue: 0.039)  // 餐厅 #FF9F0A
        case "coffee": return Color(red: 0.675, green: 0.557, blue: 0.408)      // 咖啡 #AC8E68
        case "bakery": return Color(red: 1.000, green: 0.561, blue: 0.639)      // 烘焙 #FF8FA3
        case "bar": return Color(red: 0.749, green: 0.353, blue: 0.949)         // 酒吧 #BF5AF2
        case "books": return Color(red: 0.039, green: 0.518, blue: 1.000)       // 书店 #0A84FF
        case "shop": return Color(red: 0.392, green: 0.824, blue: 1.000)        // 小店 #64D2FF
        case "landmark": return Color(red: 0.369, green: 0.361, blue: 0.902)    // 地标 #5E5CE6
        case "park": return Color(red: 0.188, green: 0.820, blue: 0.345)        // 公园 #30D158
        case "lane": return Color(red: 1.000, green: 0.271, blue: 0.227)        // 里弄 #FF453A
        case "chance": return Color(red: 1.000, green: 0.839, blue: 0.039)      // 机会格 #FFD60A
        default: return Color(red: 0.557, green: 0.557, blue: 0.576)            // #8E8E93
        }
    }
    /// Ink on a type colour (the prototype's `catInk`: black on light colours, white on dark).
    static func monoInk(_ key: String) -> Color {
        switch key {
        case "restaurant", "bakery", "shop", "chance": return Color.black
        default: return Color.white
        }
    }
    /// Opaque graphite pop-up: #2A2A2D → #1C1C1E → #161618, inner surfaces #2C2C2E.
    static let monoPopTop = Color(red: 0.165, green: 0.165, blue: 0.176)
    static let monoPopMid = Color(red: 0.110, green: 0.110, blue: 0.118)
    static let monoPopBottom = Color(red: 0.086, green: 0.086, blue: 0.094)
    static let monoInner = Color(red: 0.173, green: 0.173, blue: 0.180)
    /// Secondary pill #3A3A3C; other owners on the map, neutral grey #636366.
    static let monoSecondary = Color(red: 0.227, green: 0.227, blue: 0.235)
    static let monoOther = Color(red: 0.388, green: 0.388, blue: 0.400)
    /// Text #F5F5F7 and rgba(235,235,245,.62).
    static let monoText = Color(red: 0.961, green: 0.961, blue: 0.969)
    static let monoTextSecondary = Color(red: 0.922, green: 0.922, blue: 0.961).opacity(0.62)
    /// Gold is money only (coins, rent bubbles, income numbers).
    static let monoGold = Color(red: 1.000, green: 0.839, blue: 0.039)
    static let monoPositive = Color(red: 0.188, green: 0.820, blue: 0.345)
    static let monoNegative = Color(red: 1.000, green: 0.271, blue: 0.227)
}

#if DEBUG && canImport(UIKit)
import UIKit
/// DEBUG: a drawn storefront stand-in for the claim photo (gradient sky, a facade and an awning). Labelled FIXTURE in
/// every shot; never shipped.
enum CityFixturePhoto {
    static func storefront() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 640, height: 480)).image { context in
            let cg = context.cgContext
            let colors = [UIColor(red: 0.95, green: 0.72, blue: 0.48, alpha: 1).cgColor, UIColor(red: 0.30, green: 0.36, blue: 0.55, alpha: 1).cgColor]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 480), options: [])
            }
            UIColor(red: 0.62, green: 0.48, blue: 0.38, alpha: 1).setFill(); cg.fill(CGRect(x: 90, y: 150, width: 460, height: 330))
            UIColor(red: 0.16, green: 0.32, blue: 0.26, alpha: 1).setFill(); cg.fill(CGRect(x: 70, y: 230, width: 500, height: 44))
            UIColor(red: 0.98, green: 0.88, blue: 0.62, alpha: 1).setFill()
            for x in stride(from: 130, to: 520, by: 130) { cg.fill(CGRect(x: CGFloat(x), y: 300, width: 80, height: 110)) }
            UIColor(red: 0.20, green: 0.16, blue: 0.14, alpha: 1).setFill(); cg.fill(CGRect(x: 280, y: 330, width: 80, height: 150))
        }
    }
}
#endif
