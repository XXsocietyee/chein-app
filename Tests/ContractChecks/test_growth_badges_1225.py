"""QA-516: 成长中心 shows the wall's own pins, and two badges with one name keep their two places."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / "CheinUI/Sources" / path).read_text(encoding="utf-8")


class GrowthBadges(unittest.TestCase):
    def test_one_pin_list(self):
        self.assertIn("CheinBadgePin.path(code:", read("L05Journey/AlbumParity.swift"))
        self.assertIn("CheinBadgePin.path(code:", read("L16Growth/L16LiveMap.swift"))
        self.assertNotIn('"FIRST_STEP"', read("L05Journey/AlbumParity.swift"))

    def test_every_pin_has_its_pictures(self):
        names = re.findall(r'"[A-Z_]+": "([a-z]+)"', read("CheinRoute/CheinBadgePin.swift"))
        self.assertEqual(len(names), 11)
        files = {p.name for p in (ROOT / "CheinUI").rglob("roam-journey/pins/*.webp")}
        for name in names:
            self.assertIn(name + ".webp", files)
            self.assertIn(name + "-l.webp", files)

    def test_a_live_badge_has_its_own_id(self):
        self.assertIn("key: \"\\(index).\\(live.code)\"", read("L16Growth/L16LiveMap.swift"))


if __name__ == "__main__":
    unittest.main()
