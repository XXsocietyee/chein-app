import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 迷雾 Mist v2 tokens (owner-approved prototype 2026-12-05, `mist.js` `CATC` / `KIND` / `SIGN_C` / `GOLD`, `mist.css`).
/// Colours and times live here because pages may not carry raw hex or literal durations (design and motion lint).
enum CYMist {
    // MARK: Colours

    /// `CATC` by place category code (`MistFind.category`).
    static func placeColor(_ category: String?) -> CYRGB {
        switch category {
        case "food": return CYRGB(hex: 0xFF9F0A)
        case "cafe": return CYRGB(hex: 0xAC8E68)
        case "bakery": return CYRGB(hex: 0xFF8FA3)
        case "bar": return CYRGB(hex: 0xBF5AF2)
        case "books": return CYRGB(hex: 0x0A84FF)
        case "shop": return CYRGB(hex: 0x64D2FF)
        case "landmark": return CYRGB(hex: 0x5E5CE6)
        case "park": return CYRGB(hex: 0x30D158)
        case "lane": return CYRGB(hex: 0xFF453A)
        default: return CYRGB(hex: 0x8E8E93)
        }
    }
    /// `SIGN_C`: street signs and completed streets.
    static let sign = CYRGB(hex: 0x5E5CE6)
    /// 信: letters from the fog.
    static let letter = CYRGB(hex: 0xBF5AF2)
    /// `GOLD`: combo and the pocket bump.
    static let gold = CYRGB(hex: 0xFFD60A)
    /// The riddle stamp and sticker rims (`#F5F5F7`).
    static let paper = CYRGB(hex: 0xF5F5F7)
    /// The walker's own colour (`#0A84FF`).
    static let me = CYRGB(hex: 0x0A84FF)
    /// Fog (`#07070A` cloud base at `FOG_ALPHA` 0.8) and its two drifting cloud tints.
    static let fog = CYRGB(hex: 0x07070A)
    static let fogOpacity = 0.8
    static let cloudLight = CYRGB(hex: 0x3A3C4A)
    static let cloudDark = CYRGB(hex: 0x1E202A)
    /// Paper and 2077 tints over the base map (`FreeMapKind`), multiply blend.
    static let paperTint = CYRGB(hex: 0xE6DCC4)
    static let cyberTint = CYRGB(hex: 0x24E0E8)

    static func color(of find: MistFind) -> CYRGB {
        switch find.type {
        case .place: return placeColor(find.category)
        case .letter: return letter
        case .sign: return sign
        case .object: return CYRGB(hex: find.kind?.hex ?? 0x8E8E93)
        }
    }
    /// `ink`: black on light colours (luma above 0.62), white otherwise.
    static func ink(on color: CYRGB) -> Color {
        (0.299 * color.r + 0.587 * color.g + 0.114 * color.b) > 0.62 ? .black : .white
    }

    // MARK: Times (seconds, from mist.js)

    enum Time {
        /// `say` default and the coach / signal holds.
        static let prompt = 4.2
        static let promptLong = 5.0
        static let promptCoachDone = 5.5
        static let promptSignal = 6.5
        /// `slam` hold before it leaves.
        static let stamp = 1.7
        /// `sweep` along a finished street.
        static let sweep = 1.7
        /// `flood` inward fill of a closed loop, then the fog cut lands at 0.42 s.
        static let flood = 1.5
        static let floodCut = 0.42
        /// Camera pull-back hold after a loop.
        static let loopCamera = 2.6
        /// First uncovered find pings at 0.7 s, then every 0.17 s.
        static let uncoverFirst = 0.7
        static let uncoverStep = 0.17
        static let uncoverPop = 0.52
        /// Pickup ring.
        static let ring = 0.6
        /// Floating loop label.
        static let label = 1.5
        /// Fog drift (`t / 90`, `t / 160`: milliseconds per point) and the light breath (`t / 560`, milliseconds per radian).
        static let driftX = 90.0
        static let driftY = 160.0
        static let breath = 560.0
        /// A picked find pops up, then travels into the pocket counter.
        static let flightPop = 0.26
        static let flightTravel = 0.5
        /// Count-ups on the passport and the settlement.
        static let homeCount = 1.1
        static let settleRoute = 2.4
        static let settleRouteDelay = 0.25
        static let settleStreets = 0.9
        static let settleCity = 1.6
        static let settleLoops = 0.9
        static let settleStreetsDelay = 0.5
        static let settleCityDelay = 0.9
        static let settleLoopsDelay = 0.7
        static let settleFindsDelay = 0.9
        static let settleFindStep = 0.11
    }
}

/// The prototype's round sticker (`stickerSVG`): a paper rim, the colour disc, the kind's line glyph in ink.
/// The glyphs are the prototype's own line drawings, shipped as vector template assets (`Assets.xcassets/Mist`).
struct CYMistSticker: View {
    let glyph: String
    let color: CYRGB
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Circle().fill(CYMist.paper.swiftUIColor)
            Circle().fill(color.swiftUIColor).padding(size * 2.5 / 48)
            Image(glyph)
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .foregroundStyle(CYMist.ink(on: color))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension MistFind {
    /// Asset name of the line glyph (`GLY`).
    var glyphAsset: String {
        switch type {
        case .place: return "mist_glyph_shop"
        case .letter: return "mist_glyph_letter"
        case .sign: return "mist_glyph_sign"
        case .object:
            switch kind {
            case .cat?: return "mist_glyph_cat"
            case .doorplate?: return "mist_glyph_doorplate"
            case .leaf?: return "mist_glyph_leaf"
            case .manhole?: return "mist_glyph_manhole"
            case .mailbox?: return "mist_glyph_mailbox"
            case .window?: return "mist_glyph_window"
            case .bike?: return "mist_glyph_bike"
            case nil: return "mist_glyph_shop"
            }
        }
    }
}

extension AnyTransition {
    /// The stamp lands: it springs down from a little larger with one bounce (`celebrate`) and leaves with a plain fade
    /// on `exit` (exits never overshoot). Fade only under Reduce Motion.
    static func cyMistStamp(reduceMotion: Bool) -> AnyTransition {
        let fadeOut = AnyTransition.opacity.animation(CYMotion.Token.exit.resolved(reduceMotion: reduceMotion))
        if reduceMotion {
            return .asymmetric(insertion: AnyTransition.opacity.animation(CYMotion.Token.celebrate.resolved(reduceMotion: true)), removal: fadeOut)
        }
        let slam = AnyTransition.scale(scale: 1.3).combined(with: .opacity)
        return .asymmetric(insertion: slam.animation(CYMotion.celebrate), removal: fadeOut)
    }
}
