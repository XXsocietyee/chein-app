"""Contrast of every text colour on every surface of the two CheinDesign palettes (WCAG 2 AA body text, 4.5:1).

Reads the values from CheinTokens.swift, so it runs without Xcode. Print the full table with
  python3 Tests/ContractChecks/test_chein_palette_contrast.py --table
"""
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOKENS = ROOT / "CheinUI/Sources/CheinDesign/CheinTokens.swift"
MINIMUM = 4.5

TEXT = ("textPrimary", "textSecondary", "textTertiary", "placeholder", "accent", "destructive", "success", "warning")
# `fieldFocus` is computed in Swift: raised on the player side, white on the merchant side.
SURFACES = ("ground", "surface", "sheet", "raised", "fieldError", "fieldFocus")
# WCAG exempts disabled controls: `disabledText` is in the table, not in the checks.

# `strong` is the pressed state of a raised element and the focused field inside a sheet. These pairs are below 4.5:1
# there; a pair that is not on this list may not join it.
KNOWN_LOW_ON_STRONG = {
    ("player", "textTertiary"), ("player", "placeholder"),
    ("merchant", "textSecondary"), ("merchant", "textTertiary"), ("merchant", "placeholder"), ("merchant", "success"),
}


def palettes():
    source = TOKENS.read_text(encoding="utf-8")
    found = {}
    for side in ("player", "merchant"):
        block = re.search(r"static let %s = CheinPalette\((.*?)\n    \)" % side, source, re.S).group(1)
        # Opaque values only; translucent ones (`rgb(0x…, 0.24)`) are not text or surfaces on their own.
        found[side] = {name: int(value, 16) for name, value in re.findall(r"(\w+): rgb\(0x([0-9A-Fa-f]{6})\)", block)}
    focus = re.search(r"var fieldFocus: Color \{ side == \.player \? raised : Self\.rgb\(0x([0-9A-Fa-f]{6})\) \}", source)
    found["player"]["fieldFocus"] = found["player"]["raised"]
    found["merchant"]["fieldFocus"] = int(focus.group(1), 16)
    return found


def channels(value):
    return [((value >> shift) & 0xFF) / 255 for shift in (16, 8, 0)]


def tint(ink, alpha, base):
    return [a * alpha + b * (1 - alpha) for a, b in zip(ink, base)]


def luminance(rgb):
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(first, second):
    light, dark = sorted((luminance(first), luminance(second)), reverse=True)
    return (light + 0.05) / (dark + 0.05)


class CheinPaletteContrastTests(unittest.TestCase):
    def setUp(self):
        self.palettes = palettes()

    def ratio(self, side, ink, surface):
        palette = self.palettes[side]
        return contrast(channels(palette[ink]), channels(palette[surface]))

    def test_formula(self):
        self.assertAlmostEqual(contrast(channels(0x000000), channels(0xFFFFFF)), 21, places=6)
        self.assertAlmostEqual(contrast(channels(0x767676), channels(0xFFFFFF)), 4.54, places=2)

    def test_every_text_colour_reads_on_every_surface(self):
        for side in self.palettes:
            for ink in TEXT:
                for surface in SURFACES:
                    with self.subTest(side=side, text=ink, surface=surface):
                        self.assertGreaterEqual(self.ratio(side, ink, surface), MINIMUM)
            self.assertGreaterEqual(self.ratio(side, "primaryText", "primaryFill"), MINIMUM)

    def test_no_new_low_contrast_on_the_pressed_surface(self):
        low = {(side, ink) for side in self.palettes for ink in TEXT if self.ratio(side, ink, "strong") < MINIMUM}
        self.assertEqual(low - KNOWN_LOW_ON_STRONG, set())

    def test_merchant_warning_chip_reads_on_its_own_tint(self):
        # L21Chip: warning text on a 16 % warning capsule, on the page and on cards.
        palette = self.palettes["merchant"]
        ink = channels(palette["warning"])
        for base in ("ground", "surface"):
            with self.subTest(base=base):
                self.assertGreaterEqual(contrast(ink, tint(ink, 0.16, channels(palette[base]))), MINIMUM)


def table():
    for side, palette in palettes().items():
        columns = SURFACES + ("strong",)
        print(f"\n| {side} | " + " | ".join(columns) + " |\n|---|" + "---|" * len(columns))
        for ink in TEXT + ("disabledText",):
            cells = [f"{contrast(channels(palette[ink]), channels(palette[s])):.2f}" for s in columns]
            print(f"| {ink} `{palette[ink]:06X}` | " + " | ".join(cells) + " |")


if __name__ == "__main__":
    table() if "--table" in sys.argv else unittest.main()
