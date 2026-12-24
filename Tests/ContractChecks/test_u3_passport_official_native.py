"""ui-3 standard (12-23): the passport 官方活动 opens the native pages, never the old mini-program screens.

One open event: `official-detail` with its id (L11 live read). Otherwise the 官方活动 list `activity-list`
(HTML home-search/zzz-a1-1219f.js :227-239).
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / 'App/PlayerGapViews.swift'


class PassportOfficialNativeTests(unittest.TestCase):
    def test_entry_uses_native_pages(self):
        src = SRC.read_text(encoding='utf-8')
        entry = src.split('@MainActor struct RoamPassportOfficialEventEntry: View {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('CheinRoutedPage(id: "official-detail", params: ["id": String(id)])', entry)
        self.assertIn('CheinRoutedPage(id: "activity-list")', entry)
        self.assertNotIn('MPReviewedPageScreen', entry)
        self.assertNotIn('RoamOfficialTasksDestination', entry)
        self.assertIn('import CheinRoute', src)


if __name__ == '__main__':
    unittest.main()
