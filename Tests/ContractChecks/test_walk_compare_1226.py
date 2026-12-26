"""The walk's live pages against the approved HTML (12-26): what a player sees, not the sample page."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = "CheinUI/Sources/L03RoamLive/"
WALK = "App/CheinDataL03RoamWalkLive.swift"


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class Start(unittest.TestCase):
    def setUp(self):
        self.page = read(LANE + "RoamStartView.swift")

    def test_the_open_walk_line_has_the_approved_words(self):
        line = part(self.page, "static func unfinished(meters", "static let free")
        self.assertIn("上一次漫游还没结束 · 已走 \\(km) km", line)
        self.assertIn("return L03StartCopy.unfinishedLive", line)
        self.assertNotIn("有一次漫游还没结束", self.page)

    def test_a_player_sees_the_real_map(self):
        card = part(self.page, "@ViewBuilder private var map", "/// The picked route's line")
        self.assertIn("if isLive, let surface = L03WalkWire.map {", card)
        self.assertIn("fitsRoute: true", card)
        surface = part(read(WALK), "private struct L03WalkRealMap", "/// A stop of the followed route")
        self.assertIn(".allowsHitTesting(!scene.fitsRoute)", surface)


if __name__ == "__main__":
    unittest.main()
