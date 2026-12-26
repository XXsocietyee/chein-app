"""games wave 4, the lines that connect the parts. Source checks only."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class GamesWave4(unittest.TestCase):
    def test_only_an_arrival_stop_takes_the_arrival_before_its_special_game(self):
        core = read('Core/PlayExperienceCoordinator.swift')
        rule = core.split('private func arrivesFirst(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('node.arrived != true', rule)
        self.assertIn('== .arrive', rule)
        self.assertNotIn('.answer', rule)
        # a new run or account forgets it together with the finished special games
        self.assertEqual(core.count('advancedReadyNodeIDs = []'), core.count('advancedReadyNodeIDs = []; arrivalFirstNodeIDs = []'))
        self.assertIn('"NOT_ARRIVED"', read('App/PlayExperienceView.swift'))

    def test_the_run_map_has_one_source_of_teammates(self):
        page = read('App/PlayExperienceView.swift')
        self.assertEqual(page.count('.modifier(TeamTrailRunMap(model: model, teams: $cityTeams))'), 1)
        self.assertNotIn('cityOrientationTeamsSink', page)

    def test_an_ar_stop_does_not_open_the_plain_camera_by_itself(self):
        self.assertIn('autoOpen: presentation != .inline && !["PLANE", "MARKER"].contains(raw["arMode"].text ?? "")', read('App/NativeR2/Games/CameraKits.swift'))

    def test_no_download_entry_while_its_route_is_closed(self):
        self.assertNotIn('playRecovery.pack.open', read('App/PlayExperienceView.swift'))


if __name__ == '__main__':
    unittest.main()
