"""The journal, entry code and cast rows of the live play page's tools. Source checks only."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class LiveToolRows(unittest.TestCase):
    def setUp(self):
        self.rows = read('App/PlayLiveStoryTools.swift')
        self.sheet = read('CheinUI/Sources/L19Games/L19LiveTools.swift')

    def test_the_code_row_needs_the_plays_own_registration(self):
        self.assertIn('$0.id != .entryCode || registration != nil', self.sheet)
        self.assertIn('L19LiveTools.tools(scope, registration: registration)', read('CheinUI/Sources/L19Games/L19LivePlayParts.swift'))

    def test_a_row_exists_only_with_something_behind_it(self):
        self.assertIn('!config.cast.isEmpty else { return nil }', self.rows)

    def test_no_music_starts_by_itself_and_no_switch_offers_it(self):
        # Owner decision 57: no background-music switch, and sound only starts from the player's own tap.
        for path in ('App/PlayLiveStoryTools.swift', 'App/PlayLiveTools.swift', 'App/CheinDataL19GamesLive.swift',
                     'CheinUI/Sources/L19Games/L19LiveTools.swift'):
            source = read(path)
            for word in ('背景音乐', 'PlayBackgroundMusic', 'PlaySoundSettings'):
                self.assertNotIn(word, source, path)


    def test_no_play_page_starts_a_track(self):
        for path in ('App/PlayExperienceView.swift', 'App/PlayAdvancedView.swift', 'App/ChapterStoryView.swift'):
            source = read(path)
            self.assertNotIn('.startTheme(', source, path)
            self.assertNotIn('.syncStation(', source, path)


if __name__ == '__main__':
    unittest.main()
