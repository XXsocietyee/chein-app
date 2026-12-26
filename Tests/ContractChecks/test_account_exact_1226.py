"""Profile, crop, addresses, support requests, about, legal, marketing: the last exact comparison with the approved HTML
(ui-1 all-in 5 / 10, 12-26). Each test pins one repaired difference; every one fails on 98b4c3aff's tree."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(path):
    return path.read_text(encoding="utf-8")


def body(text, header):
    """The source of one declaration, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class SupportRequests(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "SupportRequestsScreen.swift")

    def test_loading_draws_the_cards_of_the_page(self):
        # `AccountSkeleton` has its own 16 pt sides: a second pair stood the blocks 32 pt from the edge.
        self.assertNotIn("AccountSkeleton(", self.page)
        self.assertIn("SupportRequestSkeleton(heights: [88, 88, 88, 88])", self.page)
        self.assertIn("SupportRequestSkeleton(heights: [120, 60, 104])", self.page)

    def test_the_label_is_26_high_and_wraps_at_the_largest_text(self):
        chip = body(self.page, "private struct SupportRequestChip: View")
        self.assertIn(".frame(minHeight: SupportRequestsPalette.chipHeight)", chip)
        self.assertIn("static let chipHeight: CGFloat = 26", read(L15 / "SupportRequestsPalette.swift"))
        self.assertIn(".fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)", chip)
        self.assertNotIn(".fixedSize()", chip)

    def test_no_label_of_the_last_account_after_signing_out(self):
        load = body(body(self.page, "private struct SupportRequestDetailScreen: View"), "private func load() async")
        self.assertIn("guard data.isSignedIn else { detail = nil; phase = .signedOut; return }", load)


if __name__ == "__main__":
    unittest.main()
