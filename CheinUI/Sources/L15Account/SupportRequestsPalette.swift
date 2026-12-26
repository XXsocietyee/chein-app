import SwiftUI

/// st-support: the neutral greys and sizes of phones C1 / C2 (`ui1-settings/index.html`, `.tk`, `.chp`, `.gl`, `.st`).
/// CheinDesign's player palette is warm (#15110D / #231D17); the approved phones are black, white and grey.
/// Private here until U10 adopts them (see the PR's "For U10").
enum SupportRequestsPalette {
    private static func grey(_ v: Double) -> Color { Color(white: v / 255) }
    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    /// `.dk` page ground.
    static let ground = Color.black
    /// `.tk`, `.gl` card #1C1C1E.
    static let card = rgb(28, 28, 30)
    /// `.chp.g` finished label fill #2C2C2E; also row rules and the step rail.
    static let fill = rgb(44, 44, 46)
    /// `.chp.g` finished label text #C7C7CC.
    static let finishedLabel = rgb(199, 199, 204)
    /// `.tk .t` meta text, `.gl` values #98989D.
    static let meta = rgb(152, 152, 157)
    /// `.tk.old p` finished subject #A1A1A6.
    static let finishedText = rgb(161, 161, 166)
    /// `.st i` open ring #48484A (not used for finished steps).
    static let ring = grey(72)
    static let ink = Color.white
    static let onInk = Color.black

    /// `.tk` 20 pt corners, `.gl` 18 pt, `.chp` 26 pt capsule.
    static let ticketRadius: CGFloat = 20
    static let groupRadius: CGFloat = 18
    static let chipHeight: CGFloat = 26
    /// `.st i` 24 pt step dot.
    static let stepDot: CGFloat = 24
    static let stepRail: CGFloat = 2
}
