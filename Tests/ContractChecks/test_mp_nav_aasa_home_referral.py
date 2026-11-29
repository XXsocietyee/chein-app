"""mp-nav r3 (16): the AASA claims /pages/index/index only with an inviter or scene query (MP invite card, home QR); the bare tab root stays the site home."""
from pathlib import Path
import json
import unittest
R = Path(__file__).resolve().parents[2]


class AASAHomeReferralTests(unittest.TestCase):
    def components(self, name):
        d = json.loads((R / 'docs/release' / name).read_text())
        return d['applinks']['details'][0]['components']

    def test_both_files_claim_only_the_query_forms(self):
        for name in ('aasa.json', 'aasa-template.json'):
            home = [c for c in self.components(name) if c.get('/') == '/pages/index/index']
            self.assertEqual(sorted(list(c.get('?', {}).keys()) for c in home), [['inviter'], ['scene']], name)
            for c in home:
                self.assertEqual(list(c['?'].values()), ['?*'], name)

    def test_the_app_invite_share_is_that_form_and_the_parser_reads_it(self):
        self.assertIn('public static let page = "pages/index/index"', (R / 'Core/ClubShareLink.swift').read_text())
        self.assertIn('"?inviter=" + userID', (R / 'Core/ClubShareLink.swift').read_text())
        self.assertIn('pages/index/index?inviter=7", "Home tab"', (R / 'Core/InboundLinkCatalogPages.swift').read_text())


if __name__ == '__main__':
    unittest.main()
