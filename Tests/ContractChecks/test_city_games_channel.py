"""Owner 2026-12-22: signed-in players may open the three local city games in TestFlight, not in the App Store build.
Source contracts only; they do not compile Swift or run an archive."""
from pathlib import Path
import plistlib
import re
import subprocess
import unittest

ROOT = Path(__file__).resolve().parents[2]
SETTING = 'QUESTIFY_CITY_GAMES_PREVIEW'


def read(path):
    return (ROOT / path).read_text()


def code(path):
    return re.sub(r'//[^\n]*', '', read(path))


class CityGamesChannel(unittest.TestCase):
    def test_every_config_is_off_except_debug(self):
        on = []
        for path in sorted((ROOT / 'Config').glob('*.xcconfig*')):
            for line in path.read_text().splitlines():
                match = re.match(rf'\s*({SETTING}\S*)\s*=\s*(\S*)', line)
                if match and match.group(2) != 'NO':
                    on.append((path.name, match.group(1), match.group(2)))
        self.assertEqual(on, [('Base.xcconfig', f'{SETTING}[config=Debug]', 'YES')])

    def test_release_pins_it_after_the_include(self):
        lines = read('Config/Release.xcconfig').splitlines()
        include = max(i for i, line in enumerate(lines) if line.startswith('#include'))
        self.assertGreater(lines.index(f'{SETTING} = NO'), include)

    def test_the_app_store_build_leaves_the_game_files_out(self):
        release = read('Config/Release.xcconfig').splitlines()
        self.assertIn('QUESTIFY_LEFT_OUT_GAMES_NO = games', release)
        self.assertIn(f'EXCLUDED_SOURCE_FILE_NAMES = $(inherited) $(QUESTIFY_LEFT_OUT_GAMES_$({SETTING}))', release)
        self.assertFalse([line for line in release if line.startswith('QUESTIFY_LEFT_OUT_GAMES_YES')])
        # Every target list has to pass the xcconfig value on, and the folder has to keep the name that is left out.
        project = read('Questify.xcodeproj/project.pbxproj')
        for value in re.findall(r'"?EXCLUDED_SOURCE_FILE_NAMES"? = "?([^"\n;]*)', project):
            self.assertTrue(value.startswith('$(inherited)'), value[:60])
        self.assertRegex(project, r'"?lastKnownFileType"? = "?folder"?;\s*"?path"? = "?proto/games"?;')
        self.assertIn('"$GAMES_IN_APP" != "$CITY_GAMES_PREVIEW"', read('scripts/release/archive.sh'))

    def test_bundle_key_matches_the_reader(self):
        info = plistlib.loads((ROOT / 'Config/Info.plist').read_bytes())
        self.assertEqual(info['QuestifyCityGamesPreview'], f'$({SETTING})')
        reader = code('CheinUI/Sources/CheinRoute/CheinCityGames.swift')
        self.assertIn('infoKey = "QuestifyCityGamesPreview"', reader)
        self.assertIn('(value as? String) == "YES"', reader)

    def test_a_real_play_never_uses_the_testflight_gate(self):
        model = code('CheinUI/Sources/L19Games/L19Model.swift')
        self.assertIn('var cityGameAllowed: Bool { localGameAllowed || CheinCityGames.previewBuild }', model)
        self.assertIn('var localGameAllowed: Bool { themePreview || CheinData.samplesAllowed || L19FixtureWorld.active }', model)
        self.assertEqual(model.count('cityGameAllowed'), 1, 'play-session must keep using localGameAllowed')

    def test_the_way_in_is_hidden_with_the_games(self):
        about = code('CheinUI/Sources/L15Account/AboutScreen.swift')
        self.assertIn('if CheinCityGames.previewBuild { cityGames }', about)

    def test_archive_script_defaults_to_the_app_store(self):
        script = read('scripts/release/archive.sh')
        self.assertIn('RELEASE_CHANNEL="${RELEASE_CHANNEL:-app-store}"', script)
        self.assertIn('app-store) CITY_GAMES_PREVIEW=NO ;;', script)
        self.assertIn('"testFlightInternalTestingOnly": channel == "testflight"', script)
        self.assertIn('Print :QuestifyCityGamesPreview', script)

    def test_archive_script_rejects_an_unknown_channel(self):
        done = subprocess.run(['/bin/bash', str(ROOT / 'scripts/release/archive.sh')], capture_output=True, text=True,
                              env={'PATH': '/usr/bin:/bin', 'RELEASE_CONFIRM': 'deploy-now', 'RELEASE_CHANNEL': 'beta'})
        self.assertEqual(done.returncode, 1)
        self.assertIn('RELEASE_CHANNEL must be app-store or testflight', done.stderr)


if __name__ == '__main__':
    unittest.main()
