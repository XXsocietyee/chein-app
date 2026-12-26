"""近一年 is a rolling year: "Last 12 months" in English, not the calendar year before."""
import unittest
from pathlib import Path

COPY = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L04Passport/L04Copy.swift"


class LastTwelveMonths(unittest.TestCase):
    def test_english_name_of_the_range(self):
        src = COPY.read_text(encoding="utf-8")
        self.assertIn('c("近一年", "Last 12 months")', src)
        self.assertNotIn('"Last year"', src)

    def test_english_title_of_the_file(self):
        src = COPY.with_name("ToolsPages.swift").read_text(encoding="utf-8")
        self.assertIn('c("探索记录 · 近一年", "Exploration log · Last 12 months")', src)
        self.assertNotIn("Last year", src)


if __name__ == "__main__":
    unittest.main()
