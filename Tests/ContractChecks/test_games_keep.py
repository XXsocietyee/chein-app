"""G3 / G4 (docs/games/GAME-HOST-1222.md): a closed city game pauses in memory and continues; the screen stays on.
Source contracts only; they do not compile Swift. The page script itself is tested on the real games by
Tests/GamesKeep/test_keep_pause.js (Playwright + Chromium)."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
GAMES = ROOT / 'CheinUI/Sources/L19Games'


def code(path):
    return re.sub(r'//[^\n]*', '', (ROOT / path).read_text())


def body(text, start):
    """The brace block that follows `start` in `text`."""
    at = text.index(start)
    open_at = text.index('{', at)
    depth = 0
    for i in range(open_at, len(text)):
        if text[i] == '{':
            depth += 1
        elif text[i] == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:i + 1]
    raise AssertionError('unclosed block after ' + start)


class GamesKeep(unittest.TestCase):
    shell = code('CheinUI/Sources/L19Games/L19GameShell.swift')
    keeper = code('CheinUI/Sources/L19Games/L19GameKeeper.swift')

    def test_dismantle_parks_before_any_teardown(self):
        for name in ['static func dismantleUIView', 'static func dismantleNSView']:
            block = body(self.shell, name)
            park = block.index('L19GameKeeper.shared.park(')
            for teardown in ['removeScriptMessageHandler', 'stopLoading', 'pauseAllMediaPlayback']:
                if teardown in block:
                    self.assertLess(park, block.index(teardown), f'{name}: park before {teardown}')
            self.assertRegex(block, r'if L19GameKeeper\.shared\.park\(\w+, relay: coordinator\) \{ return \}')

    def test_make_view_continues_before_making_a_new_one(self):
        for name in ['func makeUIView', 'func makeNSView']:
            block = body(self.shell, name)
            self.assertLess(block.index('L19GameKeeper.shared.resume('), block.index('WKWebView(frame:'), name)
            # the pause script and the keeper are attached before the guard loads the page
            self.assertLess(block.index('L19GameKeeper.shared.adopt('), block.index('L19GameGuard.install('), name)

    def test_coordinator_is_the_kept_relay_and_rewired(self):
        for start in [m.start() for m in re.finditer(r'func makeCoordinator\(\)', self.shell)]:
            block = body(self.shell[start:], 'func makeCoordinator()')
            self.assertIn('L19GameKeeper.shared.relay(for: pageID, navPhase: navPhase)', block)
            for wire in ['relay.play = onHaptic', 'relay.nav = onNav', 'relay.failed = onFailure', 'relay.giveUp = onGiveUp']:
                self.assertIn(wire, block)

    def test_guard_gives_up_through_the_relay(self):
        self.assertEqual(self.shell.count('giveUp: { [weak relay = context.coordinator] in relay?.giveUp() }'), 2)
        self.assertNotIn('giveUp: onGiveUp)', self.shell)

    def test_guard_drops_a_paused_game_instead_of_reloading(self):
        guard = code('CheinUI/Sources/L19Games/L19GameGuard.swift')
        block = body(guard, 'func webViewWebContentProcessDidTerminate')
        self.assertLess(block.index('L19GameKeeper.shared.processEnded(webView)'), block.index('load(webView)'))

    def test_a_game_whose_process_ended_starts_again_in_front_of_the_player(self):
        guard = code('CheinUI/Sources/L19Games/L19GameGuard.swift')
        block = body(guard, 'func webViewWebContentProcessDidTerminate')
        self.assertLess(block.index('L19GamePolicy.mayReload(now: Date(), last: lastReload)'), block.index('fail()'))
        again = body(block, 'L19GameKeeper.shared.whenActive')
        self.assertIn('webView.navigationDelegate === self', again)
        self.assertLess(again.index('self.restarted()'), again.index('self.load(webView)'))
        # the spinner may show again, the old page's island and arrow go, and the player hears that the run started over
        restart = body(self.shell, 'func restart()')
        for step in ['finished = false', 'nav(nil)', 'L19GameBackState.shared.show(L19GameChrome())', 'restarted(ran)']:
            self.assertIn(step, restart)
        told = body(self.shell, 'private func gameRestarted(ran: Bool)')
        self.assertLess(told.index('drawnBox = nil'), told.index('guard ran else { return }'))
        self.assertIn('model.report(L19Copy.gameRestarted', told)
        self.assertEqual(self.shell.count('restarted: { [weak relay = context.coordinator] in relay?.restart() }'), 2)
        self.assertEqual(self.shell.count('relay.restarted = onRestart'), 2)
        self.assertIn('relay.restarted = { _ in }', body(self.keeper, 'func park('))

    def test_the_game_stands_still_while_the_app_is_not_active(self):
        change = body(self.keeper, 'private func activeChanged(')
        self.assertIn('if active { goOn(entry.web) } else { pause(entry.web) }', change)
        self.assertIn('entry.onScreen, !entry.covered', change)
        # a page that finishes loading out of sight, or behind a call, is paused again
        self.assertIn('!runs(entry)', body(self.keeper, 'func loaded('))
        self.assertIn('if runs(entry) { goOn(entry.web) }', body(self.keeper, 'func uncover('))

    def test_dropped_web_view_is_fully_torn_down(self):
        block = body(self.keeper, 'private static func tearDown')
        for step in ['removeAllScriptMessageHandlers()', 'removeAllUserScripts()', 'pauseAllMediaPlayback',
                     'stopLoading()', 'loadHTMLString("", baseURL: nil)', 'navigationDelegate = nil']:
            self.assertIn(step, block)

    def test_parked_relay_reaches_nothing(self):
        block = body(self.keeper, 'func park(')
        for mute in ['relay.play = { _ in }', 'relay.nav = { _ in }', 'relay.failed = {}', 'relay.giveUp = {}',
                     'relay.counter?.paused()']:
            self.assertIn(mute, block)
        self.assertIn('pause(web)', block)
        # closing and covering (the channel page) stop the page the same way: page first, then WebKit's media
        pause = body(self.keeper, 'private func pause(')
        self.assertLess(pause.index('L19GamePause.pauseCall'), pause.index('setAllMediaPlaybackSuspended(true'))

    def test_never_play_session(self):
        pages = re.search(r'static let pages: Set<String> = \[([^\]]*)\]', self.keeper).group(1)
        self.assertEqual(sorted(re.findall(r'"([^"]+)"', pages)), ['city-fog', 'monopoly', 'orient-world', 'orienteering'])

    def test_close_still_asks_where_progress_is_lost(self):
        self.assertIn('asks: gaveUp || L19GameKeep.asksBeforeClose(pageID: model.pageID, navPhase: monopolyNav)', self.shell)
        copy = (GAMES / 'L19Copy.swift').read_text()
        self.assertIn('static let localRunLost = CheinCopy(zh: "进度不会保存", en: "Progress won\'t be saved")', copy)

    def test_screen_on_only_in_the_keeper(self):
        hits = [p.name for p in GAMES.glob('*.swift') if 'isIdleTimerDisabled' in p.read_text()]
        self.assertEqual(hits, ['L19GameKeeper.swift'])
        self.assertIn('#if os(iOS)', body(self.keeper, 'private func updateScreen'))

    def test_no_sound_added(self):
        # resume() only restarts media that was playing when the game paused; nothing new may make a sound

        for path in ['L19GameKeeper.swift', 'L19GamePause.swift']:
            text = code(f'CheinUI/Sources/L19Games/{path}')
            for word in ['AudioServicesPlaySystemSound', 'AVAudioPlayer', 'new Audio(', 'createOscillator', '.speak(']:
                self.assertNotIn(word, text, f'{path}: {word}')

    def test_pause_script_is_a_raw_string_the_browser_test_reads(self):
        text = (GAMES / 'L19GamePause.swift').read_text()
        match = re.search(r'static let script: String = #"""\n([\s\S]*?)\n {4}"""#', text)
        self.assertIsNotNone(match)
        self.assertNotIn('"""#', match.group(1))
        self.assertTrue(match.group(1).lstrip().startswith('/*chein-keep*/'))

    def test_every_way_into_a_game_asks_before_ending_a_paused_one(self):
        # Links and tickets do not go through the list in About, so the page itself asks, before the new game is built.
        root = (ROOT / 'CheinUI/Sources/L19Games/L19Root.swift').read_text(encoding='utf-8')
        self.assertRegex(root, r'L19LanguageNoticeGate \{ L19PausedGameGate \{ L19GameShell\(\) \} \}\s+\.id\(model\.pageID\)')
        gate = (ROOT / 'CheinUI/Sources/L19Games/L19PausedGameGate.swift').read_text(encoding='utf-8')
        self.assertIn('CheinGamePause.switchPrompt(opening: model.pageID, paused: L19GameKeeper.shared.keptPage)', gate)

    def test_the_keeper_never_publishes_inside_a_view_update(self):
        keeper = (ROOT / 'CheinUI/Sources/L19Games/L19GameKeeper.swift').read_text(encoding='utf-8')
        self.assertEqual(keeper.count('CheinPausedGame.shared.publish('), 1)
        self.assertRegex(keeper, r'DispatchQueue\.main\.async \{[^}]*CheinPausedGame\.shared\.publish\(')

    def test_paused_page_is_published_in_cheinroute_with_both_languages(self):
        route = code('CheinUI/Sources/CheinRoute/CheinPausedGame.swift')
        self.assertIn('@Published public private(set) var pageID: String?', route)
        for zh, en in [('继续', 'Continue'), ('打开', 'Open'), ('取消', 'Cancel')]:
            self.assertIn(f'CheinCopy(zh: "{zh}", en: "{en}")', route)
        self.assertIn('打开「\\(opening.zh)」会结束暂停中的「\\(ending.zh)」。', route)
        self.assertIn('Opening \\(opening.en) ends your paused \\(ending.en) game.', route)

    def test_about_list_says_continue_and_asks_before_switching(self):
        about = code('CheinUI/Sources/L15Account/AboutScreen.swift')
        self.assertIn('CheinGamePause.continues(page, paused: pausedGame.pageID)', about)
        self.assertIn('CheinPausedGameSwitch(opening: $openingGame', about)
        self.assertIn('pausedGame.refresh()', about)


if __name__ == '__main__':
    unittest.main()
