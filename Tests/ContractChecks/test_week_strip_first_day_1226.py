"""Week strips: Monday first in Chinese, the first day of the phone's region in English; marks and today move together."""
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "CheinUI/Sources"
STRIPS = {"L01Frame/L01Me.swift": ("L01Week", False), "L01Frame/L01Roam.swift": ("L01Week", True),
          "L04Passport/PassportPage.swift": ("L04Week", True)}


class WeekStripFirstDay(unittest.TestCase):
    def test_no_strip_fixes_its_own_first_day(self):
        for name, (week, live) in STRIPS.items():
            with self.subTest(name):
                src = (SOURCES / name).read_text(encoding="utf-8")
                self.assertNotIn('["M", "T", "W", "T", "F", "S", "S"]', src)
                self.assertNotIn("+ 5) % 7", src)
                self.assertIn(week + ".marks(lang)", src)
                if live:
                    self.assertIn(week + ".index(ofWeekday: calendar.component(.weekday, from: Date()), lang)", src)

    def test_marks_and_index_share_the_first_day(self):
        for name in ("L01Frame/L01Week.swift", "L04Passport/L04Week.swift"):
            src = (SOURCES / name).read_text(encoding="utf-8")
            self.assertIn("lang == .en ? region : 2", src)
            self.assertEqual(src.count("firstWeekday(lang, region: region)"), 2)


if __name__ == "__main__":
    unittest.main()
