"""QA-497, coordinator 12-25: one badge wall. In the live app `badges` opens `p3-badge-wall`, and 我的 shows the wall's number."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class OneBadgeWall(unittest.TestCase):
    def test_every_entry(self):
        app = (ROOT / "CheinUI/Sources/CheinApp/CheinAppRoot.swift").read_text(encoding="utf-8")
        self.assertIn('if id == "badges", CheinData.liveFlag, !CheinApp.previewHost, let wall = CheinLane.owner["p3-badge-wall"]', app)
        growth = (ROOT / "CheinUI/Sources/L16Growth/L16Chrome.swift").read_text(encoding="utf-8")
        self.assertIn("if L16Live.data != nil, sessionPage != nil, dest.showsBadgeWall {", growth)

    def test_count(self):
        live = (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")
        self.assertIn("badgeCount: lit,", live)
        self.assertIn("!wall.isPartial else { return nil }", live)


if __name__ == "__main__":
    unittest.main()
