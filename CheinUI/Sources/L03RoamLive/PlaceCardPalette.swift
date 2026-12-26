import SwiftUI

/// Place card (design/ui1-1222 phone A3, `.pls` / `.pbs` / `.pfs` / `.pm` / `.prw`) colours and sizes.
/// The phone is neutral black / white / grey (iOS dark system greys); CheinDesign's player palette is warm, so the
/// values live here, privately, until U10 adopts them. For U10: `CheinPalette.neutralSheet` (#161618),
/// `neutralFill` (#2C2C2E), `neutralRow` (#232326), `neutralRowLine` (#323236), `neutralGrabber` (#48484A),
/// `neutralLabel` (#98989D).
enum PlaceCardInk {
    private static func grey(_ v: Double, _ a: Double = 1) -> Color { Color(white: v / 255, opacity: a) }
    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    /// `.pls` sheet ground #161618.
    static let sheet = rgb(22, 22, 24)
    /// `.pbs div` and `.plh .x` #2C2C2E; also the facts dividers.
    static let fill = rgb(44, 44, 46)
    /// `.prw` rows card #232326 and its separators #323236.
    static let row = rgb(35, 35, 38)
    static let rowLine = rgb(50, 50, 54)
    /// `.plh .t small`, `.pfs small`, `.prw em` #98989D.
    static let label = rgb(152, 152, 157)
    /// `.plc-fcs span` (12 人来过) #D1D1D6.
    static let people = rgb(209, 209, 214)
    /// `.pm` map well while tiles load #0C0C0C.
    static let mapWell = grey(12)
    /// `.pbs div.on` (路线): white with black text; everything else white text.
    static let ink = Color.white
    static let onPrimary = Color.black
    /// `.me` halo rgba(255,255,255,.12).
    static let halo = grey(255, 0.12)
}

/// Sizes from the phone (pt).
enum PlaceCardMetric {
    static let side: CGFloat = 16
    static let buttonGap: CGFloat = 8
    static let buttonTop: CGFloat = 16
    static let buttonHeight: CGFloat = 54
    static let buttonRadius: CGFloat = 14
    static let factsTop: CGFloat = 14
    static let factsSide: CGFloat = 8
    static let mapTop: CGFloat = 14
    static let mapHeight: CGFloat = 244
    static let mapRadius: CGFloat = 18
    static let rowsTop: CGFloat = 12
    static let rowsRadius: CGFloat = 14
    static let rowPadH: CGFloat = 14
    static let rowPadV: CGFloat = 11
    /// Photo pin: 44 pt disc × 1.75 × .52 on the phone ≈ 40 pt, 3 pt white ring, 6 × 9 pt tail.
    static let pin: CGFloat = 40
    static let pinRing: CGFloat = 3
    static let pinTailWidth: CGFloat = 12
    static let pinTailHeight: CGFloat = 8
    /// The whole pin, disc and tail (the tail overlaps the disc by 1 pt); its tip is the place.
    static let pinHeight: CGFloat = pin + pinTailHeight - 1
    /// Walking line: 9 pt × .52, dotted 1 / 18 × .52.
    static let lineWidth: CGFloat = 4.7
    static let lineDash: [CGFloat] = [0.5, 9.4]
    /// Opening detent: the sheet top sits at 132 / 716 of the phone.
    static let detent: CGFloat = 0.82
}
