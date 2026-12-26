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


class CitySheet(unittest.TestCase):
    def test_it_is_the_kits_sheet_as_tall_as_its_content(self):
        sheet = part("L01Home.swift", "struct L01HomeCitySheet", "// MARK: - shared pieces")
        body, bar = sheet.index(".cheinSheetBody()"), sheet.index(".cheinSheetBar(")
        self.assertLess(body, bar)
        self.assertNotIn("CheinRoundButton(", sheet)
        self.assertIn("isPresented: $citySheet, kind: .medium)", (FRAME / "L01HomeA1.swift").read_text(encoding="utf-8"))

    def test_the_names_stay_whole_and_the_targets_44(self):
        sheet = part("L01Home.swift", "struct L01HomeCitySheet", "// MARK: - shared pieces")
        self.assertIn("typeSize.isAccessibilitySize ? 1 : (typeSize >= .xLarge ? 2 : 3)", sheet)
        self.assertIn(".frame(minHeight: CheinHit.minimum)", sheet)
        self.assertEqual(sheet.count("? .isSelected : []"), 2)


class Posts(unittest.TestCase):
    def test_the_states_draw_the_tile_of_the_page(self):
        page = part("L01PostFeed.swift", "struct PostFeedPage", "enum L01FeedPages")
        self.assertEqual(page.count("halo: true"), 3)
        self.assertNotIn("L01TabState(", page)

    def test_a_post_with_only_pictures_has_no_empty_line(self):
        text = part("L01PostFeed.swift", "private var postText", "// MARK: avatar")
        self.assertIn("if !text.isEmpty {", text)

    def test_block_is_offered_only_for_a_known_author(self):
        menu = part("L01PostFeed.swift", "private func liveMenu()", "private func startReport(")
        self.assertIn("canBlock: card.authorID != nil)", menu)

    def test_the_photo_viewer_draws_the_picture_from_edge_to_edge(self):
        viewer = part("L01PostFeed.swift", "private struct L01FeedViewer: View", "private var saveTitle")
        stage = viewer[viewer.index("mode: .fit)"):viewer.index(".tag(i)")]
        self.assertNotIn(".padding(", stage)

    def test_the_mark_of_the_tab_has_the_size_of_the_other_icons(self):
        self.assertIn("L01AThreadsMark(size: 25)", (FRAME / "L01Dock.swift").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
