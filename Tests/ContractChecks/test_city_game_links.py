"""G8 / G9 (docs/games/GAME-HOST-1222.md): links to the city games, and the notice for English players.
Source contracts only; they do not compile Swift or run the app."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def code(path):
    return re.sub(r'//[^\n]*', '', (ROOT / path).read_text())


def case_body(source, label):
    """The text of one `case …:` arm of a switch, up to the next `case` at the same indent."""
    start = source.index(label)
    indent = source.rfind('\n', 0, start)
    pad = source[indent + 1:start]
    end = source.find('\n' + pad + 'case ', start + len(label))
    return source[start:end if end != -1 else len(source)]


class GameLinks(unittest.TestCase):
    def test_exactly_three_names_and_no_params(self):
        link = code('CheinUI/Sources/CheinRoute/CheinGameLink.swift')
        names = re.findall(r'"(\w+)": "([\w-]+)"', link)
        self.assertEqual(sorted(names), [('mist', 'city-fog'), ('monopoly', 'monopoly'), ('orienteering', 'orienteering')])
        self.assertIn('return CheinOpenRequest(page: page)', link)
        # App Store builds refuse the link like any unknown link; TestFlight and Debug keep it
        self.assertIn('public static func request(for url: URL, previewBuild: Bool = CheinCityGames.previewBuild) -> CheinOpenRequest? {', link)
        self.assertIn('guard previewBuild, let page = page(for: url) else { return nil }', link)
        self.assertNotIn('params:', link)
        for guard in ['percentEncodedQuery == nil', 'percentEncodedFragment == nil', 'components.user == nil',
                      'components.password == nil', 'components.port == nil', 'parts.count == 3']:
            self.assertIn(guard, link)

    def test_intake_asks_the_game_link_before_the_old_intake(self):
        intake = code('App/NativeSessionLinkIntake.swift')
        game = intake.index('CheinGameLink.request(for: CheinDeepLink.canonicalURL(url))')
        self.assertLess(game, intake.index('session.receiveNativeURL(url)'))
        self.assertEqual(intake.count('CheinGameLink'), 1)

    def test_the_mini_program_parser_still_refuses_game_paths(self):
        parser = code('Core/MiniProgramPageLink.swift')
        self.assertNotIn('"games/', parser)
        self.assertNotIn('CheinGameLink', code('App/MPParityKit.swift'))

    def test_debug_builds_keep_the_link_for_qa(self):
        base = (ROOT / 'Config/Base.xcconfig').read_text()
        self.assertIn('QUESTIFY_CITY_GAMES_PREVIEW[config=Debug] = YES', base)
        self.assertRegex((ROOT / 'Config/Release.xcconfig').read_text(), r'QUESTIFY_CITY_GAMES_PREVIEW\s*=\s*NO')

    def test_the_page_gate_is_unchanged_and_decides(self):
        root = code('CheinUI/Sources/L19Games/L19Root.swift')
        arm = case_body(root, 'case "monopoly", "city-fog", "orienteering", "orient-world":')
        self.assertLess(arm.index('} else if model.cityGameAllowed {'), arm.index('L19LanguageNoticeGate { L19PausedGameGate { L19GameShell() } }'))
        self.assertIn('L19GamesClosed { model.back() }', arm)
        # the closed notice: title and 返回 only, no line about the feature being prepared; it scrolls at AX5
        closed = code('CheinUI/Sources/L19Games/L19GamesClosed.swift')
        self.assertIn('CheinUnavailable.notOpenTitle', closed)
        self.assertNotIn('notOpenDetail', closed)
        self.assertIn('ScrollView {', closed)


class LanguageNotice(unittest.TestCase):
    def test_only_the_city_games_arm_has_the_notice(self):
        root = code('CheinUI/Sources/L19Games/L19Root.swift')
        self.assertEqual(root.count('L19LanguageNoticeGate'), 1)
        # one gate per page: an answer for one game never counts for the next one
        self.assertRegex(root, r'L19LanguageNoticeGate \{ L19PausedGameGate \{ L19GameShell\(\) \} \}\s+\.id\(model\.pageID\)')
        play = case_body(root, 'case "play-session":')
        self.assertNotIn('L19LanguageNoticeGate', play)

    def test_never_in_chinese_never_for_a_nav_state_or_a_real_play(self):
        notice = code('CheinUI/Sources/L19Games/L19LanguageNotice.swift')
        self.assertIn('guard lang == .en, let game = game(pageID: pageID) else { return false }', notice)
        self.assertIn('guard L19NavPhase.of(pageID: pageID, state: state) == nil else { return false }', notice)
        self.assertNotIn('play-session"', notice)

    def test_system_alert_with_play_and_not_now(self):
        notice = code('CheinUI/Sources/L19Games/L19LanguageNotice.swift')
        self.assertIn('.alert(L19Copy.languageNoticeTitle.text(lang), isPresented: $asking)', notice)
        self.assertIn('Button(L19Copy.languageNoticeNotNow.text(lang), role: .cancel)', notice)
        self.assertIn('model.back()', notice)
        self.assertIn('en: "This game is in Chinese"', notice)
        self.assertNotIn('} message: {', notice)
        self.assertIn('en: "Play"', notice)
        self.assertIn('en: "Not now"', notice)
        for banned in ['AVAudio', 'AudioServices', 'SystemSoundID', 'NSSound']:
            self.assertNotIn(banned, notice)

    def test_remembered_by_game_name_only(self):
        notice = code('CheinUI/Sources/L19Games/L19LanguageNotice.swift')
        self.assertIn('static func key(_ game: String) -> String { "local.game.languageNotice.\\(game)" }', notice)
        for banned in ['account', 'token', 'userid', 'latitude', 'longitude']:
            self.assertNotIn(banned, notice.lower())

    def test_about_rows_say_in_chinese(self):
        about = code('CheinUI/Sources/L15Account/AboutScreen.swift')
        self.assertIn('C("本地试玩", "Local game · In Chinese")', about)
        # A paused game's row still says 本地试玩 (owner decision 12-22).
        self.assertIn('C("继续 · 本地试玩", "Continue · Local game")', about)
        self.assertNotIn('"Local game"', about)


if __name__ == '__main__':
    unittest.main()
