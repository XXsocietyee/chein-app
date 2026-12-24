"""Release builds never show prototype samples (docs/questify-2026/RELEASE_SAMPLE_AUDIT.md).
Source contracts only; they do not compile Swift."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
UI = ROOT / 'CheinUI' / 'Sources'


def read(path):
    return (ROOT / path).read_text()


def strip_comments(text):
    return re.sub(r'//[^\n]*', '', text)


class ReleaseSamplePages(unittest.TestCase):
    def setUp(self):
        self.data = strip_comments(read('CheinUI/Sources/CheinRoute/CheinData.swift'))

    def test_allow_list_is_empty(self):
        match = re.search(r'static let releaseSamplePages: Set<String> = (\[[^\]]*\])', self.data)
        self.assertIsNotNone(match, 'CheinData.releaseSamplePages is missing')
        self.assertEqual(match.group(1).replace(' ', ''), '[]',
                         'No page may show samples in Release; wire it or show CheinUnavailable')

    def test_samples_are_debug_only(self):
        body = self.data.split('static var samplesAllowed: Bool {', 1)[1].split('\n    }', 1)[0]
        self.assertRegex(body, r'#if DEBUG[\s\S]*#else\s*return false\s*#endif')

    def test_show_sample_uses_the_gate(self):
        self.assertRegex(self.data, r'func showsSample\(_ page: String\) -> Bool \{\s*samplesAllowed \|\| releaseSamplePages\.contains\(page\)')

    def test_every_show_sample_page_is_known(self):
        pages = set()
        for path in UI.rglob('*.swift'):
            pages.update(re.findall(r'CheinData\.showsSample\("([a-z0-9-]+)"\)', path.read_text()))
        self.assertTrue({'mini-player', 'game-import', 'template-editor', 'my-templates-saved'} <= pages, pages)


class ReleaseSampleGates(unittest.TestCase):
    def test_mini_player_gated(self):
        session = strip_comments(read('CheinUI/Sources/L01Frame/Session.swift'))
        self.assertIn('guard CheinData.showsSample("mini-player") else { return false }', session)
        self.assertIn('CheinData.showsSample("game-import")', session)

    def test_game_import_page_unavailable(self):
        screen = strip_comments(read('CheinUI/Sources/L18Publish/GameImportScreen.swift'))
        self.assertIn('if !CheinData.showsSample("game-import")', screen)
        self.assertIn('CheinUnavailable(', screen)

    def test_template_editor_never_fakes_a_save(self):
        editor = strip_comments(read('CheinUI/Sources/L18Publish/TemplateEditorScreen.swift'))
        save = editor.split('func finishSave', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('CheinData.showsSample("template-editor")', save)
        catalog = strip_comments(read('CheinUI/Sources/L18Publish/Catalog.swift'))
        self.assertIn('CheinSessionPage.path(for: "publish-template")', catalog)

    def test_my_templates_hides_unbacked_lists(self):
        mine = strip_comments(read('CheinUI/Sources/L17Topics/MyTemplates.swift'))
        self.assertIn('CheinData.showsSample("my-templates-saved")', mine)

    def test_unknown_play_kit_asks_for_update(self):
        kits = strip_comments(read('CheinUI/Sources/L20Play/Kits.swift'))
        host = kits.split('struct KitHost', 1)[1]
        default = host.split('default:', 1)[1].split('}', 1)[0]
        self.assertNotIn('QuizKit', default)
        self.assertIn('CheinUnavailable(.updateApp)', default)
        self.assertIn('case "qa":', host)

    def test_team_sizes_capped_at_backend_max(self):
        data = strip_comments(read('CheinUI/Sources/L10Teams/L10TeamsData.swift'))
        self.assertIn('static let maxMembers = 4', data)
        create = strip_comments(read('CheinUI/Sources/L10Teams/TeamCreateView.swift'))
        self.assertNotIn('2...6', create)
        orders = strip_comments(read('CheinUI/Sources/L13Orders/Screen.swift'))
        self.assertNotIn('[2, 3, 4, 6]', orders)

    def test_live_team_pages_are_wired(self):
        catalog = strip_comments(read('CheinUI/Sources/L10Teams/Catalog.swift'))
        self.assertIn('case "team-create": return .live("team-create")', catalog)
        self.assertIn('TeamCreateLiveView(live: liveData, size:', catalog)
        self.assertIn('TeamDetailLiveView(teamID: teamID, live: liveData)', catalog)
        live = strip_comments(read('App/CheinDataL10TeamsLive.swift'))
        for needle in ('teamCreateCoordinator(registrationID:', '.create(context:', '.leave(teamID: id)'):
            self.assertIn(needle, live)

    def test_director_hidden_in_live(self):
        # The live console is in 1.0 (#1042, #1034): a signed-in club shows 活动导演台 only while this build reads the console.
        club = strip_comments(read('CheinUI/Sources/L08Clubs/ClubDetail.swift'))
        self.assertIn('L08DirectorEntry.shows(director: perms.director, game: isGame(event), live: live != nil, canRead: CheinDirector.canRead)',
                      club.split('活动导演台', 1)[0][-600:])
        entry = strip_comments(read('CheinUI/Sources/L08Clubs/L08DirectorEntry.swift'))
        self.assertIn('director && game && (!live || canRead)', entry)


if __name__ == '__main__':
    unittest.main()
