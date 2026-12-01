import SwiftUI

/// wave2 cinema-ticket memorial poster palette (MP `subpackageJourney/utils/share-card.js` `C`, aligned with
/// `pages/play/utils/route-card.js`). The exported poster keeps fixed canvas colours in every theme.
enum CYCinemaTicket {
    static let page = CYRGB(hex: 0x0E0C0B).swiftUIColor
    static let topLight = CYRGB(hex: 0x1D1816).swiftUIColor
    static let stub = CYRGB(hex: 0x141110).swiftUIColor
    static let notch = CYRGB(hex: 0x070606).swiftUIColor
    static let gold = CYRGB(hex: 0xE5C27A).swiftUIColor
    static let goldSoft = CYRGB(hex: 0xE5C27A, alpha: 0.16).swiftUIColor
    static let goldLine = CYRGB(hex: 0xE5C27A, alpha: 0.36).swiftUIColor
    static let text = CYRGB(hex: 0xF7F2E8).swiftUIColor
    static let muted = CYRGB(hex: 0xF7F2E8, alpha: 0.72).swiftUIColor
    static let route = CYRGB(hex: 0xE5C27A, alpha: 0.82).swiftUIColor
    /// MP `SIZES`: post 360×450 (4:5), story 270×480 (9:16).
    static let postSize = CGSize(width: 360, height: 450)
    static let storySize = CGSize(width: 270, height: 480)

    /// MP canvas type roles (`w * k` px on a 360 pt post): badge 0.042, title 0.082, quote 0.038, meta 0.046,
    /// mark 0.048. Semantic styles at the poster's pinned Dynamic Type size (`typeSize`) land on those sizes.
    enum Role { case badge, title, quote, meta, mark }

    static func font(_ role: Role) -> Font {
        switch role {
        case .badge: return .system(.subheadline, design: .default, weight: .semibold)
        case .title: return .system(.title, design: .serif, weight: .heavy)
        case .quote: return .system(.footnote, design: .serif, weight: .regular)
        case .meta: return .system(.callout, design: .default, weight: .medium)
        case .mark: return .system(.headline, design: .default, weight: .heavy)
        }
    }

    /// The exported poster is a fixed canvas, not reading text: post at `.large`, the narrower story at `.xSmall`.
    static func typeSize(story: Bool) -> DynamicTypeSize { story ? .xSmall : .large }
}
