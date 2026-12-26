"""Owner, 2026-12-26: 附近的人位置分享 and AI 对话记录 are shown in no build of 1.0."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ACCOUNT = ROOT / "CheinUI" / "Sources" / "L15Account"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


class RowsNotInV1(unittest.TestCase):
    def test_both_are_off(self) -> None:
        data = read(ACCOUNT / "L15SettingsData.swift")
        self.assertIn("static let nearbySharing = false", data)
        self.assertIn("static let aiChats = false", data)

    def test_every_way_to_the_rows_asks(self) -> None:
        settings = read(ACCOUNT / "SettingsScreen.swift")
        privacy = read(ACCOUNT / "PrivacyScreen.swift")
        self.assertEqual(settings.count("L15NotInV1.nearbySharing"), 2)
        self.assertEqual(settings.count("L15NotInV1.aiChats"), 2)
        self.assertEqual(privacy.count("L15NotInV1.nearbySharing"), 2)

    def test_the_map_sheet_has_no_switch(self) -> None:
        self.assertNotIn("附近的人位置分享", read(ROOT / "CheinUI" / "Sources" / "L01Frame" / "L01RoamMapSheets.swift"))


if __name__ == "__main__":
    unittest.main()
