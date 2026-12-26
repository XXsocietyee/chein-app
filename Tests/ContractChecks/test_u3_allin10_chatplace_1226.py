"""allin10 chatplace (12-26): the live chat's ＋ and 更多 menus.

One class per point. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHAT_LIVE = 'CheinUI/Sources/L06Messages/ChatLive.swift'


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a wiring check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


class SheetsAfterTheMenu(unittest.TestCase):
    """QA-390 / QA-575: a sheet asked for by a row of a closing system menu opens after that menu has gone."""

    def test_the_wait_comes_before_the_sheet_and_checks_the_chat(self):
        body = body_of(code_only(read(CHAT_LIVE)), 'func afterLiveMenu(')
        wait = body.index('await CheinSystemPopupGate.closed()')
        guard = body.index('guard live.isOn, live.phase == .ready, sheet == nil, pollForm == nil else { return }')
        self.assertLess(wait, guard)
        self.assertLess(guard, body.index('open()'))

    def test_route_poll_and_search_rows_wait(self):
        code = code_only(read(CHAT_LIVE))
        plus = body_of(code, 'var livePlusItems: [L06MenuItem]')
        more = body_of(code, 'var liveMoreItems: [L06MenuItem]')
        self.assertIn('L06MenuItem("路线", "Route") { afterLiveMenu { sheet = .routes } }', plus)
        self.assertIn('L06MenuItem("投票", "Poll") { afterLiveMenu { pollForm = L06ChatPollSheet(pending: live.pendingPoll) } }', plus)
        self.assertIn('L06MenuItem("查找聊天记录", "Search chat history") { afterLiveMenu { sheet = .search } }', more)
        # No live menu row sets a sheet directly any more.
        for block in (plus, more):
            self.assertNotRegex(block, r'"\) \{ sheet = \.')
            self.assertNotRegex(block, r'"\) \{ pollForm = ')


class NoPlaceRowWithoutAWorkingSend(unittest.TestCase):
    """位置 stays out of the live ＋ menu: the engine's place message (msg_type 13) is refused by the server and the
    type-3 card has no receipt. It is offered only once U3ChatLiveAttach can say so."""

    def test_live_plus_has_no_place_row(self):
        plus = body_of(code_only(read(CHAT_LIVE)), 'var livePlusItems: [L06MenuItem]')
        self.assertNotIn('位置', plus)
        attach = body_of(code_only(read('CheinUI/Sources/L06Messages/U3ChatLive.swift')), 'public struct U3ChatLiveAttach')
        self.assertNotIn('place', attach)


if __name__ == '__main__':
    unittest.main()
