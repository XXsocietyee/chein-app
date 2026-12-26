"""Account rows, banner and large title at the accessibility text sizes."""
import unittest
from pathlib import Path

SRC = (Path(__file__).resolve().parents[2] / "CheinUI/Sources/L15Account/AccountSupport.swift").read_text(encoding="utf-8")


def part(start, end="\n}\n"):
    text = SRC[SRC.index(start):]
    return text[:text.index(end)]


class AccountRowsLargestText(unittest.TestCase):
    def test_the_symbol_of_a_switch_row_stays_inside_its_tile(self):
        row = part("struct AccountToggleRow")
        self.assertLess(row.index(".cheinBarText()"), row.index("width: AccountMetrics.tile"))

    def test_the_banner_stacks_and_its_symbol_is_silent(self):
        banner = part("struct AccountBanner")
        self.assertIn("AccountRowLayout.line(typeSize, spacing: AccountMetrics.hair)", banner)
        self.assertNotIn("HStack(", banner)
        symbol = banner[banner.index("Image(systemName: glyph ?? symbol)"):]
        self.assertIn(".accessibilityHidden(true)", symbol[:symbol.index("VStack(")])


if __name__ == "__main__":
    unittest.main()
