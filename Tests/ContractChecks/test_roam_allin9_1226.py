"""Roam pages: English, the largest text, and what the mini-program lets a player do (ui-1 allin9-02, 12-26).
Source checks: Swift cannot be built here."""
import collections
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = ROOT / "CheinUI/Sources/L03RoamLive"
PAIR = re.compile(r'CheinCopy\(\s*zh: "((?:[^"\\]|\\.)*)",\s*en: "((?:[^"\\]|\\.)*)"')


def read(name):
    return (LANE / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


def pairs():
    for path in sorted(LANE.glob("*.swift")):
        for match in PAIR.finditer(path.read_text(encoding="utf-8")):
            yield match[1], match[2]


class English(unittest.TestCase):
    # One Chinese word, two English ones on purpose: one and many, or a label and a button.
    TWO = {"商家", "官方线路", "据点", "拍照"}

    def test_one_chinese_line_has_one_english_line(self):
        found = collections.defaultdict(set)
        for zh, en in pairs():
            found[zh].add(en)
        split = {zh: sorted(en) for zh, en in found.items() if len(en) > 1 and zh not in self.TWO}
        self.assertEqual(split, {})

    def test_no_english_line_holds_chinese(self):
        # ＋ and － are the zoom signs of the HTML, not words.
        for zh, en in pairs():
            self.assertNotRegex(re.sub(r"\\\(.*?\)|[＋－]", "", en), r"[\u3001\u3002\u4e00-\u9fff\uff00-\uffef]", zh)

    def test_the_place_page_says_spot_in_every_state(self):
        model = read("L03Model.swift")
        for name in ("cantOpen", "cantOpenDetail", "nodeDetail", "offlineStop", "missingNode"):
            line = re.search(r"static let " + name + r" = .*", model)[0]
            self.assertNotRegex(line, r"\b[Ss]top\b")

    def test_voiceover_names_take_the_comma_of_the_language(self):
        for name in ("POIDetailLiveParts.swift", "POIDetailView.swift", "PlaceCardSheet.swift", "RoamNearbyView.swift"):
            text = read(name)
            self.assertIn("L03Text.comma(lang)", text, name)
            self.assertNotIn('"，"', text, name)

    def test_the_list_page_is_named_in_the_plural(self):
        self.assertIn('routes = CheinCopy(zh: "官方线路", en: "Official routes")', read("L03Model.swift"))


if __name__ == "__main__":
    unittest.main()
