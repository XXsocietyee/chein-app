"""login, pictures of 30: on the pushed page ? stands in the system bar beside the back, never in a row under it."""
import unittest
from pathlib import Path

PAGE = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L01Frame/L01Login.swift"


class LoginHelpInBar(unittest.TestCase):
    def test_one_bar(self):
        page = PAGE.read_text(encoding="utf-8")
        self.assertIn("if link == nil, !pushed { topBar }", page)
        bar = page[page.index("if link == nil, pushed, region != nil {"):]
        bar = bar[:bar.index(".modifier(L01PhoneLinkCancel")]
        self.assertIn("ToolbarItem(placement: .primaryAction)", bar)
        self.assertIn("helpSheet = true", bar)
        self.assertIn(".accessibilityLabel(", bar)


if __name__ == "__main__":
    unittest.main()
