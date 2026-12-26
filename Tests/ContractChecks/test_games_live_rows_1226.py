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


    def test_the_unused_background_music_is_gone(self):
        self.assertFalse((ROOT / 'App/PlayBackgroundMusic.swift').exists())
        self.assertNotIn('PlayBackgroundMusic', read('Questify.xcodeproj/project.pbxproj'))
        self.assertNotIn('"playTools.pref.bgm"', read('Resources/Localizable.xcstrings'))
        gone = ('PlayBackgroundMusic', 'PlayThemeMusicKey', 'bgmEnabled', 'musicBinding', 'showsMusic', 'AVPlayerLooper')
        for path in sorted((ROOT / 'App').rglob('*.swift')):
            source = path.read_text(encoding='utf-8')
            for word in gone:
                self.assertNotIn(word, source, path.name)
        sheets = read('CheinUI/Sources/L19Games/L19Sheets.swift')
        for word in ('toggleMusic', 'toggleAmbient', 'L19Copy.music', 'themeSong'):
            self.assertNotIn(word, sheets)

    def test_media_the_player_starts_is_kept(self):
        # The voice preference and the story narrator lived in the removed file.
        self.assertIn('App/PlaySoundSettings.swift', read('Questify.xcodeproj/project.pbxproj'))
        sound = read('App/PlaySoundSettings.swift')
        self.assertIn('final class PlaySoundSettings', sound)
        self.assertIn('final class PlayStoryNarrator', sound)
        # A line being read still lowers the chapter clip.
        self.assertIn('duck: { [weak self] in self?.ducked = $0 }', sound)
        self.assertIn('ducked: narrator?.ducked ?? false', read('App/ChapterStoryView.swift'))
        # The chapter film keeps its approved-host rule, its muted start and its stop on leaving.
        film = read('App/ChapterVideoCover.swift')
        for line in ('private static func playableURL(', 'approvedHosts.contains(host)', 'next.isMuted = true',
                     'player?.isMuted = muted', '.onDisappear { player?.pause() }'):
            self.assertIn(line, film)
        # The chapter recording still stops when its row leaves the page.
        self.assertIn('.onDisappear { review = false; model.dispose() }', read('App/PlatformConsumerViews.swift'))


if __name__ == '__main__':
    unittest.main()
