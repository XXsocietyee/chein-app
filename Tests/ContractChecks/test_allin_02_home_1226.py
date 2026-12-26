"""allin-02 (12-26): faults a real player met on 首页, 我的, 俱乐部, 帖文 and 模板, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


class AllinHome(unittest.TestCase):
    def test_home_offers_a_club_only_where_hosting_is_open(self):
        home = frame("L01HomeA1.swift")
        self.assertEqual(home.count('session.open("club-apply")'), 1)
        gate = home.index("if L01Live.clubHostingOpen {")
        self.assertLess(gate, home.index('session.open("club-apply")'))


if __name__ == "__main__":
    unittest.main()
