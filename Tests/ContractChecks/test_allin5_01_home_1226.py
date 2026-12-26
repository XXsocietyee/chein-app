"""allin5-01 (12-26): 首页, the city sheet, 帖文 and the tab bar as the approved HTML draws them, held at the source."""
from pathlib import Path
import unittest

FRAME = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L01Frame"


def part(name, start, end):
    text = (FRAME / name).read_text(encoding="utf-8")
    return text[text.index(start):text.index(end, text.index(start))]


class Home(unittest.TestCase):
    def test_a_row_of_nearby_ends_with_a_chevron(self):
        rows = part("L01HomeA1.swift", "private var nearbySection", "private func nearbyDistance")
        self.assertIn('Image(systemName: "chevron.right")', rows)

    def test_the_hairline_of_a_tall_row_starts_at_86(self):
        launch = part("L01HomeA1.swift", "private var launchSection", "// MARK: 发现")
        self.assertEqual(launch.count("L01A1Divider(inset: 86)"), launch.count("L01A1Divider("))
        self.assertIn('tile: "doc.badge.plus"', launch)

    def test_a_section_head_is_32_high_and_its_link_44(self):
        head = part("L01HomeA1.swift", "struct L01A1Head", "/// `.a1-list`")
        self.assertIn(".frame(minHeight: 44)", head)
        self.assertIn(".padding(.vertical, typeSize.isAccessibilitySize ? 0 : -6)", head)
        self.assertNotIn(".frame(minHeight: 32)", head)

    def test_the_main_button_is_54_high(self):
        button = part("L01HomeA1.swift", "private var exploreButton", "private var ticketRow")
        self.assertEqual(button.count(".frame(minHeight: CheinSealMetric.cta)"), 2)
        # On the labels: outside the style the capsule stays at the kit's 52.
        self.assertLess(button.rindex(".frame(minHeight: CheinSealMetric.cta)"), button.index(".buttonStyle("))

    def test_the_feed_ends_and_fails_with_the_words_of_the_page(self):
        footer = part("L01HomeA1.swift", "private func feedFooter", "// MARK: actions")
        self.assertIn('zh: "没有更多了", en: "No more"', footer)
        self.assertIn('zh: "更多主题加载失败", en: "Couldn\'t load more themes"', footer)
        self.assertIn('zh: "更多活动加载失败", en: "Couldn\'t load more events"', footer)
        self.assertIn("if empty { feedRetryLine } else { feedMoreFailed }", footer)
        self.assertEqual(footer.count("model.retryFeed(feedTab)"), 2)


if __name__ == "__main__":
    unittest.main()
