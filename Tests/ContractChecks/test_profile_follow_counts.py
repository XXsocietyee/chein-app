import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PROFILE = ROOT / "CheinUI/Sources/L15Account/UserProfileScreen.swift"


class ProfileFollowCountChecks(unittest.TestCase):
    def test_live_follow_counts_are_not_links(self):
        """QA-110 / V51: follow-list is not served, so with live data 关注 / 粉丝 are figures, not buttons."""
        text = PROFILE.read_text(encoding="utf-8")
        start = text.index("@ViewBuilder private func stat(")
        body = text[start:text.index("private func statFigure(", start)]
        self.assertIn("if L15ALive.data != nil {\n            statFigure(value, label)\n        } else {", body)
        self.assertLess(body.index("statFigure(value, label)"), body.index("Button(action: action)"))


if __name__ == "__main__":
    unittest.main()
