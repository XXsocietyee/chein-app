"""QA-477: 我的待审媒体 on 隐私保护 was narrower than the card above it and cut off every status. The card comes with its
rows (empty, it has no width), each row takes the whole width, and the live picture has rows."""
import unittest
from pathlib import Path

L15 = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L15Account"


class MediaCardWidthTests(unittest.TestCase):
    def test_the_card_comes_with_its_rows(self):
        page = (L15 / "PrivacyScreen.swift").read_text(encoding="utf-8")
        before = page.split("ForEach(media) { item in")[0]
        self.assertIn("} else if !media.isEmpty {", before[-400:])

    def test_the_row_fills_the_card(self):
        row = (L15 / "PrivacyScreen.swift").read_text(encoding="utf-8")
        row = row.split("private func mediaRow(")[1].split("private func small(")[0]
        # The row, its text column, and the line beside its status.
        self.assertEqual(row.count(".frame(maxWidth: .infinity, alignment: .leading)"), 3)

    def test_the_live_picture_has_rows(self):
        host = (L15 / "L15HostLive.swift").read_text(encoding="utf-8")
        page = host.split("func privacyMedia(")[1].split("func deregisterStatus")[0]
        self.assertNotIn("items: []", page)


if __name__ == "__main__":
    unittest.main()
