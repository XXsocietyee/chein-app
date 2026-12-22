"""G7 (docs/games/GAME-HOST-1222.md): count starts, finishes and failures of the three city games.
Source contracts only; they do not compile Swift. The finish watcher itself runs on the real games in
Tests/GamesTogether/test_games_together.js (Playwright + Chromium); the rules are in L19GamesTests/GameCountTests.swift."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def code(path):
    return re.sub(r'//[^\n]*', '', (ROOT / path).read_text(encoding='utf-8'))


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


class GamesCount(unittest.TestCase):
    shell = code('CheinUI/Sources/L19Games/L19GameShell.swift')
    keeper = code('CheinUI/Sources/L19Games/L19GameKeeper.swift')
    count = (ROOT / 'CheinUI/Sources/L19Games/L19GameCount.swift').read_text(encoding='utf-8')

    def page(self):
        match = re.search(r'static let page = #"""\n([\s\S]*?)\n {4}"""#', self.count)
        self.assertIsNotNone(match)
        return match.group(1)

    def test_counted_pages_and_keys(self):
        block = body(self.count, 'static func game(pageID:')
        self.assertIn('guard navPhase == nil, !fixture else { return nil }', block)
        cases = dict(re.findall(r'case ([^:]+): return "(\w+)"', block))
        self.assertEqual(cases, {'"monopoly"': 'monopoly', '"city-fog"': 'mist', '"orienteering", "orient-world"': 'orienteering'})
        self.assertNotIn('play-session', block)

    def test_every_web_box_makes_a_counter_outside_the_fixture_world(self):
        made = 'L19GameCount.game(pageID: pageID, navPhase: navPhase, fixture: L19FixtureWorld.active)'
        blocks = [body(self.shell[m.start():], 'func makeCoordinator()') for m in re.finditer(r'func makeCoordinator\(\)', self.shell)]
        self.assertEqual(len(blocks), 2)
        for block in blocks:
            self.assertIn('if relay.counter == nil, let game = ' + made, block)

    def test_watcher_added_before_the_page_loads_and_removed_on_dismantle(self):
        config = body(self.shell, 'static func configuration(relay:')
        self.assertLess(config.index('relay.picture?.attach(to: configuration)'), config.index('relay.counter?.attach(to: configuration)'))
        for name in ['static func dismantleUIView', 'static func dismantleNSView']:
            block = body(self.shell, name)
            self.assertLess(block.index('L19GameKeeper.shared.park('), block.index('coordinator.counter?.detach(from: controller)'), name)
        # A dropped paused game loses every handler, this one too.
        self.assertIn('removeAllScriptMessageHandlers()', body(self.keeper, 'private static func tearDown'))
        attach = body(self.count, 'func attach(to configuration')
        self.assertIn('injectionTime: .atDocumentEnd, forMainFrameOnly: true', attach)
        self.assertIn('add(self, name: L19GameCount.channel)', attach)

    def test_start_failure_pause_and_continue_are_wired(self):
        relay = body(self.shell, 'final class L19GameHapticRelay')
        self.assertIn('counter?.loaded()', body(relay, 'func webView(_ webView: WKWebView, didFinish'))
        fail = body(relay, 'private func fail(')
        self.assertLess(fail.index('NSURLErrorCancelled'), fail.index('counter?.failed(crash: error == nil)'))
        self.assertIn('relay.counter?.paused()', body(self.keeper, 'func park('))
        self.assertIn('relay.counter?.continued()', body(self.keeper, 'func resume(relay:'))

    def test_counts_leave_only_through_the_usage_seam(self):
        self.assertNotIn('AnalyticsEventClient', self.count)
        sent = body(self.count, 'private func send(')
        self.assertIn('guard let event, let usage = CheinUsage.data else { return }', sent)
        calls = re.findall(r'usage\.(\w+)\(([^)]*)\)', sent)
        self.assertEqual(calls, [('cityGameStarted', 'game: game, resumed: resumed'), ('cityGameFinished', 'game: game'),
                                 ('cityGameFailed', 'game: game, reason: reason')])
        self.assertEqual(set(re.findall(r'reason: (?:crash \? )?"(\w+)"(?: : "(\w+)")?', self.count)[0]), {'crash', 'load'})

    def test_watcher_posts_one_fixed_message_and_reads_nothing_of_the_player(self):
        page = self.page()
        self.assertEqual(re.findall(r'postMessage\(([^)]*)\)', page), ["'end'"])
        self.assertIn('static let endMessage = "end"', self.count)
        for word in ['textContent', 'innerText', 'innerHTML', 'localStorage', 'latitude', 'longitude', 'location', 'G.result',
                     'S.g', 'S.stops']:
            self.assertNotIn(word, page, word)
        self.assertIn("if (!h || window.__cheinGameEnd) return;", page)

    def test_monopoly_gets_no_watcher(self):
        block = body(self.count, 'static func script(game:')
        self.assertEqual(re.findall(r'case "(\w+)": return page', block), ['mist', 'orienteering'])
        self.assertIn('default: return nil', block)

    def test_no_sound_added(self):
        for word in ['AudioServicesPlaySystemSound', 'AVAudioPlayer', 'new Audio(', 'createOscillator', '.speak(']:
            self.assertNotIn(word, self.count, word)

    def test_app_maps_only_known_keys_to_moments(self):
        live = code('App/CheinUsageLive.swift')
        for name in ['cityGameStarted', 'cityGameFinished', 'cityGameFailed']:
            self.assertIn('guard let game = UsageMoment.CityGame(rawValue: game)', body(live, f'func {name}('))
        self.assertIn('UsageMoment.CityGameFailure(rawValue: reason)', body(live, 'func cityGameFailed('))
        moments = code('Core/UsageMoments.swift')
        self.assertIn('case monopoly, mist, orienteering', moments)
        self.assertIn('case load, crash', moments)


if __name__ == '__main__':
    unittest.main()
