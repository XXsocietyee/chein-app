"""Text contrast of the two CheinUI palettes, read from CheinTokens.swift (WCAG 2.x, minimum 4.5:1).

Run this file directly to print the whole table.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOKENS = ROOT / "CheinUI/Sources/CheinDesign/CheinTokens.swift"
MINIMUM = 4.5
TEXT = ("textPrimary", "textSecondary", "textTertiary", "placeholder", "accent", "destructive", "success", "warning")
SURFACES = ("ground", "surface", "sheet", "raised", "fieldError", "fieldFocus")
# Disabled text is exempt (WCAG 1.4.3). It is printed, not judged.
EXEMPT = ("disabledText",)
# `strong` is only the pressed state of a raised element, so resting text never sits on it. These pairs are below 4.5:1
# there; the list may shrink but not grow.
PRESSED_BELOW = {
    "player": {"textTertiary", "placeholder"},
    "merchant": {"textSecondary", "textTertiary", "placeholder", "success"},
}


def palettes():
    source = TOKENS.read_text(encoding="utf-8")
    result = {}
    for side in ("player", "merchant"):
        body = re.search(rf"static let {side} = CheinPalette\((.*?)\n    \)", source, re.S).group(1)
        colors = {name: int(value, 16) for name, value in re.findall(r"(\w+): rgb\(0x([0-9A-F]{6})\)", body)}
        # `fieldFocus` is computed: raised on the player side, white on the merchant side.
        colors["fieldFocus"] = colors["raised"] if side == "player" else 0xFFFFFF
        result[side] = colors
    return result


def channels(color):
    return [(color >> shift) & 0xFF for shift in (16, 8, 0)]


def luminance(color):
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (v / 255 for v in channels(color))]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(a, b):
    low, high = sorted((luminance(a), luminance(b)))
    return (high + 0.05) / (low + 0.05)


def tint(ink, opacity, ground):
    """`ink.opacity(…)` painted over `ground`."""
    mixed = [round(i * opacity + g * (1 - opacity)) for i, g in zip(channels(ink), channels(ground))]
    return mixed[0] << 16 | mixed[1] << 8 | mixed[2]


class PaletteContrastTests(unittest.TestCase):
    def test_every_text_colour_reads_on_every_surface(self):
        for side, colors in palettes().items():
            for text in TEXT:
                for surface in SURFACES:
                    with self.subTest(side=side, text=text, surface=surface):
                        self.assertGreaterEqual(contrast(colors[text], colors[surface]), MINIMUM)

    def test_button_labels_read_on_their_fills(self):
        for side, colors in palettes().items():
            with self.subTest(side=side):
                self.assertGreaterEqual(contrast(colors["primaryText"], colors["primaryFill"]), MINIMUM)
                self.assertGreaterEqual(contrast(colors["textPrimary"], colors["secondaryButton"]), MINIMUM)

    def test_warning_text_reads_on_its_own_tint(self):
        """L21Kit: chips paint the ink at 16 % and banners at 14 % behind the same ink."""
        for side, colors in palettes().items():
            for opacity in (0.14, 0.16):
                for surface in ("ground", "surface", "sheet"):
                    with self.subTest(side=side, opacity=opacity, surface=surface):
                        behind = tint(colors["warning"], opacity, colors[surface])
                        self.assertGreaterEqual(contrast(colors["warning"], behind), MINIMUM)

    def test_text_on_the_pressed_fill_does_not_get_worse(self):
        for side, colors in palettes().items():
            below = {text for text in TEXT if contrast(colors[text], colors["strong"]) < MINIMUM}
            self.assertLessEqual(below, PRESSED_BELOW[side], side)


if __name__ == "__main__":
    for side, colors in palettes().items():
        print(side.ljust(14) + "".join(name.rjust(11) for name in SURFACES + ("strong", "disabledFill")))
        for text in TEXT + EXEMPT:
            row = (contrast(colors[text], colors[name]) for name in SURFACES + ("strong", "disabledFill"))
            print(text.ljust(14) + "".join(f"{value:11.2f}" for value in row))
