import CheinDesign
import SwiftUI
import Testing

/// Every text colour of both palettes reads at 4.5:1 or better on every surface text sits on.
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
     Ink(name: "raised", color: p.raised), Ink(name: "fieldError", color: p.fieldError),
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
}

/// Disabled text is exempt from the minimum (WCAG 1.4.3); it is only listed here.
@Test func disabledTextStaysAsItWas() {
    #expect(contrast(CheinPalette.player.disabledText, CheinPalette.player.disabledFill) < 4.5)
    #expect(contrast(CheinPalette.merchant.disabledText, CheinPalette.merchant.disabledFill) < 4.5)
}
