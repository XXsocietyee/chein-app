"""games-w6: the tools of a play compared with the mini-program. A team's run has its own bag, the page says what the team
does, and each row stands under the mini-program's condition. Source checks only."""
from pathlib import Path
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


class GamesW6Tools(unittest.TestCase):
    def setUp(self):
        self.tools = read('App/PlayLiveTools.swift')
        self.bag = read('App/PlayTeamBackpackView.swift')
        self.team = read('App/PlayLiveTeamTools.swift')

    def test_the_team_bag_does_not_wait_for_a_team_id_in_play_nodes(self):
        self.assertIn('(snapshot.result.teamID ?? 0) > 0 || exchange.teamBag != nil', func(self.tools, 'look'))
        self.assertIn('if exchange.teamBag != nil { return true }', self.tools.split('var hasTeamBackpack: Bool {', 1)[1].split('\n    }\n', 1)[0])
        self.assertIn('PlayTeamBackpackView(model: $0, page: run.exchange.team,', func(self.tools, 'teamBackpackPage'))

    def test_the_team_page_holds_status_items_tasks_and_clues_once(self):
        view = struct(self.bag, 'PlayTeamBackpackView')
        order = [view.index(word) for word in ('part: .status)', 'itemRows }', 'part: .workAndClues)')]
        self.assertEqual(order, sorted(order))
        body = struct(self.bag, 'PlayTeamBackpackSections')
        for word in ('if part == .all { things(snapshot.backpack) }', 'if part == .all { tradeSection(snapshot) }'):
            self.assertIn(word, body)

    def test_the_team_bag_is_read_again_after_an_action_and_on_return(self):
        view = struct(self.bag, 'PlayTeamBackpackView')
        self.assertIn('{ await readAll() }', func(view, 'perform'))
        both = func(view, 'readAll')
        self.assertIn('await model.reload()', both)
        self.assertIn('await page?.reload(runtimeGap)', both)
        self.assertIn('if phase == .active, !model.busy { Task { await model.reload() } }', view)

    def test_no_team_command_was_added(self):
        for word in ('QUEST_START', 'QUEST_RESOLVE', 'TRADE_OPEN', 'TRADE_CONFIRM', 'TEAM_EXIT', 'ZERO_HP_SYNC', 'postJSON'):
            self.assertNotIn(word, self.bag, word)

    def test_team_news_waits_until_the_page_is_free(self):
        notice = read('CheinUI/Sources/L19Games/L19TeamNotice.swift')
        walk = read('CheinUI/Sources/L19Games/L19WalkNotice.swift')
        for word in ('model.liveStop == nil', 'model.liveChapter == nil', 'model.sheet == nil', 'model.dialog == nil', 'model.seal == nil',
                     'model.pushes.isEmpty', 'model.outcome == nil'):
            self.assertIn(word, notice, word)
            self.assertIn(word, walk, word)
        self.assertIn('.modifier(L19TeamNotices(covered: isPresented))', read('CheinUI/Sources/L19Games/L19LiveTools.swift'))
        visit = struct(self.team, 'PlayLiveTeamVisit')
        self.assertIn('.onChange(of: model.lead, initial: true)', visit)
        self.assertIn('L19TeamBoard.shared.clear()', visit.split('closed: {', 1)[1])

    def test_rows_follow_the_mini_programs_conditions(self):
        self.assertIn('gameplayMode != .freeExploration', func(self.tools, 'leaderboardTool'))
        self.assertIn('PlayLiveTeamWords.waiting(run.runtime?.lead?.skipRequests.count ?? 0)', func(self.tools, 'leadTool'))
        self.assertIn('!thoughts.isEmpty else { return nil }', func(read('App/PlayLiveStoryTools.swift'), 'thoughtsTool'))


if __name__ == '__main__':
    unittest.main()
