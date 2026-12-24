"""Lit and unlit marks side by side (coordinator K2 on #900, owner 12-22 colour decision).

One pair of roles in the kit, `CheinMarkTone` (CheinDesign/CheinSealKit.swift): lit = white tile and black glyph,
unlit = dark tile with a grey outline and a grey glyph, next = dashed white outline and white glyph. Without hue,
lit and unlit must read apart by lightness, and every glyph must read on its tile (WCAG 2.x, 3:1 for graphics).
Every grid that shows lit AND unlit marks takes these roles.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
KIT = SOURCES / "CheinDesign/CheinSealKit.swift"
MINIMUM = 3.0
# The dark grounds a grid sits on (player ground, surface, raised).
GROUNDS = {"ground": 0x000000, "surface": 0x1C1C1E, "raised": 0x2C2C2E}

# The grids that show lit and unlit marks side by side, and the text each must use.
GRIDS = {
    "CheinUI/Sources/CheinDesign/CheinSealKit.swift": "CheinMarkTone.tile(mark)",  # CheinSeal(grid:)
    "CheinUI/Sources/L01Frame/L01MeA1.swift": "CheinSeal(glyph, size: size, rotation: rotation, off: off, grid: grid)",  # L01A1Seal(grid:) = CheinSeal(grid:)
    "CheinUI/Sources/L01Frame/L01HomeA1.swift": "off: !seal.stamped, grid: true",
    "CheinUI/Sources/L01Frame/L01Roam.swift": "CheinMarkTone.tile(on(index) ? .lit : .unlit)",  # streak week chips
    "CheinUI/Sources/L04Passport/PassportPage.swift": "CheinMarkTone.tile(on ? .lit : .unlit)",  # streak week chips
    "CheinUI/Sources/L04Passport/L04SealKit.swift": "CheinMarkTone.litTile",  # L04BookSeal, L04SealRow
    "CheinUI/Sources/L04Passport/L04SeasonKit.swift": "off: index >= got, grid: true",  # L04SeasonSeals
    "CheinUI/Sources/L03RoamLive/L03R4Kit.swift": "CheinMarkTone.litTile",  # L03R4Seal
    "CheinUI/Sources/L05Journey/RecapPages.swift": "off: index >= 9, grid: true",  # recap book glyphs
    "CheinUI/Sources/L09ClubOffice/LiveBoardScreen.swift": "CheinMarkTone.tile(stamped",  # station letters
}


def tones():
    source = KIT.read_text(encoding="utf-8")
    body = source[source.index("public enum CheinMarkTone"):]
    body = body[:body.index("\n}\n")]
    values = {name: int(value, 16) for name, value in re.findall(r"static let (\w+) = rgb\(0x([0-9A-Fa-f]{6})\)", body)}
    values["nextTile"] = None if "nextTile = Color.clear" in body else values.get("nextTile")
    return values


def channels(color):
    return [(color >> shift) & 0xFF for shift in (16, 8, 0)]


def luminance(color):
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (v / 255 for v in channels(color))]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(a, b):
    low, high = sorted((luminance(a), luminance(b)))
    return (high + 0.05) / (low + 0.05)


class MarkToneContrastTests(unittest.TestCase):
    def test_roles_are_grey(self):
        for name, value in tones().items():
            if value is None:
                continue
            with self.subTest(role=name):
                rgb = channels(value)
                self.assertLessEqual(max(rgb) - min(rgb), 8, f"{name} must be a grey (no hue)")

    def test_glyphs_read_on_their_tile(self):
        t = tones()
        self.assertGreaterEqual(contrast(t["litGlyph"], t["litTile"]), 4.5, "lit glyph on lit tile")
        self.assertGreaterEqual(contrast(t["unlitGlyph"], t["unlitTile"]), MINIMUM, "unlit glyph on unlit tile")
        # The next one has no tile of its own: its glyph and outline sit on the ground under it.
        for ground, value in GROUNDS.items():
            with self.subTest(ground=ground):
                self.assertGreaterEqual(contrast(t["nextGlyph"], value), MINIMUM)
                self.assertGreaterEqual(contrast(t["nextLine"], value), MINIMUM)
                self.assertGreaterEqual(contrast(t["unlitLine"], value), MINIMUM, "unlit outline on the ground")

    def test_lit_and_unlit_read_apart(self):
        t = tones()
        self.assertGreaterEqual(contrast(t["litTile"], t["unlitTile"]), MINIMUM, "lit and unlit tiles")

    def test_every_grid_takes_the_roles(self):
        for rel, marker in GRIDS.items():
            with self.subTest(file=rel):
                self.assertIn(marker, (ROOT / rel).read_text(encoding="utf-8"))


if __name__ == "__main__":
    for name, value in tones().items():
        print(name, "clear" if value is None else f"#{value:06X}")
