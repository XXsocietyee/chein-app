"""At the accessibility text sizes a direct `confirmationDialog` is a narrow bubble: these pages use the kit's `cheinActions`."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "CheinUI/Sources"
PAGES = {
    "L03RoamLive/PlaceCardSheet.swift": 1,
    "L15Account/SignedInDevicesScreen.swift": 1,
    "L15Account/MinorScreens.swift": 1,
    "L15Account/SettingsScreen.swift": 1,
    "L05Journey/QuestCertView.swift": 2,
}


def src(name):
    return (ROOT / name).read_text(encoding="utf-8")


class LargestTextDialogs(unittest.TestCase):
    def test_the_pages_use_the_kits_action_list(self):
        for name, count in PAGES.items():
            with self.subTest(name):
                self.assertNotIn(".confirmationDialog(", src(name))
                self.assertEqual(src(name).count(".cheinActions("), count)

    def test_no_file_of_the_lane_calls_the_dialog_itself(self):
        for lane in ("L15Account", "L01Frame", "L03RoamLive", "L04Passport", "L05Journey"):
            for path in (ROOT / lane).glob("*.swift"):
                self.assertNotIn(".confirmationDialog(", path.read_text(encoding="utf-8"), path.name)

    def test_titles_choices_and_roles_stay(self):
        place = src("L03RoamLive/PlaceCardSheet.swift")
        self.assertIn("typeSize.isAccessibilitySize ? PlaceCardText.routeMenu.text(lang) : nil", place)
        self.assertLess(place.index("CheinPopupAction(PlaceCardText.appleMaps"), place.index("CheinPopupAction(PlaceCardText.amap"))
        self.assertIn('["父母", "祖父母", "其他法定监护人"].map', src("L15Account/MinorScreens.swift"))
        settings = src("L15Account/SettingsScreen.swift")
        self.assertLess(settings.index("{ choose(.zh) }"), settings.index("{ choose(.en) }"))
        cert = src("L05Journey/QuestCertView.swift")
        self.assertIn("message: QuestCertCopy.onlyYou.text(lang)", cert)
        self.assertIn("message: QuestCertCopy.removeDetail.text(lang)", cert)
        self.assertIn("CheinPopupAction(QuestCertCopy.remove.text(lang), role: .destructive) { remove(card) }", cert)

    def test_the_data_of_a_dialog_outlives_it(self):
        """The choice runs after the list has closed, so closing may not clear what the choice is about."""
        devices = src("L15Account/SignedInDevicesScreen.swift")
        self.assertIn("isPresented: $askShown", devices)
        self.assertNotIn("ask = nil", devices)
        cert = src("L05Journey/QuestCertView.swift")
        self.assertIn("isPresented: $askShown", cert)
        # Only another account clears it, and closes the list with it.
        self.assertEqual(len(re.findall(r"askShown = false\n\s*asking = nil", cert)), 1)
        self.assertEqual(cert.count("asking = nil"), 1)


if __name__ == "__main__":
    unittest.main()
