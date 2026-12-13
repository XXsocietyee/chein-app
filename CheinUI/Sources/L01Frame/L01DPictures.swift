import CheinAssets
import CheinDesign
import SwiftUI

/// Fork-D picture paths (impact / safety / widgets), relative to `assets/`.
extension L01Pictures {
    /// impact.js `SHOPS[].img`, in order (河畔咖啡 · 步高里书店 · 永嘉路照相馆 · 一只猫咖啡).
    static let dShops = ["home-search/shop.jpg", "gameplay/cover-9913601.jpg", "gameplay/cover-9914301.jpg", "home-search/merchant_coop_banner.jpg"]
    static func dShop(_ index: Int) -> String { dShops[((index % dShops.count) + dShops.count) % dShops.count] }
    /// impact.js `SHOPS[].on.params`: 河畔咖啡 → poi-detail p1, the others → play-merchant by index.
    static func dShopParams(_ shopID: String) -> [String: String] {
        switch shopID {
        case "s1": return ["id": "p1"]
        case "s2": return ["id": "3"]
        case "s3": return ["id": "4"]
        case "s4": return ["id": "0"]
        default: return [:]
        }
    }
    /// impact-month backdrop (`bg: 'assets/fe-night.jpg'`).
    static let dMonthBackdrop = "fe-night.jpg"
    /// `.imp-faces` walkers on the 一起走过 row.
    static let dWalkers = ["member/memoji-1.webp", "member/memoji-2.webp", "member/memoji-3.webp"]
    /// safety.js `CONTACTS[].a`, by contact id.
    static func dContact(_ id: String) -> String? {
        switch id {
        case "you": return "member/memoji-2.webp"
        case "lin": return "member/memoji-1.webp"
        case "host": return "member/memoji-3.webp"
        default: return nil
        }
    }
    /// widgets-gallery pictures.
    static let dClubHero = "club_apply_hero.jpg"
    static let dFogWall = "roam-journey/home-hero-fog.jpg"
    static let dLockWall = "fe-night.jpg"
    static let dWho = ["roam-journey/memoji-1.png", "roam-journey/memoji-2.png", "roam-journey/memoji-3.png"]
}

/// `.amb > i.img`: a page's `bg` picture, blurred (46 px, saturate 1.35, brightness .72, 90 %) behind the top of the page,
/// fading to the ground colour (15 % → 45 % at 38 % → solid at 78 %).
struct L01DAmbient: View {
    let path: String
    var height: CGFloat = 874

    var body: some View {
        ZStack {
            CheinColor.ground
            CheinPicture(path)
                .padding(-80)
                .blur(radius: 46)
                .saturation(1.35)
                .brightness(-0.12)
                .opacity(0.9)
            LinearGradient(
                stops: [
                    .init(color: CheinColor.ground.opacity(0.15), location: 0),
                    .init(color: CheinColor.ground.opacity(0.45), location: 0.38),
                    .init(color: CheinColor.ground, location: 0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipped()
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// `.imp-faces`: overlapping 28 pt round faces with a 2 pt #222 ring.
struct L01DFaces: View {
    let paths: [String]
    var size: CGFloat = 28

    var body: some View {
        HStack(spacing: -8) {
            ForEach(Array(paths.enumerated()), id: \.offset) { _, path in
                CheinPicture(path)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(CheinColor.surface, lineWidth: 2))
            }
        }
        .accessibilityHidden(true)
    }
}

/// An aspect-fill picture whose crop follows CSS `background-position` (`focus`) instead of the centre.
struct L01DFocusPicture: View {
    let path: String
    var focus: UnitPoint = .center

    var body: some View {
        GeometryReader { geo in
            CheinPicture(path)
                .frame(width: geo.size.width, height: geo.size.height)
                .scaleEffect(1.25, anchor: focus)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .accessibilityHidden(true)
    }
}
