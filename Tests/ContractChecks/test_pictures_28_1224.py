"""Faults seen on the pictures of batch 28 (roam, journey, account and play pages)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI/Sources"
L05 = SOURCES / "L05Journey"


def source(name: str) -> str:
    return (L05 / name).read_text(encoding="utf-8")


class ModeTiles(unittest.TestCase):
    """怎么玩: the tiles of one row are equally high, also when only one mode has a detail line."""

    def test_both_pages_use_the_shared_label(self):
        for name in ("JourneyLandingLive.swift", "JourneySeatsLive.swift"):
            self.assertIn("L05LiveModeLabel(mode: mode, modes: modes)", source(name), name)

    def test_the_label_keeps_the_room_of_every_mode(self):
        label = source("JourneyLandingLive.swift").split("struct L05LiveModeLabel: View {", 1)[1].split("\n}\n", 1)[0]
        copies = label.split("ForEach(modes) { other in", 1)[1]
        self.assertRegex(copies, r"lines\(other\)\s*\.hidden\(\)\s*\.accessibilityHidden\(true\)")
        self.assertIn("lines(mode)", copies)


class OneSaveButton(unittest.TestCase):
    """改名 and 圣诞树图鉴: the button of the approved page is in the sheet, so the bar has only Close."""

    def test_no_second_confirm_in_the_bar(self):
        for path in sorted(L05.glob("*.swift")):
            self.assertNotIn("closeAndDone", path.read_text(encoding="utf-8"), path.name)
        chrome = source("Chrome.swift")
        bar = chrome.split("struct L05SheetToolbar: ToolbarContent {", 1)[1].split("\n}\n", 1)[0]
        self.assertIn(".cancellationAction", bar)
        self.assertNotIn(".confirmationAction", bar)
        header = chrome.split("struct L05SheetHeader: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertNotIn("checkmark", header)

    def test_the_sheets_keep_their_own_button(self):
        rename = source("AlbumObjects.swift").split("struct RenameSheet: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertRegex(rename, r'L05AlbPillButton\(title: CheinCopy\(zh: "保存", en: "Save"\), busy: saving\) \{ save\(\) \}')
        book = source("JourneyXmas.swift").split("struct L05XmsBookSheet: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertTrue(re.search(r'CheinCopy\(zh: "好", en: "OK"\)', book))


class OneClose(unittest.TestCase):
    """签到 and the nearby place card closed with the word 关闭 beside sheets that close with the system's ✕."""

    def test_the_kit_close_is_the_system_one(self):
        kit = (SOURCES / "CheinDesign/CheinPaperParts.swift").read_text(encoding="utf-8")
        self.assertIn("CheinSheetCloseButton(title: title, action: action)", kit)
        button = kit.split("private struct CheinSheetCloseButton: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertRegex(button, r"Button\(role: \.close, action: action\)\s*\.accessibilityLabel\(Text\(title\)\)")

    def test_the_place_card_uses_it(self):
        card = (SOURCES / "L03RoamLive/L03NearbySheets.swift").read_text(encoding="utf-8")
        card = card.split("struct L03NearbyPlaceCard: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertIn(".cheinSheetClose(", card)
        self.assertNotIn("ToolbarItem(", card)


class FittedButton(unittest.TestCase):
    """打开设置 on the camera pages: `.fixedSize()` on the full-width button left its title without sides."""

    def test_no_shrunk_full_width_button(self):
        self.assertIn("isFitted ? CheinSpace.side + 6 : 0", (SOURCES / "CheinDesign/CheinComponents.swift").read_text(encoding="utf-8"))
        shrunk = re.compile(r"\bCheinButton\((?:[^\n]*\n){1,5}?\s*\.fixedSize\(\)")
        for path in sorted(SOURCES.rglob("*.swift")):
            self.assertIsNone(shrunk.search(path.read_text(encoding="utf-8")), path.name)
        capture = (SOURCES / "L03RoamLive/L03PlaceCapture.swift").read_text(encoding="utf-8")
        self.assertEqual(capture.count("fitted: true"), 2)

    def test_the_report_sheet_gives_its_reason_once(self):
        sheet = (SOURCES / "L03RoamLive/L03PlaceSafety.swift").read_text(encoding="utf-8")
        self.assertEqual(sheet.count("L03SafetyCopy.pickFirst"), 1)
        self.assertNotIn("disabledReason:", sheet)


class CityPin(unittest.TestCase):
    """首页: the city button shows the drop pin at every usual text size; no needle pin on the roam and city sheets."""

    def test_home_city_button(self):
        home = (SOURCES / "L01Frame/L01HomeA1.swift").read_text(encoding="utf-8")
        self.assertIn("cityLabel(pin: typeSize < .xLarge)", home)
        self.assertNotIn("cityLabel(pin: false)", home)

    def test_drop_pin_on_the_sheets(self):
        for name in ("L01Home.swift", "L01RoamIntroSheets.swift"):
            text = (SOURCES / "L01Frame" / name).read_text(encoding="utf-8")
            self.assertNotIn('"mappin"', text, name)
            self.assertIn("L01APin(", text, name)
        self.assertRegex((SOURCES / "L01Frame/L01RoamMapScreen.swift").read_text(encoding="utf-8"),
                         r'symbol == "mappin" \{\s*L01APin\(style: \.caption\)')


if __name__ == "__main__":
    unittest.main()
