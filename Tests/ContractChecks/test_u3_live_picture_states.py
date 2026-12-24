"""ui-3 standard (12-23): pictures show the page a player sees.

`<page>@live*` host states draw the live view (`L11LiveDetailRoot`, the L12 participation screens on their live path)
with scripted answers. The samples are DEBUG only and never reach Release; each state is listed in host-states.txt.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L11 = ROOT / 'CheinUI/Sources/L11Checkout'
L12 = ROOT / 'CheinUI/Sources/L12Passes'


def code(path):
    return path.read_text(encoding='utf-8')


class LivePictureStatesTests(unittest.TestCase):
    def test_samples_are_debug_only(self):
        for path in (L11 / 'L11LiveSample.swift', L12 / 'L12LiveSample.swift'):
            src = code(path).strip()
            self.assertTrue(src.startswith('#if DEBUG'), path.name)
            self.assertTrue(src.endswith('#endif'), path.name)
            self.assertEqual(src.count('#if DEBUG'), 1, path.name)

    def test_roots_reach_samples_only_in_debug(self):
        catalog = code(L11 / 'Catalog.swift')
        self.assertIn('#if DEBUG\n        if L11LiveSample.handles(pageID, state) {', catalog)
        data = code(L12 / 'L12PassesData.swift')
        self.assertIn('#if DEBUG\n        // CheinHost pictures of the live participation pages (`L12LiveSample`); nil everywhere else.\n'
                      '        if let sample = L12LiveSample.data { return sample }\n        #endif', data)
        self.assertIn('#if DEBUG\n        let _ = L12LiveSample.use(pageID: pageID, state: state)\n        #endif', code(L12 / 'Catalog.swift'))

    def test_host_states_list_the_live_states(self):
        l11 = code(L11 / 'host-states.txt').split()
        for state in ('activity-detail@live', 'activity-detail@live-ended', 'official-detail@live', 'official-detail@live-joined'):
            self.assertIn(state, l11)
        l12 = code(L12 / 'host-states.txt').split()
        for state in ('participation-list@live', 'participation-detail@live', 'market-membership@owned'):
            self.assertIn(state, l12)


    def test_owned_membership_sample_has_no_plans(self):
        sample = code(L12 / 'L12LiveSample.swift')
        self.assertIn('(pageID == "market-membership" && state == "owned")', sample)
        self.assertIn('daysRemaining: 19, libraryCount: 12, plans: [], purchasesEnabled: false))', sample)


if __name__ == '__main__':
    unittest.main()
