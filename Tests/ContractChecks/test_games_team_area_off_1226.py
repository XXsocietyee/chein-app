"""games-1226: a city orientation run says nothing about teammates' areas while the server has the team area off."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class GamesTeamAreaOff1226(unittest.TestCase):
    def test_the_teammates_section_needs_the_team_area(self):
        source = (ROOT / 'App/NativeR2/CityOrientation/CityOrientationRunView.swift').read_text(encoding='utf-8')
        section = source.split('struct CityOrientationTeammatesSection: View {', 1)[1].split('\n}\n', 1)[0]
        body = section.split('var body: some View {', 1)[1]
        self.assertIn('@Environment(\\.teamTrailOnPage) private var trail', section)
        self.assertLess(body.index('if trail?.model?.state.available == true {'), body.index('Section {'))

    def test_available_is_only_what_the_server_said(self):
        core = (ROOT / 'Core/PlayerGapRoutes.swift').read_text(encoding='utf-8')
        self.assertIn('data["available"].bool == true else { state = .init(); return }', core)


if __name__ == '__main__':
    unittest.main()
