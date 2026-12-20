import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


class PlayerSettingsCleanupChecks(unittest.TestCase):
    def test_settings_has_no_appearance_row(self):
        """QA-113: the player app is dark-only, so 设置 offers no 外观 row that only toasts."""
        text = (L15 / "SettingsScreen.swift").read_text(encoding="utf-8")
        self.assertNotIn('C("外观", "Appearance")', text)


if __name__ == "__main__":
    unittest.main()
