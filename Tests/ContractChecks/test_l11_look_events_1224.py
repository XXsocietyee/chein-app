"""Event and official pages like the approved HTML (ui-3 look-events 12-24, batch 29).

One check per point of the brief; each fails when its fault comes back.
Approved pages: branch proto/studio-1221, proto/pages/ticketing-a.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(name):
    return (L11 / name).read_text(encoding="utf-8")


class CheckoutSuccessTitle(unittest.TestCase):
    """`.r2ta-done .r2-moment{font-size:40px}`: 支付成功 / 报名成功 is 40 pt and grows with the text size."""

    def test_title_is_40_and_scales(self):
        source = read("CheckoutSuccessView.swift")
        start = source.index('Text(free ? t("报名成功", "You’re in") : t("支付成功", "Paid"))')
        title = source[start:start + 300]
        self.assertIn(".font(.cheinSerif(40, relativeTo: .largeTitle))", title)
        self.assertNotIn(".frame(height", title)


def body(source, head):
    """The text of the declaration that starts with `head`, up to its closing brace at column 0."""
    return source.split(head, 1)[1].split("\n}\n", 1)[0]


class DockButtonFadesOnce(unittest.TestCase):
    """`.r2-btn[disabled]{opacity:.4}`: the switched-off dock button is one 40 % fade of the finished button.

    `.disabled` makes the kit's CheinDockButtonStyle fade itself (CheinDisabledLook, 0.46); a second fade on top
    left the word at 54/255 grey instead of 102.
    """

    def test_one_fade_of_40_percent(self):
        dock = body(read("Chrome.swift"), "struct L11DockButton: View {")
        self.assertIn("static let offOpacity: Double = 0.4", dock)
        self.assertIn(".compositingGroup()\n        .opacity(enabled ? 1 : L11DockButton.offOpacity)", dock)
        self.assertNotIn(".disabled(", dock)
        self.assertNotIn("CheinButton.disabledOpacity", dock)
        self.assertEqual(dock.count(".opacity("), 1)
        self.assertIn(".allowsHitTesting(enabled)", dock)
        self.assertIn("guard enabled, !busy else { return }", dock)


class LiveHeroDarkStandIn(unittest.TestCase):
    """A live event without a cover drew `Color.gray.opacity(0.2)` (CheinPicture of "") on the white stamp paper."""

    def test_cover_stand_in_is_the_dark_card(self):
        cover = body(read("L11LiveDetail.swift"), "struct L11LiveCover: View {")
        self.assertIn("CheinRemotePicture(url: Self.remote(url), fill: CheinPaper.card, ink: CheinPaper.ink2)", cover)
        self.assertNotIn("AsyncImage(", cover)
        hero = body(read("Chrome.swift"), "struct L11PaperHero<Kicker: View, Meta: View>: View {")
        self.assertIn("if picture.isEmpty || coverURL != nil {\n                            L11LiveCover(url: coverURL)", hero)
        self.assertEqual(hero.count("CheinPicture(picture)"), 1)
        for light in ("CheinColor.secondaryFill", "Color.gray", ".opacity(0.2)"):
            self.assertNotIn(light, hero + cover)


if __name__ == "__main__":
    unittest.main()
