"""首页 推荐主题 shows whole titles at the accessibility text sizes."""
import unittest
from pathlib import Path

LANE = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L01Frame"


def part(name, start, end):
    text = (LANE / name).read_text(encoding="utf-8")
    text = text[text.index(start):]
    return text[:text.index(end)]


class HomeRail(unittest.TestCase):
    def test_titles_are_whole_and_the_rail_is_as_tall_as_its_tallest_card(self):
        card = part("L01HomeA1.swift", "private func stampCard(", "// MARK: 附近")
        self.assertNotIn(".lineLimit(2)", card)
        self.assertEqual(card.count(".lineLimit(typeSize.isAccessibilitySize ? nil : 2)"), 2)
        rail = part("L01HomeA1.swift", "private var recoSection", "private func failed(")
        large, usual = rail[rail.index("if typeSize.isAccessibilitySize"):].split("} else {", 1)
        self.assertRegex(large, r"[^y]HStack\(alignment: \.top, spacing: 14\) \{ stampCards \}")
        self.assertIn("LazyHStack(alignment: .top, spacing: 14) { stampCards }", usual)


if __name__ == "__main__":
    unittest.main()
