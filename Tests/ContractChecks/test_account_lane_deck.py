"""An account page that hosts LaneChrome must own the LaneDeck it reads.

LaneChrome reads `@EnvironmentObject LaneDeck`. A page without its own deck compiles, then stops the app the moment it
opens (support-requests, found by the picture run of batch 20 on 22 December 2026). Needs no Mac.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class AccountLaneDeckTests(unittest.TestCase):
    def test_every_lane_chrome_has_its_deck(self):
        pages = 0
        for path in sorted((ROOT / "CheinUI/Sources/L15Account").glob("*.swift")):
            text = path.read_text(encoding="utf-8")
            chrome = text.count(".modifier(LaneChrome())")
            if not chrome:
                continue
            pages += chrome
            self.assertGreaterEqual(text.count("@StateObject private var deck = LaneDeck()"), chrome, path.name)
            self.assertGreaterEqual(text.count(".environmentObject(deck)"), chrome, path.name)
        self.assertGreater(pages, 5)


if __name__ == "__main__":
    unittest.main()
