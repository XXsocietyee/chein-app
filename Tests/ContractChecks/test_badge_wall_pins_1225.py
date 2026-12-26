"""p3-badge-wall: the server sends no picture for the identity badges, so the wall showed grey letter discs. As in the
mini-program, the page picks the badge's enamel pin by its code. Every pin named in the code must be in the bundle."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = ROOT / "CheinUI/Sources/L05Journey"
PINS = ROOT / "CheinUI/Sources/CheinAssets/assets/roam-journey/pins"


class BadgeWallPinTests(unittest.TestCase):
    def setUp(self):
        self.art = (LANE / "AlbumParity.swift").read_text(encoding="utf-8")

    def test_every_pin_has_its_lit_and_its_locked_file(self):
        shared = (ROOT / "CheinUI/Sources/CheinRoute/CheinBadgePin.swift").read_text(encoding="utf-8")
        table = shared.split("static let names")[1].split("]\n")[0]
        names = re.findall(r'"[A-Z_]+": "([a-z]+)"', table)
        self.assertEqual(len(names), 11)
        for name in names:
            self.assertTrue((PINS / f"{name}.webp").is_file(), name)
            self.assertTrue((PINS / f"{name}-l.webp").is_file(), name)
        self.assertTrue((PINS / "etch.jpg").is_file())

    def test_the_live_wall_fills_the_pins(self):
        page = (LANE / "AlbumBadges.swift").read_text(encoding="utf-8")
        self.assertIn("L05AlbBadgeArt.show(wall.badges)", page)

    def test_a_picture_that_fails_falls_back(self):
        pin = self.art.split("struct L05AlbPin")[1]
        self.assertIn("L05AlbBadgeArt.pin(at: index)", pin)


if __name__ == "__main__":
    unittest.main()
