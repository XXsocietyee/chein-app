"""City play (owner 12-22): the radio, its nearby two-phone mode, the local story studio and 队伍协作 sit behind
CityPlaySwitch, compiled off in Release. Source contracts on the Release projection; nothing is compiled here."""
from pathlib import Path
import plistlib
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))

from check_release_excludes import release_active, release_swift_sources  # noqa: E402


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def release_code():
    sources, _ = release_swift_sources(ROOT)
    out = {}
    for rel in sources:
        path = ROOT / rel
        if path.is_file():
            active, _ = release_active(path.read_text(encoding='utf-8', errors='replace'))
            out[rel] = [(n, re.sub(r'//[^\n]*', '', code)) for n, code, _raw in active]
    return out


class CityPlaySwitchContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.release = release_code()

    def hits(self, pattern):
        rx = re.compile(pattern)
        return [f'{rel}:{n}' for rel, lines in self.release.items() for n, code in lines if rx.search(code)]

    def test_switch_is_compiled_off_in_release(self):
        text = read('Core/CityPlaySwitch.swift')
        self.assertRegex(text, r'#if DEBUG\s+public static let compiledOn = true\s+#else\s+public static let compiledOn = false\s+#endif')
        self.assertEqual(self.hits(r'compiledOn = true'), [])

    def test_home_row_is_set_only_through_the_switch(self):
        app = read('App/QuestifyApp.swift')
        self.assertIn('.environment(\\.localEpisode, localEpisode)', app)
        self.assertRegex(app, r'guard CityPlaySwitch\.admits\(\.radioRow, switchOn: switchOn\) else \{ return nil \}\s+return \{ AnyView\(RadioEpisodeView\(\)\) \}')
        self.assertEqual([h for h in self.hits(r'\\\.localEpisode') if not h.startswith(('App/QuestifyApp.swift', 'CheinUI/Sources/L01Frame/'))], [])
        self.assertEqual([h for h in self.hits(r'RadioEpisodeView\(\)') if not h.startswith('App/QuestifyApp.swift')], [])

    def test_studio_duet_and_team_lobby_only_behind_the_switch(self):
        self.assertEqual(self.hits(r'\bRadioDuet\s*[({]|MultipeerConnectivity|\bMCSession\b'), [])
        self.assertEqual([h for h in self.hits(r'LocalStoryStudioView\s*[({]') if not h.startswith('App/RadioEpisodeView.swift')], [])
        episode = read('App/RadioEpisodeView.swift')
        self.assertRegex(episode, r'if CityPlaySwitch\.admits\(\.localStudio\) \{\s+LocalStoryStudioView')
        self.assertEqual(len(re.findall(r'if CityPlaySwitch\.admits\(\.nearbyDuet\)', episode + read('App/StudioFieldMedia.swift'))), 2)
        context = read('App/SessionIMExpandedContext.swift')
        self.assertIn('teamChannelDestination: teamCollaborationDestination())', context)
        self.assertRegex(context, r'guard CityPlaySwitch\.admits\(\.teamCollaboration, switchOn: switchOn\) else \{ return nil \}')
        self.assertEqual([h for h in self.hits(r'TeamChannelLobby\(') if not h.startswith('App/SessionIMExpandedContext.swift')], [])

    def test_no_placeholder_text_on_any_screen(self):
        for folder in ('App', 'Core', 'CheinUI/Sources'):
            for path in (ROOT / folder).rglob('*.swift'):
                code = re.sub(r'//[^\n]*', '', path.read_text(encoding='utf-8', errors='replace'))
                self.assertNotIn('待 UI', code, str(path))
        catalog = read('Resources/Localizable.xcstrings')
        self.assertNotIn('待 UI', catalog)
        self.assertNotIn('UI pending', catalog)

    def test_release_info_plist_has_no_debug_only_keys(self):
        info = plistlib.loads((ROOT / 'Config/Info.plist').read_bytes())
        for key in ('NSSpeechRecognitionUsageDescription', 'NSLocalNetworkUsageDescription', 'NSBonjourServices'):
            self.assertNotIn(key, info)
            self.assertNotRegex(read('Config/Base.xcconfig'), r'(?m)^INFOPLIST_KEY_' + key + r'\s*=')

    def test_sample_stories_are_not_in_release(self):
        _, excluded = release_swift_sources(ROOT)
        self.assertIn('StudioStories', excluded)


if __name__ == '__main__':
    unittest.main()
