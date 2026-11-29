"""mp-nav r3: a link to the 发布 tab root (MP switchTab `pages/template/index`) selects the 发布 tab like the other
tab roots, instead of pushing the older template browser. Source guards only."""
from pathlib import Path
import unittest
R = Path(__file__).resolve().parents[2]


class PublishTabLinkHandoffTests(unittest.TestCase):
    def setUp(self):
        self.s = (R / 'App/MPReviewedPageScreen.swift').read_text()

    def test_template_index_hands_off_to_the_publish_tab_first(self):
        handoff = self.s.index('case "pages/template/index" where rootTabSwitch.isAvailable:')
        self.assertIn('rootTabSwitch(.publish)', self.s[handoff:handoff + 400])
        fallback = self.s.index('case "pages/template/index", "pages/templatedetail2/templatedetail2":')
        self.assertLess(handoff, fallback)

    def test_every_tab_root_hands_off(self):
        for tab in ('.home', '.publish', '.mine', '.roam'):
            self.assertIn('rootTabSwitch(%s)' % tab, self.s)

    def test_tab_root_map_still_names_template_index(self):
        self.assertIn('"pages/template/index": .publish', (R / 'App/MPParityDeepLinkEntry.swift').read_text())


if __name__ == '__main__':
    unittest.main()
