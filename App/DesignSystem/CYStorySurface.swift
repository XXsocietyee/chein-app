import SwiftUI
import UIKit

/// G10-looks: what a route look paints on the story surface (the reader's page, paragraphs and cards).
/// MP: `.play.look--<style>` + `.chfull.atmosphere--<palette>` (pages/play/look-tokens.wxss `--lk-*`, index.wxss
/// `.chfull__para`, `.cy-story-hand`, `.cy-story-note`, `.story-font--*`). Nil when the route has no look.
struct CYStorySurface: Equatable {
    var bg: CYRGB
    var ink: CYRGB
    var mute: CYRGB
    var accent: CYRGB
    var card: CYRGB
    var control: CYRGB
    var scheme: ColorScheme
    /// The route's story face (`look.storyFont`); a 「[手写]」 paragraph ignores it.
    var face: CYStoryFont.Face

    init?(look: CYThemeLook?) {
        guard let look else { return nil }
        let colors = look.colors
        bg = colors.bg
        ink = colors.ink
        mute = colors.mute
        accent = colors.a
        card = colors.card
        control = colors.ctl
        scheme = look.colorScheme
        face = CYStoryFont.face(storyFont: look.storyFont, hand: false)
    }

    /// MP index.wxml:259: `.cy-story-note` (always the hand face) for a 「[手写]」 paragraph, else `.cy-story-hand`
    /// restyled by `.story-font--<font>`.
    func face(hand: Bool) -> CYStoryFont.Face { hand ? .hand : face }
}

/// MP index.wxss:445, 1685-1689 (rpx / 2): the story column's rhythm.
enum CYStoryMetrics {
    /// `.chfull__para` 34rpx.
    static let bodySize: CGFloat = 17
    /// `.chfull__para` line-height 1.95.
    static let lineHeightMultiple: CGFloat = 1.95
    /// Extra leading over the system body line (17 pt body is about 20.3 pt tall): 17 × 1.95 − 20.3.
    static let lineSpacing: CGFloat = 13
    /// `.chfull .st-line` margin-bottom `--cy-space-5` (48rpx).
    static let paragraphGap: CGFloat = 24
    /// `.chfull__para:not(.chfull__para--wide)` margins `--cy-space-8` / `--cy-space-6` (96rpx / 64rpx).
    static let textLeading: CGFloat = 48
    static let textTrailing: CGFloat = 32
    /// `.chfull__para--wide` 40rpx each side.
    static let wideSide: CGFloat = 20

    /// What a text paragraph adds to the page inset to reach the MP margins.
    static func textInsets(page: CGFloat) -> (leading: CGFloat, trailing: CGFloat) {
        (max(0, textLeading - page), max(0, textTrailing - page))
    }
}

/// One story paragraph: the route's story face, MP size and line height, the look ink. Flowing text, no box.
struct CYStoryParagraphStyle: ViewModifier {
    var hand = false
    var storyFont: String? = nil
    @Environment(\.cyThemeLook) private var look
    @ScaledMetric(relativeTo: .body) private var lead: CGFloat = CYStoryMetrics.lineSpacing

    func body(content: Content) -> some View {
        let face = CYStoryFont.face(storyFont: storyFont, hand: hand)
        let shade = CYStoryShade.color(look)
        content
            .font(CYStoryFont.font(face))
            .lineSpacing(lead)
            .foregroundStyle(CYStoryInk.ink(look))
            .shadow(color: shade, radius: 1, x: 0, y: 1)
    }
}

enum CYStoryInk {
    static func ink(_ look: CYThemeLook?) -> AnyShapeStyle {
        guard let look else { return AnyShapeStyle(.primary) }
        return AnyShapeStyle(look.colors.ink.swiftUIColor)
    }
    static func mute(_ look: CYThemeLook?) -> AnyShapeStyle {
        guard let look else { return AnyShapeStyle(.secondary) }
        return AnyShapeStyle(look.colors.mute.swiftUIColor)
    }
    /// MP `.lk-line` / `.chfull__divider`: the ink at 20 %.
    static func line(_ look: CYThemeLook?) -> AnyShapeStyle {
        guard let look else { return AnyShapeStyle(Color(uiColor: .separator)) }
        return AnyShapeStyle(look.colors.ink.swiftUIColor.opacity(0.2))
    }
    static func card(_ look: CYThemeLook?) -> AnyShapeStyle {
        guard let look else { return AnyShapeStyle(Color(uiColor: .secondarySystemFill)) }
        return AnyShapeStyle(look.colors.card.swiftUIColor)
    }
}

/// MP look-tokens.wxss `.look--survival .lk-story`: survival story text sits on a soft shade so it holds over weather.
enum CYStoryShade {
    static func applies(_ look: CYThemeLook?) -> Bool { look?.style == .survival }
    static func color(_ look: CYThemeLook?) -> Color {
        guard let look, applies(look) else { return .clear }
        return look.colorScheme == .dark ? Color.black.opacity(0.7) : Color.white.opacity(0.7)
    }
}

private struct CYStoryMuteModifier: ViewModifier {
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View { content.foregroundStyle(CYStoryInk.mute(look)) }
}

/// A story card (念头, legacy inner voice): the look's card face inside a look, the domain card outside one.
private struct CYStoryCardModifier: ViewModifier {
    @Environment(\.cyThemeLook) private var look
    func body(content: Content) -> some View {
        if look != nil {
            content.cyLookCard(padding: CYSpacing.lg)
        } else {
            content.cyDomainCard(radius: CYRadius.md, padding: CYSpacing.lg)
        }
    }
}

extension View {
    func cyStoryParagraph(hand: Bool = false, storyFont: String? = nil) -> some View {
        modifier(CYStoryParagraphStyle(hand: hand, storyFont: storyFont))
    }
    /// Secondary story copy: `--lk-mute` inside a look, the system secondary outside one.
    func cyStoryMute() -> some View { modifier(CYStoryMuteModifier()) }
    func cyStoryCard() -> some View { modifier(CYStoryCardModifier()) }
}

/// MP `.chfull__divider`: a centred hairline, 40 % of the column, 12 pt above and below.
struct CYStoryDivider: View {
    @Environment(\.cyThemeLook) private var look
    var body: some View {
        Rectangle()
            .fill(CYStoryInk.line(look))
            .frame(height: 1)
            .frame(maxWidth: .infinity)
            .scaleEffect(x: 0.4, y: 1)
            .padding(.vertical, 12)
            .accessibilityHidden(true)
    }
}

/// The reader's navigation bar inside a look: the look ground under the bar (MP `.chfull__cap` is the atmosphere
/// colour) and the bar's own light / dark scheme, so a white or paper-yellow palette keeps a readable title.
struct CYStoryLookBar: ViewModifier {
    let look: CYThemeLook?
    func body(content: Content) -> some View {
        if let look {
            content
                .toolbarBackground(look.colors.bg.swiftUIColor, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarColorScheme(look.colorScheme, for: .navigationBar)
        } else {
            content
        }
    }
}
