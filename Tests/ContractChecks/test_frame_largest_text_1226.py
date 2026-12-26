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


if __name__ == "__main__":
    unittest.main()
