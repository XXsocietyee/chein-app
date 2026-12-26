"""QA-586: 我的 › name opened `user-profile-self`, which read live data natively but had no native page. An id that leaves
its old screen (`nativeWhenLive`) needs a page of a lane or a rule in CheinAppRoot."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class OpenedPagesExist(unittest.TestCase):
    def setUp(self):
        self.pages = set()
        for path in SOURCES.rglob("*.swift"):
            self.pages |= set(re.findall(r'CheinPageSpec\(\s*id:\s*"([^"]+)"', path.read_text(encoding="utf-8")))
        self.root = read("CheinUI/Sources/CheinApp/CheinAppRoot.swift")
        self.rules = set(re.findall(r'if id == "([^"]+)", let account = CheinLane\.owner', self.root))

    def test_native_when_live_has_a_page(self):
        route = read("CheinUI/Sources/CheinRoute/CheinRoute.swift")
        block = route.split("nativeWhenLive: Set<String> = [", 1)[1].split("\n    ]", 1)[0]
        ids = set(re.findall(r'"([^"]+)"', re.sub(r"//.*", "", block)))
        self.assertGreater(len(ids), 80)
        self.assertEqual(sorted(ids - self.pages - self.rules), [])

    def test_own_profile(self):
        self.assertIn("user-profile-self", self.rules)
        self.assertIn('screen("user-profile", state: "self", params: ["self": "1"]', self.root)
        self.assertIn('session.open("user-profile-self")', read("CheinUI/Sources/L01Frame/L01MeLive.swift"))

    def test_settings_name_and_badge_count(self):
        self.assertIn("passport?.nickname", read("CheinUI/Sources/L15Account/SettingsScreen.swift"))
        self.assertIn("badgeCount: lit,", read("App/CheinDataL16GrowthLive.swift"))


if __name__ == "__main__":
    unittest.main()
