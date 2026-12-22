"""Text contrast and neutrality of the two CheinUI palettes, read from CheinTokens.swift (WCAG 2.x, minimum 4.5:1).

U10 neutral palette (owner 12-22): the interface is black, white and grey; red only through `destructive` and
`fieldError`. Every other role must be a grey (max(r,g,b) - min(r,g,b) <= 8 of 255).

Run this file directly to print the whole table.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOKENS = ROOT / "CheinUI/Sources/CheinDesign/CheinTokens.swift"
MINIMUM = 4.5
TEXT = ("textPrimary", "textSecondary", "textTertiary", "placeholder", "accent", "destructive", "success", "warning")
SURFACES = ("ground", "surface", "sheet", "raised", "strong", "fieldError", "fieldFocus")
# The only roles allowed to carry hue.
RED_ROLES = ("destructive", "fieldError")
NEUTRAL_SPREAD = 8
# Disabled text is exempt (WCAG 1.4.3). It is printed, not judged.
EXEMPT = ("disabledText",)


def palettes():
    source = TOKENS.read_text(encoding="utf-8")
    result = {}
    for side in ("player", "merchant"):
        body = re.search(rf"static let {side} = CheinPalette\((.*?)\n    \)", source, re.S).group(1)
        colors = {name: int(value, 16) for name, value in re.findall(r"(\w+): rgb\(0x([0-9A-F]{6})(?:, [0-9.]+)?\)", body)}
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

    def test_labels_on_accent_and_success_fills(self):
        """`accent` and `success` are white (dark side) / black (light side): what sits on them is `primaryText`."""
        for side, colors in palettes().items():
            for fill in ("primaryFill", "accent", "success"):
                with self.subTest(side=side, fill=fill):
                    self.assertGreaterEqual(contrast(colors["primaryText"], colors[fill]), MINIMUM)

    def test_every_role_but_red_is_neutral(self):
        for side, colors in palettes().items():
            self.assertGreaterEqual(len(colors), 25, side)  # every role was parsed, alpha ones included
            for name, value in colors.items():
                if name in RED_ROLES:
                    continue
                with self.subTest(side=side, role=name):
                    rgb = channels(value)
                    self.assertLessEqual(max(rgb) - min(rgb), NEUTRAL_SPREAD, f"{value:06X}")

    def test_red_is_only_destructive(self):
        """The red roles still read as red (hue kept on purpose), and no other role equals them."""
        for side, colors in palettes().items():
            for name in RED_ROLES:
                r, g, b = channels(colors[name])
                self.assertGreater(r - max(g, b), NEUTRAL_SPREAD * 2, (side, name))
            others = {v for k, v in colors.items() if k not in RED_ROLES}
            self.assertNotIn(colors["destructive"], others, side)

    def test_interface_constants(self):
        """CheinColor interface constants outside the palette (U10 step 4)."""
        constants = color_constants()
        player = palettes()["player"]
        for name in ("swipeMute", "swipePin", "exploreNote"):
            with self.subTest(name=name):
                rgb = channels(constants[name])
                self.assertLessEqual(max(rgb) - min(rgb), NEUTRAL_SPREAD)
        self.assertGreaterEqual(contrast(0xFFFFFF, constants["swipeMute"]), MINIMUM)
        self.assertGreaterEqual(contrast(0xFFFFFF, constants["swipePin"]), MINIMUM)
        merchant = palettes()["merchant"]
        for surface in ("ground", "surface", "sheet", "raised"):
            with self.subTest(surface=surface):
                # exploreNote is a shape (rarity dot): 3:1. Its 14 % tint holds `exploreNoteTitle` (textSecondary).
                self.assertGreaterEqual(contrast(constants["exploreNote"], player[surface]), 3)
                behind = tint(constants["exploreNote"], 0.14, player[surface])
                self.assertGreaterEqual(contrast(player["textSecondary"], behind), MINIMUM)
                # exploreQueue (= warning) on its 18 % warning chip.
                self.assertGreaterEqual(contrast(player["warning"], tint(player["warning"], 0.18, player[surface])), MINIMUM)
        # replayPaper (= merchant ground) under primaryText at 55 %.
        ink = tint(player["primaryText"], 0.55, merchant["ground"])
        self.assertGreaterEqual(contrast(ink, merchant["ground"]), MINIMUM)


def color_constants():
    """`public static let name = Color(red: 0xRR / 255, green: 0xGG / 255, blue: 0xBB / 255)` and decimal forms."""
    source = TOKENS.read_text(encoding="utf-8")
    result = {}
    for name, r, g, b in re.findall(
        r"static let (\w+) = Color\(red: (0x[0-9A-F]{2}|\d+) / 255, green: (0x[0-9A-F]{2}|\d+) / 255, blue: (0x[0-9A-F]{2}|\d+) / 255\)",
        source,
    ):
        r, g, b = (int(v, 0) for v in (r, g, b))
        result[name] = r << 16 | g << 8 | b
    return result


if __name__ == "__main__":
    for side, colors in palettes().items():
        print(side.ljust(14) + "".join(name.rjust(13) for name in SURFACES + ("disabledFill",)))
        for text in TEXT + EXEMPT:
            row = (contrast(colors[text], colors[name]) for name in SURFACES + ("disabledFill",))
            print(text.ljust(14) + "".join(f"{value:13.2f}" for value in row))
