"""privacy@live, pictures of 31: the three second lines of the location card have one size, as in the HTML."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = ROOT / "CheinUI/Sources/L15Account"


class PrivacyRowLines(unittest.TestCase):
    def test_roam_line_has_the_size_of_the_toggle_rows(self):
        page = (LANE / "PrivacyScreen.swift").read_text(encoding="utf-8")
        roam = re.search(r'"本机未在为漫游采集位置".*?\.font\(\.chein\(\.(\w+)', page, re.S).group(1)
        rows = "".join(f.read_text(encoding="utf-8") for f in sorted(LANE.glob("*.swift")))
        toggle = rows[rows.index("struct AccountToggleRow"):]
        line = re.search(r"Text\(hub\.text\(subtitle\)\)\s*\.font\(\.chein\(\.(\w+)", toggle).group(1)
        self.assertEqual(roam, line)


if __name__ == "__main__":
    unittest.main()
