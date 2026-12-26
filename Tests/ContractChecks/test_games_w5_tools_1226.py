"""games-w5: the words of the live play's tools. A row and the page it opens carry the same title, no page is empty
or shows a technical text, and side by side rows stand one under the other at the largest text sizes. Source checks only."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


def struct(source, name):
    start = source.index('struct ' + name)
    return source[start:source.index('\n}\n', start)]


class GamesW5Tools(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        cls.store = json.loads(read('Resources/PlayStoreDay.xcstrings'))['strings']

    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')
        self.team = read('App/PlayLiveTeamTools.swift')
        self.story = read('App/PlayLiveStoryTools.swift')

    def words(self, key, table=None):
        value = (table or self.strings)[key]['localizations']
        return value['zh-Hans']['stringUnit']['value'], value['en']['stringUnit']['value']

    def test_a_row_and_its_page_share_the_title(self):
        self.assertIn('title: PlayLiveRunWords.action(phase)', func(self.tools, 'runTool'))
        self.assertIn('PlayLiveRunWords.title(phase).text(lang)', struct(self.tools, 'PlayLiveRunPage'))
        self.assertIn(': action(phase)', func(self.tools, 'title'))
        self.assertIn('title: PlayLiveTeamWords.lead,', func(self.tools, 'leadTool'))
        self.assertIn('PlayLiveTeamWords.lead.text(lang)', struct(self.team, 'PlayLiveLeadPage'))
        self.assertIn('hasPlayerGame ? "playx.player.title" : "play.clues.title"', func(self.tools, 'cluesTool'))
        self.assertIn('.cyPageTitle("playx.player.title")', read('App/PlayPlayerAndCircleViews.swift'))
        self.assertIn('.navigationTitle(Text("play.clues.title"))', read('App/PlayInPlayTools.swift'))
        self.assertIn('reopened ? "playTools.cast" : "cast.playbill.title"', struct(read('App/CastViews.swift'), 'CastPlaybillView'))
        for key, row in {'playTools.cast': 'castTool', 'verificationCode.ticket.title': 'entryCodeTool', 'playTools.journal': 'journalTool'}.items():
            self.assertIn('CheinCopy(zh: "%s", en: "%s")' % self.words(key), func(self.story, row), key)

    def test_the_words_are_plain(self):
        self.assertEqual(self.words('playx.os.title'), ('新生活总结', 'Lifestyle summary'))
        self.assertEqual(self.words('playx.player.title'), ('本局线索', 'Clues'))
        for key in ['verificationCode.ticket.title', 'verificationCode.phase.unavailable', 'verificationCode.phase.invalid']:
            zh, en = self.words(key)
            self.assertNotRegex(en, r'(?i)\bpass\b|service', key)
            self.assertNotRegex(zh, '通行证|服务', key)
        for key in self.store:
            if key.startswith('playStoreDay.') and '.fixture.' not in key:
                zh, en = self.words(key, self.store)
                self.assertNotRegex(zh, '接通|此连接', key)
                self.assertNotRegex(en, r'(?i)not yet connected|yet connected|this connection|\bstation\b', key)

    def test_no_page_is_left_empty(self):
        cast = struct(self.story, 'PlayLiveCastPage')
        self.assertIn('play.live.cast.none', cast.split('} else {', 1)[1])
        trail = struct(self.team, 'PlayLiveTrailPage')
        self.assertIn('play.live.trail.none', trail)
        self.assertNotIn('playMode.unavailable', trail)

    def test_reload_reads_the_play_again(self):
        sheet = read('CheinUI/Sources/L19Games/L19LiveTools.swift')
        page = struct(sheet, 'L19LiveToolPage')
        self.assertIn('await model.loadLivePlay(keepsPage: true)', func(page + '\n}\n', 'reload'))
        self.assertIn('enabled: !reading', page)
        self.assertIn('.environmentObject(model)', struct(sheet, 'L19LiveToolsPresentation'))

    def test_rows_stack_at_the_largest_text(self):
        for source, name in [('App/CastViews.swift', 'row(_ name: Text'),
                             ('App/MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift', 'rowLabel(_ row: PlayJournalRow')]:
            text = read(source)
            row = text[text.index('func ' + name):]
            self.assertIn('AnyLayout(VStackLayout(alignment: .leading', row[:row.index('\n    }\n')], name)


if __name__ == '__main__':
    unittest.main()
