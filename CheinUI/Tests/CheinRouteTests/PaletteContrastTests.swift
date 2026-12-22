import CheinDesign
import SwiftUI
import Testing

/// Every text colour of both palettes reads at 4.5:1 or better on every surface text sits on, and (U10 neutral palette)
/// every role except `destructive` and `fieldError` is a grey.
/// `Tests/ContractChecks/test_chein_palette_contrast.py` checks the same numbers on Linux.
private struct Ink {
    let name: String
    let color: Color
}

private func resolve(_ color: Color) -> Color.Resolved { color.resolve(in: EnvironmentValues()) }

private func luminance(_ color: Color) -> Double {
    let c = resolve(color)
    return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
}

private func contrast(_ a: Color, _ b: Color) -> Double {
    let pair = [luminance(a), luminance(b)].sorted()
    return (pair[1] + 0.05) / (pair[0] + 0.05)
}

private func inks(_ p: CheinPalette) -> [Ink] {
    [Ink(name: "textPrimary", color: p.textPrimary), Ink(name: "textSecondary", color: p.textSecondary),
     Ink(name: "textTertiary", color: p.textTertiary), Ink(name: "placeholder", color: p.placeholder),
     Ink(name: "accent", color: p.accent), Ink(name: "destructive", color: p.destructive),
     Ink(name: "success", color: p.success), Ink(name: "warning", color: p.warning)]
}

private func surfaces(_ p: CheinPalette) -> [Ink] {
    [Ink(name: "ground", color: p.ground), Ink(name: "surface", color: p.surface), Ink(name: "sheet", color: p.sheet),
     Ink(name: "raised", color: p.raised), Ink(name: "strong", color: p.strong), Ink(name: "fieldError", color: p.fieldError),
     Ink(name: "fieldFocus", color: p.fieldFocus)]
}

@Test(arguments: [CheinPalette.player, CheinPalette.merchant])
func everyTextColourReadsOnEverySurface(_ palette: CheinPalette) {
    for ink in inks(palette) {
        for surface in surfaces(palette) {
            let ratio = contrast(ink.color, surface.color)
            #expect(ratio >= 4.5, "\(palette.side.rawValue) \(ink.name) on \(surface.name): \(ratio)")
        }
    }
    #expect(contrast(palette.primaryText, palette.primaryFill) >= 4.5)
    #expect(contrast(palette.textPrimary, palette.secondaryButton) >= 4.5)
    // `accent` and `success` are white on dark / black on light: what sits on them is `primaryText`.
    #expect(contrast(palette.primaryText, palette.accent) >= 4.5, "\(palette.side.rawValue) primaryText on accent")
    #expect(contrast(palette.primaryText, palette.success) >= 4.5, "\(palette.side.rawValue) primaryText on success")
}

private func roles(_ p: CheinPalette) -> [Ink] {
    [Ink(name: "ground", color: p.ground), Ink(name: "surface", color: p.surface), Ink(name: "sheet", color: p.sheet),
     Ink(name: "raised", color: p.raised), Ink(name: "strong", color: p.strong),
     Ink(name: "textPrimary", color: p.textPrimary), Ink(name: "textSecondary", color: p.textSecondary),
     Ink(name: "textTertiary", color: p.textTertiary), Ink(name: "placeholder", color: p.placeholder),
     Ink(name: "separator", color: p.separator), Ink(name: "accent", color: p.accent),
     Ink(name: "success", color: p.success), Ink(name: "warning", color: p.warning),
     Ink(name: "primaryFill", color: p.primaryFill), Ink(name: "primaryText", color: p.primaryText),
     Ink(name: "secondaryButton", color: p.secondaryButton), Ink(name: "disabledFill", color: p.disabledFill),
     Ink(name: "disabledText", color: p.disabledText), Ink(name: "systemFill", color: p.systemFill),
     Ink(name: "systemFillStrong", color: p.systemFillStrong), Ink(name: "glass", color: p.glass),
     Ink(name: "seal", color: p.seal), Ink(name: "fieldFocus", color: p.fieldFocus), Ink(name: "switchOn", color: p.switchOn)]
}

/// Black, white and grey only: max(r, g, b) − min(r, g, b) ≤ 8 of 255 (F2F2F7 and 787880 are the system greys).
/// Red stays only in `destructive` and `fieldError`.
@Test(arguments: [CheinPalette.player, CheinPalette.merchant])
func everyRoleButRedIsNeutral(_ palette: CheinPalette) {
    for role in roles(palette) {
        let c = resolve(role.color)
        let channels = [Double(c.red), Double(c.green), Double(c.blue)]
        let spread = (channels.max() ?? 0) - (channels.min() ?? 0)
        #expect(spread <= 8.0 / 255 + 0.0001, "\(palette.side.rawValue) \(role.name) spread \(spread * 255)")
    }
    let red = resolve(palette.destructive)
    #expect(Double(red.red) - max(Double(red.green), Double(red.blue)) > 16.0 / 255)
}

/// The switch track stays visible under the white knob (3:1 for a shape).
@Test func switchTrackShowsTheKnob() {
    #expect(contrast(.white, CheinPalette.player.switchOn) >= 3)
    #expect(contrast(.white, CheinPalette.merchant.switchOn) >= 3)
}

/// Disabled text is exempt from the minimum (WCAG 1.4.3); it is only listed here.
@Test func disabledTextStaysAsItWas() {
    #expect(contrast(CheinPalette.player.disabledText, CheinPalette.player.disabledFill) < 4.5)
    #expect(contrast(CheinPalette.merchant.disabledText, CheinPalette.merchant.disabledFill) < 4.5)
}
