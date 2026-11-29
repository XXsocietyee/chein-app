"""mp-nav r3 row (24): roam source / quote links open the cited page.

The MP copies these URLs (`copyEntrySource`, `copyPaceSource`, `onPoiQuote`) only because a mini program cannot open
other sites. The app opens the https page (as the place card's 资料来源 row already did) and keeps copy as the
secondary action (button / context menu), so a tap on 来源 N or a quote is no longer a silent clipboard write."""
import json
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
NOTE = (W / 'App/NativeR2/MapHome/RoamMapHomePlaceNote.swift').read_text()
EXTRAS = (W / 'App/RoamNearbyParityExtras.swift').read_text()
STRINGS = json.loads((W / 'Resources/Localizable.xcstrings').read_text())['strings']


class SourceLinksOpenTests(unittest.TestCase):
    def test_place_note_source_opens_and_copies(self):
        self.assertIn('Link(destination: url)', NOTE)
        self.assertIn('Text("roam.placeNote.openHint")', NOTE)
        self.assertIn('Text("roam.placeNote.copyLink")', NOTE)

    def test_quote_card_opens_with_copy_in_menu(self):
        self.assertIn('Link(destination: url) { card }', EXTRAS)
        self.assertIn('.contextMenu {', EXTRAS)
        self.assertNotIn('c.t("复制原文链接：", "Copy source link: ")', EXTRAS)

    def test_new_keys_have_both_languages(self):
        for key in ('roam.placeNote.openHint', 'roam.placeNote.copyLink'):
            self.assertEqual({'en', 'zh-Hans'}, set(STRINGS[key]['localizations']))


if __name__ == '__main__':
    unittest.main()
