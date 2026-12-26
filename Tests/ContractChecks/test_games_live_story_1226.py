"""games-1226: clues, casebook, tasks and stop rewards on the live play page's tools menu.

Each page is the app's existing view on the coordinator the session already makes, a row stands only after the server
showed that the run has the thing, and journey reads stay behind the app's own switch.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def func(source, name):
    start = source.index('func ' + name + '(')
    return source[start:source.index('\n    }\n', start)]


class GamesLiveStory1226(unittest.TestCase):
    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')
        self.story = read('App/PlayLiveStoryTools.swift')

    def test_the_pages_are_the_existing_views(self):
        for view, home in {'PlayPlayerSessionView': 'App/PlayPlayerAndCircleViews.swift',
                           'JourneyNarrativeView': 'App/JourneyNarrativeView.swift'}.items():
            self.assertIn('struct ' + view, read(home), view)
            self.assertNotIn('struct ' + view, self.story, view)
        self.assertIn('PlayPlayerSessionView(model: player, deviceModel: device)', self.story)
        for page in ['casebookPage', 'journeyRewardsPage']:
            self.assertIn('JourneyNarrativeView(model: $0', func(self.story, page), page)
        self.assertIn('nodeNames: names', func(self.story, 'journeyRewardsPage'))

    def test_the_coordinators_are_those_of_the_full_play_page(self):
        page = read('App/SessionPlayRuntimeView.swift')
        look = func(self.story, 'look')
        self.assertIn('session.playPlayer(scope: scope)', page)
        self.assertIn('session.playPlayer(scope: scope)', look)
        self.assertIn('session.journeyNarrative(scope: scope, topicID:', page)
        for query in ['.casebook', '.backpack']:
            self.assertIn('session.journeyNarrative(scope: scope, topicID: topicID, query: %s)' % query, look)

    def test_a_row_stands_only_when_the_run_has_it(self):
        clues = func(self.tools, 'cluesTool')
        self.assertLess(clues.index('if run.story.hasPlayerGame { return row }'),
                        clues.index('guard !clues.isEmpty || !evidence.isEmpty else { return nil }'))
        self.assertIn('run.story.hasCasebook else { return nil }', func(self.story, 'casebookTool'))
        self.assertIn('run.story.hasRewards else { return nil }', func(self.story, 'journeyRewardsTool'))
        self.assertIn('guard run.story.hasTasks, run.backpack?.displayedBackpack?.sessionID != nil', func(self.story, 'storyTasksTool'))
        self.assertIn('raw["scope"].text != "TEAM"', func(self.story, 'lookTasks'))

    def test_one_clues_row_and_the_clue_book_only_with_something_in_it(self):
        self.assertEqual((self.tools + self.story).count('L19LiveTool(id: .clues,'), 1)
        self.assertIn('book: clues.isEmpty && evidence.isEmpty ? nil : book', func(self.tools, 'cluesPage'))
        self.assertIn('NavigationLink { book } label: { Text("play.clues.title") }', self.story)

    def test_the_tasks_page_is_the_backpack_at_its_tasks_tab(self):
        page = func(self.tools, 'page')
        self.assertIn('case .backpack: page = backpackPage(session, run, tab: .items)', page)
        self.assertIn('case .storyTasks: page = backpackPage(session, run, tab: .game)', page)
        self.assertIn('@State var tab = Tab.items\n', read('App/PlayThemeBackpackView.swift'))

    def test_no_request_is_written_here(self):
        for word in ['"api/', 'URLRequest', 'PlayPlayerCommand(', 'makeAudio', 'journeyReads:']:
            self.assertNotIn(word, self.story, word)


if __name__ == '__main__':
    unittest.main()
