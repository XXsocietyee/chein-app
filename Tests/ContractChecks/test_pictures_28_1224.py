"""Faults seen on the pictures of batch 28 (roam, journey, account and play pages)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L05 = ROOT / "CheinUI/Sources/L05Journey"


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


if __name__ == "__main__":
    unittest.main()
