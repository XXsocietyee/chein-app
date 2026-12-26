"""Games wave 5, job 5: the play page's stop sheet and its hints (source checks, no Swift run)."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def words(key):
    entry = json.loads(read('Resources/Localizable.xcstrings'))['strings'][key]['localizations']
    return entry['zh-Hans']['stringUnit']['value'], entry['en']['stringUnit']['value']


class StopSheet(unittest.TestCase):
    def setUp(self):
        self.page = read('CheinUI/Sources/L19Games/L19LivePlay.swift')
        self.sheet = self.page.split('struct L19LiveStopSheet: View {', 1)[1].split('\nstruct L19LiveKitSheet', 1)[0]
        self.parts = read('CheinUI/Sources/L19Games/L19LivePlayParts.swift')

    def test_navigation_stands_between_the_story_and_the_arrival(self):
        order = [self.sheet.index(text) for text in ('L19Text(text: station.story)', 'L19LiveNavButton(place: station.place)', '                    actions(station)')]
        self.assertEqual(order, sorted(order))
        self.assertIn('if station.awaitsWalk, station.place != nil || sampleNavigates {', self.sheet)
        self.assertIn('var awaitsWalk: Bool { !done && !locked && !closed && !arrived }', self.parts)
        self.assertIn('L19GameMaps.openInAppleMaps(place)', self.parts)

    def test_only_a_sample_draws_it_without_a_place(self):
        self.assertIn('var sampleNavigates = false', self.sheet)
        self.assertIn('sampleNavigates: sampleMap != nil', self.page)

    def test_server_words_never_reach_an_english_page(self):
        self.assertIn('lang == .en || sent.isEmpty ? own.text(lang) : sent', self.parts)
        self.assertEqual(self.page.count('L19LiveCopy.serverLine('), 3)
        self.assertNotIn(': message, tone', self.page)
        self.assertNotIn(': station.closedReason', self.page)


class HintSheet(unittest.TestCase):
    def test_every_state_has_a_title_and_a_close(self):
        panel = read('App/PlayHelpLadderPanel.swift')
        self.assertIn('CYResizableSheet(kind: .hint, title: Text("playHelp.title"), showsCloseButton: showsClose, onClose: close)', panel)
        page = read('App/PlayLiveStopHelp.swift')
        self.assertIn('showsClose: true, close: close)', page)
        # The city orientation sheet has a Close of its own.
        self.assertIn('var showsClose = false', panel)
        self.assertNotIn('showsClose', read('App/NativeR2/CityOrientation/CityOrientationHintSheet.swift'))
        self.assertIn('CYSheetHeader(title: Text("playHelp.title"), style: .automatic, onClose: close)', page)
        self.assertEqual(len(re.findall(r'\bwaiting \{', page)), 2)

    def test_the_orb_is_grey(self):
        self.assertNotIn('gold', read('App/PlayHelpLadderPanel.swift').lower())

    def test_words(self):
        self.assertEqual(words('playHelp.skip.title')[1], 'Skip this stop')
        self.assertEqual(words('playHelp.skip.consequence')[1], 'This stop scores 0')
        self.assertEqual(words('playHelp.charge.orb %lld'), ('轻点光球充能，当前进度 %lld%%', 'Tap the orb to charge, now %lld%%'))
        self.assertEqual(words('playHelp.receipt.level %lld')[1], 'Level %lld')
        self.assertEqual(words('playkit.issue.open')[1], 'Report a problem with this stop')


if __name__ == '__main__':
    unittest.main()
