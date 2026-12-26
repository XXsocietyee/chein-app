import SwiftUI

/// ui-1 roam-tab (design/ui1-1222 `ui1-roam/index.html`, phones A1 and A2): the neutral black, white and grey values
/// the approved phones use. CheinDesign's player palette is the warm paper-dark set and has no neutral greys, so the
/// lane keeps them here privately (listed under "For U10" in the PR). Nothing outside the 漫游 tab reads these.
enum RoamTabTokens {
    private static func grey(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    // MARK: colours (CSS in the design file → role)

    /// `.dk{background:#000}` page ground of both panes.
    static let ground = grey(0x000000)
    /// `#070707` ticket notches (the page showing through).
    static let notch = grey(0x070707)
    /// `#fff` ticket body, selected tab, selected dot.
    static let ink = grey(0xFFFFFF)
    /// `#000` ticket title.
    static let ticketInk = grey(0x000000)
    /// `.tk .bd small{color:#6b6b70}`.
    static let ticketMute = grey(0x6B6B70)
    /// `.tk .te{border-left:2px dashed #cfcfd3}`.
    static let tear = grey(0xCFCFD3)
    /// `.tk .st{background:#1c1c1e}` stub without a cover.
    static let stub = grey(0x1C1C1E)
    /// `.xcx-empty{background:linear-gradient(180deg,#1c1c1e,#111)}`: its lower end.
    static let emptyFoot = grey(0x111111)
    /// `.dots i{background:#48484a}`.
    static let dotOff = grey(0x48484A)
    /// `#8e8e93` unselected tab, labels, counts.
    static let mute = grey(0x8E8E93)
    /// `#c7c7cc` card captions over photos.
    static let photoCaption = grey(0xC7C7CC)
    /// `.let`, `.sea` panels `#141416`.
    static let panel = grey(0x141416)
    /// `.let .q{border-top:1px solid #232326}`.
    static let rule = grey(0x232326)
    /// `.let .h svg circle` `#2c2c2e`.
    static let badge = grey(0x2C2C2E)
    /// `.tl3 img{background:#fff}` tile ground.
    static let tileGround = grey(0xFFFFFF)
    /// `.me` my-location dot halo `rgba(255,255,255,.12)`.
    static let halo = grey(0xFFFFFF, 0.12)

    // metal stamp `.med` (earned): radial silver.
    static let medalStops: [Gradient.Stop] = [
        .init(color: grey(0xFFFFFF), location: 0),
        .init(color: grey(0xE9EBEE), location: 0.18),
        .init(color: grey(0xB9BDC3), location: 0.46),
        .init(color: grey(0x8E939A), location: 0.62),
        .init(color: grey(0xD6D9DD), location: 0.78),
        .init(color: grey(0x73787F), location: 1)
    ]
    /// `.med{color:#2f3236}` glyph on silver.
    static let medalInk = grey(0x2F3236)
    /// `.med:before{border:1.5px solid rgba(60,64,70,.45)}` inner ring.
    static let medalRing = grey(0x3C4046, 0.45)
    /// `.med.out{border:1.5px solid #3a3a3a;color:#4a4a4a}` open stamp.
    static let medalOutline = grey(0x3A3A3A)
    static let medalOutlineInk = grey(0x4A4A4A)
    static let medalOutlineRing = grey(0x2C2C2C)

    // MARK: metrics (pt; the design phone is drawn in points)

    /// `.tk` 238 × 86, 12 corners; `.tk .st` 92 wide; notch 12 at x 86; tear inset 9.
    static let ticketWidth: CGFloat = 238
    static let ticketHeight: CGFloat = 86
    static let ticketRadius: CGFloat = 12
    static let stubWidth: CGFloat = 92
    static let notchSize: CGFloat = 12
    static let tearInset: CGFloat = 9
    static let ticketGap: CGFloat = 10
    /// `.dots i` 5 × 5, on 14 wide, gap 5, 10 above.
    static let dot: CGFloat = 5
    static let dotOn: CGFloat = 14
    /// `.u1-dots{padding:0 19.5px}`.
    static let dotsSide: CGFloat = 19.5
    /// `.rh .av` 32.
    static let avatar: CGFloat = 32
    /// `.ec` 228 × 132, 14 corners.
    static let cardWidth: CGFloat = 228
    static let cardHeight: CGFloat = 132
    /// `.xcxr .xcx-h{gap:10px}`.
    static let cardGap: CGFloat = 10
    /// `.xcxr .xcx-ac` border-radius (xcx-roam-root.js): the band card's clip and tap shape.
    static let cardRadius: CGFloat = 14
    /// `.let`, `.sea` 16 corners.
    static let panelRadius: CGFloat = 16
    /// `.sea .med` 38, overlap −5, 2.5 ring in the panel colour.
    static let medal: CGFloat = 38
    static let medalOverlap: CGFloat = -5
    /// A 44 pt target on an 18 pt line of text (`margin:-13px 0`): what follows the tabs starts under the line.
    static let tabOverhang: CGFloat = 13
    /// The passport tiles at the accessibility sizes (`.u1-tl3`: three across the width otherwise).
    static let tile: CGFloat = 122
    /// `.let .h svg` 30.
    static let letterBadge: CGFloat = 30
    /// `.pct b` 52, `.pct i` 22.
    static let percent: CGFloat = 52
    static let percentSign: CGFloat = 22
    /// `.me` 16 dot with a 16 pt halo, 372 from the top of the screen in A1.
    static let meDot: CGFloat = 16
    static let meTop: CGFloat = 372
}
