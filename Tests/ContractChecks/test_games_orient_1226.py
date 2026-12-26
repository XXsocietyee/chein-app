"""games-1226 F: the city orientation pages (run map, stop sheet, hint sheet, team lobby, result) follow the page standard.

Source checks only. The Swift test CityOrientationPlaceFactsTests covers whose words a refused arrival shows.
"""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]
FOLDER = ROOT / 'App/NativeR2/CityOrientation'


def read(name):
    return (FOLDER / f'CityOrientation{name}.swift').read_text()


class OrientPageStandard(unittest.TestCase):
    def test_a_lost_signal_ends_the_wait_and_clears_the_old_distance(self):
        observer = read('LocationObserver')
        self.assertIn('@Published private(set) var signalLost = false', observer)
        self.assertIn('if acquired { watchSignal() } else { detach() }', observer)
        self.assertIn('fix = next\n            watchSignal()', observer)
        self.assertIn('.seconds(PlayLocationFreshness.staleAfter + 1)', observer)
        punch = read('PunchSheet')
        self.assertIn('if access == .denied || (!held && (access != .granted || revoked)) {', punch)
        self.assertIn('scans ? "nativeR2.city.lock.locationOff" : "nativeR2.city.lock.locationOffNoCode"', punch)
        self.assertIn('signalLost ? "nativeR2.city.lock.noSignal"', punch)
        self.assertIn('location.signalLost ? Text("nativeR2.city.lock.noSignal")', read('RunView'))

    def test_stop_sheet_has_no_dead_end(self):
        punch = read('PunchSheet')
        self.assertIn('Text("playArrival.unavailable")\n            refreshButton', punch)
        self.assertIn('PlayExperienceIssueView(issue: issue)\n                                    refreshButton', punch)
        self.assertLess(punch.index('} else if model.snapshot == nil {'), punch.index('"nativeR2.city.punch.missing"'))
        self.assertIn('if scanArrives { Label("nativeR2.city.punch.scan"', punch)

    def test_no_internal_number_and_no_chinese_reason_in_english(self):
        for name in ('PunchSheet', 'RunView'):
            source = read(name)
            self.assertNotIn('"#\\(', source)
            self.assertNotIn('snapshot.lockReason(node),', source)
        self.assertIn('isChinese(locale) ? sentence(fromServer) : nil', read('PunchSheet'))
        self.assertIn('CityOrientationServerLine.rejection(rejection, locale: locale)', read('PunchSheet'))

    def test_largest_text_is_not_cut(self):
        punch = read('PunchSheet')
        self.assertIn('if typeSize.isAccessibilitySize { bottomActions }', punch)
        self.assertIn('if !typeSize.isAccessibilitySize { bottomActions }', punch)
        self.assertIn('(stacked ? AnyLayout(VStackLayout(', punch)

    def test_map_stops_are_spoken_with_their_state(self):
        run = read('RunView')
        self.assertIn('.accessibilityChildren { spokenStops }', run)
        spoken = run.split('private var spokenStops: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('onPunch(stop.id)', spoken)
        self.assertIn('stop.state.labelKey', spoken)

    def test_the_run_map_offers_no_empty_menu_and_reports_a_map_app_that_did_not_open(self):
        run = read('RunView')
        self.assertIn('if !teammates.isEmpty, followable.isEmpty {', run)
        self.assertIn('model.state == .launchFailed', run)
        self.assertIn('model.copySelectedAddress()', run)

    def test_failed_hint_read_shows_the_retry_not_the_task_page(self):
        self.assertIn('current.enabled || current.readFailed', read('HintSheet'))

    def test_a_failed_team_read_is_not_no_team(self):
        lobby = read('TeamLobbyView')
        self.assertLess(lobby.index('!model.coordinator.hasCurrentTeamsRead || myTeam != nil'),
                        lobby.index('"nativeR2.city.lobby.noTeam"'))
        self.assertIn('ContentUnavailableView.search(text: query)', lobby)
        refused = lobby.split('} else if refused {', 1)[1].split('} else if', 1)[0]
        self.assertIn('"g8jj.team.refused", tableName: G8JJ.table', refused)
        self.assertNotIn('etry', refused)
        self.assertLess(lobby.index('} else if refused {'), lobby.index('"nativeR2.city.lobby.failed"'))

    def test_result_page_retry_and_medal_share(self):
        finish = read('FinishSummaryView')
        self.assertIn('if model.leaderboardUnavailable, !loadingBoard { Label("action.retry"', finish)
        self.assertIn('Text(verbatim: " " + medal.name)', finish)

    def test_copy(self):
        strings = json.loads((ROOT / 'Resources/Localizable.xcstrings').read_text())['strings']

        def value(key, lang):
            return strings[key]['localizations'][lang]['stringUnit']['value']
        self.assertEqual(value('nativeR2.city.lock.noSignal', 'zh-Hans'), '暂时无法定位')
        self.assertEqual(value('orientLobby.failed', 'en'), 'Couldn’t load · Tap to retry')
        self.assertNotIn('点击', value('nativeR2.city.punch.photos %lld', 'zh-Hans'))
        self.assertNotIn('nativeR2.city.lobby.joinFooter', strings)


if __name__ == '__main__':
    unittest.main()
