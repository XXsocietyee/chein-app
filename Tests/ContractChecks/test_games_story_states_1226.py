"""games-w4 job 5: story choice, chapter picture, narration and story tools in their slow, failed and restarted states.

Source checks only; no Swift is compiled or run.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
GAMES = 'CheinUI/Sources/L19Games/'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


class GamesStoryStates1226(unittest.TestCase):
    def setUp(self):
        self.fork = read(GAMES + 'L19StoryFork.swift')
        self.page = read(GAMES + 'L19ChapterPage.swift')
        self.narration = read(GAMES + 'L19Narration.swift')
        self.story = read('App/PlayLiveStoryTools.swift')

    def test_the_card_stays_busy_until_the_next_step_is_read(self):
        settle = self.fork.split('private func settle(', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('Task {', settle)
        self.assertEqual(settle.count('await reload()'), 3)
        self.assertLess(settle.rindex('await reload()'), settle.index('busy = false'))
        self.assertEqual(self.fork.count('await settle(await data.l19'), 2)

    def test_a_refusal_is_in_the_page_language(self):
        rule = func(self.fork, 'refusal')
        self.assertIn('if lang != .en, !message.isEmpty { return message }', rule)
        self.assertIn('locked ? L19StoryForkCopy.refusedLocked : L19StoryForkCopy.refused', rule)
        self.assertNotIn('L19StoryForkCopy.refused.text(lang) : message', self.fork)

    def test_a_long_title_scrolls_at_the_largest_text(self):
        card = self.fork.split('private func card(scrolls: Bool)', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('scrolls && typeSize.isAccessibilitySize', card)
        self.assertIn('header(titled: !titleScrolls)', card)
        self.assertIn('if titleScrolls { titleText }', card)

    def test_chapter_pictures_show_a_stand_in_when_they_fail(self):
        self.assertNotIn('CheinAsyncImage(', self.page)
        self.assertEqual(self.page.count('CheinRemotePicture(url: url'), 2)
        self.assertNotIn('L19ChapterPage.swift', read('Tests/ContractChecks/plain-async-image-baseline.json'))

    def test_a_broken_recording_goes_on_where_it_stopped(self):
        play = func(self.narration, 'play')
        self.assertLess(play.index('let place = position'), play.index('discardPlayer()'))
        self.assertLess(play.index('discardPlayer()'), play.index('position = place'))
        self.assertLess(play.index('position = place'), play.index('if fresh, position > 0'))

    def test_a_slow_recording_says_so_and_can_be_paused(self):
        self.assertIn('player?.timeControlStatus == .waitingToPlayAtSpecifiedRate', self.narration)
        for name in ['pause', 'fail', 'discardPlayer']:
            self.assertIn('waiting = false', func(self.narration, name), name)
        self.assertIn('if player.waiting {\n            ProgressView()', self.narration)
        self.assertIn('Button(action: player.toggle)', self.narration)

    def test_another_run_asks_the_story_tools_again(self):
        look = func(self.story, 'look')
        self.assertIn('?.snapshot?.route?.sessionID', look)
        for ask in ['another || player.projection == nil', 'another || !hasCasebook', 'another || !hasRewards']:
            self.assertIn(ask, look)
        self.assertIn('if another { tasksOutdated = true }', look)
        self.assertIn('!hasTasks || tasksOutdated', func(self.story, 'lookTasks'))

    def test_chapter_choices_are_still_not_sent(self):
        """Owner decision D8: the cast routes, run/branch among them, stay off. No page of this job sends them."""
        self.assertIn('productionEnabled: Set<CastCapability> = []', read('Core/CastService.swift'))
        for source in [self.fork, self.page, self.narration, self.story]:
            self.assertNotIn('run/branch', source)


if __name__ == '__main__':
    unittest.main()
