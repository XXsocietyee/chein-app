"""allin10-09 (12-26): words, closed community writing and start states of 首页, 帖文, 登录, the 漫游 root and 主页."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


def live():
    return (ROOT / "App/CheinDataL01FrameLive.swift").read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class Words(unittest.TestCase):
    def test_merchant_has_one_english_name(self):
        for path in FRAME.glob("*.swift"):
            text = path.read_text(encoding="utf-8")
            self.assertNotIn("Partner with Chein", text, path.name)
            for english in re.findall(r'zh: "成为商家", en: "([^"]+)"', text):
                self.assertEqual(english, "Become a merchant", path.name)

    def test_goals_are_plural_as_on_their_page(self):
        self.assertIn('static let goals = c("探索目标", "Exploration goals")',
                      (ROOT / "CheinUI/Sources/L04Passport/L04Copy.swift").read_text(encoding="utf-8"))
        for path in FRAME.glob("*.swift"):
            self.assertNotIn('"Exploration goal"', path.read_text(encoding="utf-8"), path.name)

    def test_an_english_level_has_a_space(self):
        self.assertIn('stays "Lv 3"', (ROOT / "TRANSLATION.md").read_text(encoding="utf-8"))
        for path in FRAME.glob("*.swift"):
            text = path.read_text(encoding="utf-8")
            self.assertNotRegex(text, r'en: "[^"]*Lv\.', path.name)
            self.assertNotRegex(text, r'verbatim: [^\n]*"Lv\.', path.name)
        self.assertIn('CheinCopy(zh: "Lv.\\(value)", en: "Lv \\(value)")', frame("L01FrameData.swift"))
        self.assertIn('"Lv \\(number(profile?.level)) City Explorer"', frame("L01MeLive.swift"))


if __name__ == "__main__":
    unittest.main()
