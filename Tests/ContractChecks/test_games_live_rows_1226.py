"""The journal, entry code, cast and music rows of the live play page's tools. Source checks only."""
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
        music = self.rows.split('func musicTool(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('PlayBackgroundMusic.playableURL(', music)

    def test_the_music_lives_with_the_run_and_goes_down_under_a_recording(self):
        host = self.rows.split('struct PlayLiveMusicHost', 1)[1]
        self.assertNotIn('.onDisappear', host)
        self.assertIn('L19NarrationSound.changed =', host)
        self.assertIn('PlayBackgroundMusic.shared.resume(owner: lifetime.id)', host)
        self.assertIn('PlayLiveMusicHost(session: session, scope: core)', read('App/CheinDataL19GamesLive.swift'))
        self.assertIn('base.l19SetTool(scope: scope, tool: tool, on: on)', read('App/CheinUsageLive.swift'))


if __name__ == '__main__':
    unittest.main()
