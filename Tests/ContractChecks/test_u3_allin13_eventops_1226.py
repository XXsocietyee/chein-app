"""allin13 eventops (12-26): the organizer pages in English and at the largest text sizes.

One class per repair. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OPS = 'CheinUI/Sources/L11Checkout/L11OfficialOps.swift'
LIVE = 'CheinUI/Sources/L11Checkout/OfficialOpsLive.swift'
CONSOLE = 'App/OfficialOrganizerConsoleView.swift'
SERVER_LINES = [
    '活动不存在', '历史 V1 活动不能按 V2 发布', '参与型活动至少需要一项任务', '报名、开始、结束和结算完成时间均不能为空',
    '参与型活动必须恰有一位已接受的有效主办方', '存在空绑定', 'SELF_RUN 不能配置外部履约需求', '未知承接策略',
    '引用绑定缺少来源对象', 'DISPLAY_ONLY 不能作为任务目标',
]
SERVER_FRAMES = ['" 缺少绑定"', '" 与活动城市不一致"', '"关键履约缺口："', '"官方主办账号不可用："', '"引用 POI 不可用："']


def code_only(path):
    return re.sub(r'//[^\n]*', '', (ROOT / path).read_text())


def body_of(text, start):
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        if text[index] == '{':
            depth += 1
        elif text[index] == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced braces after ' + start)


class InboxDutyCardStacks(unittest.TestCase):
    def test_two_pills_stack_at_accessibility_sizes(self):
        ops = code_only(OPS)
        layout = body_of(ops, 'private var pillLayout: AnyLayout')
        self.assertIn('typeSize.isAccessibilitySize', layout)
        self.assertIn('VStackLayout', layout)
        card = body_of(ops, 'private func card(_ duty: L11Duty)')
        self.assertIn('pillLayout {', card)

    def test_kv_rows_stack_at_accessibility_sizes(self):
        kv = body_of(code_only(OPS), 'private func kv(_ label: CheinCopy, _ value: String)')
        self.assertIn('if typeSize.isAccessibilitySize', kv)
        self.assertIn('VStack(alignment: .leading', kv)


class StatusWordsNeverCut(unittest.TestCase):
    def test_trailing_dots_move_at_accessibility_sizes(self):
        ops = code_only(OPS)
        for start in ('private func card(_ duty: L11Duty)', 'private func liveNoticeCard(',
                      'private func liveEvents(', 'private func header(_ console: L11OrganizerConsole)'):
            self.assertIn('isAccessibilitySize', body_of(ops, start), start)


class PublishCheckInEnglish(unittest.TestCase):
    def test_every_server_line_is_mapped(self):
        live = code_only(LIVE)
        words = body_of(live, 'public enum L11OrganizerCheckWords')
        for line in SERVER_LINES:
            self.assertIn('"' + line + '"', words, line)
        for frame in SERVER_FRAMES:
            self.assertIn(frame, words, frame)

    def test_live_console_maps_blockers_and_risks(self):
        card = body_of(code_only(OPS), 'private func publishCard(_ console: L11OrganizerConsole)')
        self.assertIn('L11OrganizerCheckWords.joined(console.blockers', card)
        self.assertIn('L11OrganizerCheckWords.english(risk)', card)
        self.assertNotIn('console.blockers.joined(separator: "、")', card)

    def test_app_console_maps_blockers_and_risks(self):
        console = code_only(CONSOLE)
        publish = body_of(console, 'private var publishSection: some View')
        self.assertIn('Label(checkLine(text)', publish)
        self.assertIn('risk \\(checkLine(text))', publish)


class AppConsoleNoChineseOnEnglish(unittest.TestCase):
    def test_receipt_falls_back_on_english(self):
        applied = body_of(code_only(CONSOLE), 'private func appliedTitle(')
        self.assertIn('L11OrganizerCheckWords.hasChinese', applied)
        self.assertIn('appliedText(action)', applied)

    def test_denied_reason_falls_back_on_english(self):
        console = code_only(CONSOLE)
        self.assertIn('c.isChinese || !L11OrganizerCheckWords.hasChinese(c.tr(reason))', console)


class AttendanceWindowsInEnglish(unittest.TestCase):
    def test_window_text_replaces_chinese_to(self):
        ops = code_only(OPS)
        window = body_of(ops, 'private func window(_ text: String) -> String')
        self.assertIn('" 至 "', window)
        self.assertIn('" to "', window)
        live_view = ops[ops.index('struct OfficialOrganizerLiveView'):]
        attend = body_of(live_view, 'private var attendCard: some View')
        self.assertEqual(attend.count('window($0)'), 2)


class OneTermPerPage(unittest.TestCase):
    def test_no_posts_or_invitations(self):
        ops = (ROOT / OPS).read_text()
        self.assertNotIn('Couldn’t load your posts', ops)
        self.assertNotIn('Couldn’t load invitations', ops)


if __name__ == '__main__':
    unittest.main()
