import SwiftUI

/// The chance / choice kits' own prop colours (G8-kits chance group). Outside a theme look the coin, dice and card
/// fields are the player's black page (`CYDS.Tone.bg`, ink `CYDS.Tone.text`), as the approved HTML draws every task
/// (games lead 12-25); the props (silver coin, off-white dice, light cards) keep their own colours. Where the MP reads
/// `var(--pk-embed-*, fallback)` / `var(--lk-*, fallback)`, the in-theme value comes from the topic look
/// (`CYThemeLook`), exactly as the look override sets those variables.
enum CYChanceKitPalette {
    // MARK: coinflip (playkit-coinflip/index.wxss `.cf`, `.cf__face`)

    /// `.cf` background: the look background, else the player's page (inline: transparent card).
    static func coinField(_ look: CYThemeLook?) -> Color { look?.colors.bg.swiftUIColor ?? CYDS.Tone.bg }
    /// `.cf` colour: the look ink, else the page text.
    static func coinInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYDS.Tone.text }
    /// `.cf__face` knurled silver: `conic-gradient(from 208deg …)` stops, in degrees.
    static let coinConic: [(Color, Double)] = [
        (CYRGB(hex: 0xB4BAC3).swiftUIColor, 0), (CYRGB(hex: 0xEEF1F4).swiftUIColor, 34), (CYRGB(hex: 0x949BA6).swiftUIColor, 76),
        (CYRGB(hex: 0xDADEE4).swiftUIColor, 124), (CYRGB(hex: 0x8B929D).swiftUIColor, 166), (CYRGB(hex: 0xE6E9EE).swiftUIColor, 210),
        (CYRGB(hex: 0x8F96A1).swiftUIColor, 258), (CYRGB(hex: 0xDFE3E8).swiftUIColor, 306), (CYRGB(hex: 0xB4BAC3).swiftUIColor, 360)
    ]
    static let coinConicStart: Double = 208
    /// Inset rim shadow `rgba(18,22,28,.42)`.
    static let coinRimShade = CYRGB(hex: 0x12161C, alpha: 0.42).swiftUIColor
    /// faces.js relief: body `rgba(146,153,163,.9)`, shade `rgba(38,43,50,.62)`, light `rgba(255,255,255,.52)`.
    static let coinRelief = CYRGB(hex: 0x9299A3, alpha: 0.9).swiftUIColor
    static let coinReliefShade = CYRGB(hex: 0x262B32, alpha: 0.62).swiftUIColor
    static let coinReliefLight = CYRGB(hex: 0xFFFFFF, alpha: 0.52).swiftUIColor

    // MARK: diceroll (playkit-diceroll/index.wxss `.dz`, `.dzi`)

    /// `.dz` / `.dzi` field: the look background (`--pk-embed-bg`), else the player's page (no lit floor).
    static func diceField(_ look: CYThemeLook?) -> Color { look?.colors.bg.swiftUIColor ?? CYDS.Tone.bg }
    /// `.dz` colour: the look ink (`--pk-embed-ink`), else the page text.
    static func diceInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYDS.Tone.text }
    /// `.dz__die` `#f8f6f3` (same in every theme: the die is a prop).
    static let diceBody = CYRGB(hex: 0xF8F6F3).swiftUIColor
    /// `.dz__pip` `#2a2540`.
    static let dicePip = CYRGB(hex: 0x2A2540).swiftUIColor
    /// `.dz__die` box-shadow `rgba(42,37,64,.14)` and inset ring `.08` (the shadow on the floor only shows in a look).
    static let diceShadow = CYRGB(hex: 0x2A2540, alpha: 0.14).swiftUIColor
    static let diceRing = CYRGB(hex: 0x2A2540, alpha: 0.08).swiftUIColor

    // MARK: random (playkit-random/index.js `THEMES`, index.wxss `.dk`)

    /// The field behind the deck. In a theme look the MP `THEMES` rotate by card position: look background, card, pop.
    /// Outside a look there is no coloured field: the player's page, and the light cards carry the picture
    /// (games lead 12-25).
    static func deckTheme(_ index: Int, look: CYThemeLook?) -> Color {
        guard let colors = look?.colors else { return CYDS.Tone.bg }
        switch ((index % 3) + 3) % 3 {
        case 1: return colors.card.swiftUIColor
        case 2: return colors.pop.swiftUIColor
        default: return colors.bg.swiftUIColor
        }
    }
    /// `.dk` colour (deck name, 换一张 / 就这张): the look ink, else the page text.
    static func deckInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYDS.Tone.text }
    /// `.dk__card` `var(--lk-card, #e6e3e4)` / `var(--lk-ink, #111114)`.
    static func cardFace(_ look: CYThemeLook?) -> Color { look?.colors.card.swiftUIColor ?? CYRGB(hex: 0xE6E3E4).swiftUIColor }
    static func cardInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYRGB(hex: 0x111114).swiftUIColor }
    /// `.dk__tag` / `.dk__pill`: `var(--lk-dim, #3c4043)` on `var(--lk-ctl, #e0dede)`; `.dk__dbody` / `.dk__dback` dim too.
    static func cardDim(_ look: CYThemeLook?) -> Color { look?.colors.dim.swiftUIColor ?? CYRGB(hex: 0x3C4043).swiftUIColor }
    static func cardTag(_ look: CYThemeLook?) -> Color { look?.colors.ctl.swiftUIColor ?? CYRGB(hex: 0xE0DEDE).swiftUIColor }
    /// `.dk__detail` `var(--lk-card, #f1f0f0)` / `var(--lk-ink, #1f1f1f)`.
    static func detailFace(_ look: CYThemeLook?) -> Color { look?.colors.card.swiftUIColor ?? CYRGB(hex: 0xF1F0F0).swiftUIColor }
    static func detailInk(_ look: CYThemeLook?) -> Color { look?.colors.ink.swiftUIColor ?? CYRGB(hex: 0x1F1F1F).swiftUIColor }
    /// `.dk__card` box-shadow `rgba(0,0,0,.3)`.
    static let cardShadow = CYRGB(hex: 0x000000, alpha: 0.3).swiftUIColor

    // MARK: dailysign (playkit-dailysign/index.wxss, utils/dailysign-poster.js `DAILY_SIGN_CARD`)
    // 「纸的世界」: deliberately the same in every theme.

    static let slipPaper = CYRGB(hex: 0xFFFFFF).swiftUIColor
    static let slipInk = CYRGB(hex: 0x17191C).swiftUIColor
    static let slipInk2 = CYRGB(hex: 0x5B6169).swiftUIColor
    static let slipFaint = CYRGB(hex: 0x8A9099).swiftUIColor
    static let slipRule = CYRGB(hex: 0xD7DAE0).swiftUIColor
    static let slipPoem = CYRGB(hex: 0xF5F6F8).swiftUIColor
    /// `.ds__lock` / cy-scratch `cover-color` `#C9CDD3` and its label `#6E747D`.
    static let slipCover = CYRGB(hex: 0xC9CDD3).swiftUIColor
    static let slipCoverInk = CYRGB(hex: 0x6E747D).swiftUIColor

    // MARK: blindtaste (playkit-blindtaste/index.wxss `.bt__tea`)

    /// `.bt__tea` `linear-gradient(#c8a25e, #8a6326)` at opacity .9.
    static let teaTop = CYRGB(hex: 0xC8A25E, alpha: 0.9).swiftUIColor
    static let teaBottom = CYRGB(hex: 0x8A6326, alpha: 0.9).swiftUIColor
}
