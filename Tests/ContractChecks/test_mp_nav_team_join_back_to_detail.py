"""mp-nav r3 (30): team detail › 加入队伍 › joined › 查看队伍 goes back to that detail (MP join.js goDetail navigateBack)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class TeamJoinBackToDetailTests(unittest.TestCase):
    def test_detail_join_route_marks_the_pushed_invitation(self):
        source = read('App/TeamHomeView.swift')
        self.assertIn('makeCoordinator: makeCoordinator, onLogin: onLogin,\n'
                      '                                           returnsToTeamDetail: true)', source)
        self.assertIn('self.returnsToTeamDetail = returnsToTeamDetail', source)

    def test_open_team_pops_instead_of_stacking_a_second_detail(self):
        source = read('App/TeamHomeView.swift')
        back = source.index('if returnsToTeamDetail, model.coordinator.postJoinDetailID != nil || detail.joined == true {')
        push = source.index('else if let teamID = model.coordinator.postJoinDetailID {')
        self.assertLess(back, push)
        self.assertIn('Button { dismiss() } label: { Text("team.page.openTeam")', source[back:push])

    def test_link_and_door_entries_keep_the_push(self):
        # MP redirectTo detail when the page under join is not a team detail.
        for path in ['App/NativeEntryLandingView.swift', 'App/NativeNavigationCompletionViews.swift']:
            self.assertNotIn('returnsToTeamDetail', read(path), path)


if __name__ == '__main__':
    unittest.main()
