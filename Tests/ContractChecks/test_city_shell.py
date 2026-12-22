"""City Orienteering's three screens (docs/games/GAME-HOST-1222.md, "Three screens"): the owner's page stays as it is.
Source contracts only; they do not compile Swift."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SHELL = 'CheinUI/Sources/L19Games/L19GameShell.swift'
PAGER = 'CheinUI/Sources/L19Games/L19CityPager.swift'
KEEPER = 'CheinUI/Sources/L19Games/L19GameKeeper.swift'
ROUTE = 'CheinUI/Sources/CheinRoute/CheinCityShell.swift'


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


class CityShell(unittest.TestCase):
    def test_nothing_changes_until_the_side_screens_are_supplied(self):
        slots = body(code(SHELL), 'private var slots: CheinCityShell.Slots?')
        self.assertIn('return city.slots', slots)
        self.assertIn('@Published public private(set) var slots: Slots?\n', code(ROUTE))
        # signed-in visits only: previews and the review host keep the single screen
        self.assertIn('sessionPage != nil', slots)

    def test_the_page_state_never_moves_the_game_out_of_the_pager(self):
        slots = body(code(SHELL), 'private var slots: CheinCityShell.Slots?')
        for word in ['reviewPhase', 'model.state', 'gaveUp']:
            self.assertNotIn(word, slots)

    def test_no_swipe_over_the_game(self):
        allow = body(code(PAGER), 'private func allowSwipes(')
        self.assertIn('pager?.dataSource = swipes ? self : nil', allow)
        self.assertIn('screen != .story || edgeSwipe', body(code(ROUTE), 'public static func swipes('))
        self.assertIn('@Published public var storyEdgeSwipe = false', code(ROUTE))

    def test_an_edge_swipe_never_takes_a_touch_away_from_the_game(self):
        pager = code(PAGER)
        hold = body(pager, 'final class L19EdgeHold')
        # held back from the start, so the page never sees a touch that is cancelled later
        self.assertIn('delaysTouchesBegan = true', hold)
        # the pager moves only once the hold has decided it is a swipe
        self.assertIn('scroll.panGestureRecognizer.require(toFail: gate)', pager)
        self.assertEqual(pager.count('gate?.open()'), 1)
        self.assertLess(hold.index('case .swipe:'), hold.index('gate?.open()'))
        self.assertNotIn('DragGesture', pager)

    def test_the_game_pauses_once_another_screen_has_settled(self):
        settled = body(code(SHELL), 'private func settled(')
        self.assertLess(settled.index('uncover()'), settled.index('.cover()'))
        cover = body(code(KEEPER), 'func cover()')
        self.assertIn('hide(entry.web)', cover)
        self.assertIn('pause(entry.web)', cover)
        uncover = body(code(KEEPER), 'func uncover()')
        self.assertIn('L19GamePause.resumeCall', uncover)
        self.assertIn('show(entry.web)', uncover)

    def test_a_page_that_loads_behind_another_screen_is_paused(self):
        finish = body(code(SHELL), 'func webView(_ webView: WKWebView, didFinish')
        self.assertIn('L19GameKeeper.shared.loaded(webView)', finish)
        self.assertIn('entry.covered', body(code(KEEPER), 'func loaded('))

    def test_the_keyboard_never_resizes_the_game(self):
        self.assertIn('if screen == .story { host.safeAreaRegions = .container }', code(PAGER))

    def test_the_shell_puts_nothing_into_the_page(self):
        for word in ['evaluateJavaScript', 'WKUserScript', 'loadFileURL', 'proto/games']:
            self.assertNotIn(word, code(PAGER) + code(ROUTE))

    def test_the_story_probe_only_reads(self):
        probe = code('CheinUI/Sources/L19Games/L19CityStoryProbe.swift')
        page = re.search(r'static let call = #"""\n([\s\S]*?)\n {4}"""#', probe).group(1)
        # no assignment to anything of the page, and none of the texts the player has not reached
        self.assertNotRegex(page, r'\bS(\.\w+|\[[^\]]*\])*\s*(=[^=]|\+\+|--|\+=)')
        for word in ['answer', 'clue', 'povs', 'right', 'wrong', 'photos', 'notes', 'choices', 'persona', 'localStorage', 'fetch(', 'postMessage']:
            self.assertNotIn(word, page)

    def test_no_claim_of_presence_without_a_source(self):
        for word in ['在线', '已读', '已定位', 'Online']:
            self.assertNotIn(word, code(PAGER) + code(ROUTE))

    def test_both_languages(self):
        for zh, en in [('消息', 'Messages'), ('故事', 'Story'), ('宠物', 'Pet')]:
            self.assertIn(f'CheinCopy(zh: "{zh}", en: "{en}")', code(ROUTE))


if __name__ == '__main__':
    unittest.main()
