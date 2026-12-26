"""L01Frame at the accessibility text sizes: words are whole, figures do not break, cards grow with their words."""
import unittest
from pathlib import Path

LANE = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L01Frame"


def part(name, start, end):
    text = (LANE / name).read_text(encoding="utf-8")
    text = text[text.index(start):]
    return text[:text.index(end)]


class RoamBand(unittest.TestCase):
    def test_the_cards_of_the_band_grow_with_their_words(self):
        card = part("L01Roam.swift", "private func bandCard(", "// MARK: 漫游护照")
        self.assertNotIn(".lineLimit(1)", card)
        self.assertEqual(card.count(".lineLimit(large ? nil : 1)"), 3)
        large, usual = card[card.index("if large {"):].split("} else {", 1)
        self.assertIn(".frame(minHeight: L01RoamMetric.cardHeight", large)
        self.assertNotIn(", height: L01RoamMetric.cardHeight", large)
        self.assertIn(".frame(width: L01RoamMetric.cardWidth, height: L01RoamMetric.cardHeight)", usual)

    def test_the_row_is_as_tall_as_its_tallest_card(self):
        row = part("L01Roam.swift", "private func bandRow", "private var activities")
        large, usual = row.split("} else {", 1)
        self.assertIn("            HStack(", large)
        self.assertIn("LazyHStack(", usual)
        self.assertEqual(row.count(".scrollTargetLayout()"), 2)
        self.assertEqual(part("L01Roam.swift", "private var activities", "private func bandCard(").count("bandRow {"), 2)


class MeSample(unittest.TestCase):
    def test_tiles_stand_under_each_other(self):
        tiles = part("L01Me.swift", "private var tiles", "private var firstRoam")
        self.assertIn("AnyLayout(VStackLayout(", tiles)
        self.assertNotIn(" HStack(", tiles)

    def test_level_card(self):
        card = part("L01Me.swift", "struct L01MeLevelCard", "#if DEBUG")
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading", card)
        week = card[card.index("private var week"):]
        self.assertLess(week.index(".cheinBarText()"), week.index("width: L01MeSize.day"))


class Home(unittest.TestCase):
    def test_the_stamp_count_does_not_break_between_digits(self):
        card = part("L01HomeA1.swift", "private var passCard", "LazyVGrid(")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? 1 : nil)", card)
        self.assertIn(".minimumScaleFactor(typeSize.isAccessibilitySize ? 0.5 : 1)", card)

    def test_the_distance_leaves_the_title_its_width(self):
        rows = part("L01HomeA1.swift", "private var nearbySection", "private func nearbyDistance")
        self.assertIn("if typeSize.isAccessibilitySize { nearbyDistance(card) }", rows)
        self.assertIn("if !typeSize.isAccessibilitySize { nearbyDistance(card) }", rows)

    def test_the_line_of_a_feed_card_is_whole(self):
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 2)", part("L01HomeA1.swift", "struct L01A1MetaLine", "private var priceText"))

    def test_the_privacy_sheet_scrolls(self):
        sheet = part("L01HomeA1.swift", "struct L01HomePrivacySheet", "private var page")
        self.assertIn("ScrollView { page }\n                    .presentationDetents([.large])", sheet)
        self.assertIn("page\n                    .presentationDetents([.medium])", sheet)


class PullSeal(unittest.TestCase):
    def test_the_glyph_stays_inside_the_ring(self):
        seal = part("L01ClubsKit.swift", "struct L01ClubsSeal", "struct L01ClubsShimmer")
        self.assertLess(seal.index('Text("印")'), seal.index(".cheinBarText()"))


if __name__ == "__main__":
    unittest.main()
