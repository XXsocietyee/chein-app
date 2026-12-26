"""all-in 13 inbox (12-26): the live 消息 list and its 消息请求 box in English.

Before: the second line came straight from the server, so a message `x<y` read `x&lt;y` (the server's text filter
stores it escaped; the mini-program list decodes it once with utils/display-text.js), and a route card whose theme is
gone read 路线已不可用 on the English page. Chats the server names itself (系统通知, 官方客服, 玩家队伍, 附近的局,
群聊) kept that Chinese title on the English page, and VoiceOver read the row parts joined with a Chinese comma.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "CheinUI/Sources/L06Messages/IMListData.swift"
VIEW = ROOT / "CheinUI/Sources/L06Messages/IMListView.swift"
ROW = ROOT / "CheinUI/Sources/L06Messages/IMListRow.swift"
SWIFT_TESTS = ROOT / "CheinUI/Tests/L06MessagesTests/L06PlayerZoneTests.swift"


def code(path: Path) -> str:
    """The source without // comments, so a comment never satisfies a check."""
    lines = path.read_text(encoding="utf-8").splitlines()
    return "\n".join("" if line.strip().startswith("///") else line.split("//", 1)[0] for line in lines)


def body(text: str, start: str) -> str:
    index = text.index(start)
    depth = 0
    for position in range(text.index("{", index), len(text)):
        if text[position] == "{":
            depth += 1
        elif text[position] == "}":
            depth -= 1
            if depth == 0:
                return text[index:position + 1]
    raise AssertionError(start)


class LivePreviewLine(unittest.TestCase):
    def test_every_live_line_goes_through_the_one_display_rule(self):
        resolved = body(code(DATA), "func resolved(blocked: Set<Int>)")
        self.assertIn("line.copy(blocked: blocked).map(L06IMListPreviewText.shown)", resolved)
        self.assertNotRegex(resolved, r"next\.preview = line\.copy\(blocked: blocked\)\s*$")

    def test_only_the_five_filter_entities_are_decoded(self):
        rule = body(code(DATA), "enum L06IMListPreviewText")
        for entity in ['"&lt;"', '"&gt;"', '"&amp;"', '"&quot;"', '"&#39;"']:
            self.assertIn(entity, rule)
        self.assertIn("[60: \"<\", 62: \">\", 38: \"&\", 34: \"\\\"\", 39: \"'\"]", rule)
        self.assertNotIn("&nbsp;", rule)
        self.assertNotIn("NSAttributedString", rule)

    def test_the_gone_route_line_has_english(self):
        rule = body(code(DATA), "enum L06IMListPreviewText")
        self.assertIn('"路线已不可用"', rule)
        self.assertIn('"Route no longer available"', rule)
        self.assertIn('"You: " + routeGone', rule)


class ServerNamedTitles(unittest.TestCase):
    def test_live_titles_map_only_server_words_of_their_kind(self):
        view = code(VIEW)
        mapping = body(view, "static func serverTitleEnglish")
        for pair in ['(.system, "系统通知")', '(.merchant, "官方客服")', '(.group, "群聊")',
                     '(.group, "玩家队伍")', '(.group, "附近的局")']:
            self.assertIn(pair, mapping)
        self.assertNotIn(".direct", mapping)
        self.assertIn("default: return name", mapping)
        live = body(view, "private static func liveItem")
        self.assertIn("CheinCopy(zh: name, en: Self.serverTitleEnglish(name, kind: conversation.kind))", live)


class RowVoiceOver(unittest.TestCase):
    def test_row_parts_join_in_the_page_language(self):
        text = body(code(ROW), "private var accessibilityText: String")
        self.assertIn('parts.joined(separator: lang == .zh ? "，" : ", ")', text)


class SwiftTestsWritten(unittest.TestCase):
    def test_swift_cases_exist(self):
        tests = SWIFT_TESTS.read_text(encoding="utf-8")
        for name in ["messageListPreviewDecodesTheServerFilterOnce", "messageListPreviewNamesAGoneRouteInEnglish",
                     "messageListTitlesOfServerNamedChatsAreEnglish"]:
            self.assertRegex(tests, r"@Test func " + re.escape(name) + r"\(\)")


if __name__ == "__main__":
    unittest.main()
