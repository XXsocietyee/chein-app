"""QA-390 (12-24): event page > ⋯ > 举报活动 opened nothing. App Review Guideline 1.2 needs a working report.

Both steps were system menus on the same ⋯ button (`.cheinActions` twice). 举报活动 opened the second one while the first
was still closing, and the system dropped it. The reasons now open in the kit host (`CheinActionsHost`), which waits
until the first menu has left the screen.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L11 = ROOT / 'CheinUI/Sources/L11Checkout'
KIT = ROOT / 'CheinUI/Sources/CheinDesign/CheinPopupHost.swift'


def code(path):
    """The file without its comment lines."""
    lines = path.read_text(encoding='utf-8').splitlines()
    return '\n'.join(line for line in lines if not line.lstrip().startswith('//'))


def body(source, start):
    """From `start` to the end of its block, by indentation."""
    at = source.index(start)
    indent = re.match(r' *', source[source.rfind('\n', 0, at) + 1:]).group(0)
    return source[at:source.index(f'\n{indent}}}', at)]


class EventReportOpensTests(unittest.TestCase):
    def setUp(self):
        self.share = code(L11 / 'L11LiveShare.swift')

    def test_the_more_button_carries_one_system_menu(self):
        # Moved for ui/u3-menus-pins-1224 (QA-390, second half): the ⋯ carries no system menu of its own any more; the
        # menu is the kit host on the page, opened at the ⋯ by its mark, and it opens nothing but the menu.
        self.assertNotIn('struct L11LiveMenuAnchor', self.share)
        button = body(self.share, 'struct L11LiveToolButton: View {')
        self.assertNotIn('.cheinActions(', button)
        self.assertIn('{ tool = .menu }\n                .cheinMenuSource()', button)
        tools = body(self.share, 'struct L11LiveTools: ViewModifier {')
        host = body(tools, '@ViewBuilder private var menuHost: some View {')
        self.assertIn('CheinActionsHost(actions: menu, onClose: closeMenu)', host)
        self.assertNotIn('.report', host)

    def test_the_reasons_open_in_the_host_that_waits(self):
        tools = body(self.share, 'struct L11LiveTools: ViewModifier {')
        self.assertIn('.overlay(alignment: .bottom) { reasonsHost }', tools)
        host = body(tools, '@ViewBuilder private var reasonsHost: some View {')
        self.assertIn('if tool == .report {', host)
        self.assertIn('CheinActionsHost(', host)
        self.assertIn('actions: reasons', host)
        self.assertIn('onClose: closeReasons', host)

    def test_the_row_asks_a_guest_to_sign_in_and_opens_the_reasons_for_a_member(self):
        self.assertRegex(self.share, r't\("举报活动", "Report event"\), role: \.destructive\) \{ askReport\(\) \}')
        ask = body(self.share, 'private func askReport() {')
        self.assertIn('L11LiveReport.step(CheinSafety.data)', ask)
        self.assertIn('signIn()', ask)
        # 28 on a phone: the reasons were still dropped, so the row waits for the menu like 分享活动.
        self.assertIn('openAfterMenu(.report)', ask)
        self.assertNotIn('tool = .report', ask)
        detail = code(L11 / 'L11LiveDetail.swift')
        self.assertIn('L11LiveTools(request: shareRequest, tool: $tool, topic: topicOpener, signIn: { go(L11Dest("login")) })', detail)

    def test_a_reason_sends_the_report_and_a_failure_is_said(self):
        reasons = body(self.share, 'private var reasons: [CheinPopupAction] {')
        self.assertIn('report(reason)', reasons)
        send = body(self.share, 'private func report(_ reason: CheinCopy) {')
        self.assertIn('await L11LiveReport.send(reason, id: id, safety: CheinSafety.data)', send)
        self.assertIn('CheinSafety.failureText(result)', send)
        self.assertNotIn('else { return }', send)
        rule = body(self.share, 'static func send(')
        self.assertIn('safety.report(.activity(id: number), reason: reason.zh', rule)

    def test_view_my_ticket_names_the_event(self):
        detail = code(L11 / 'L11LiveDetail.swift')
        self.assertIn('go(L11Dest("ticket-wallet", params: L11LiveIDs.walletParams(event: id)))', detail)
        wallet = code(ROOT / 'CheinUI/Sources/L13Orders/TicketViews.swift')
        self.assertIn('$0.eventID == event', body(wallet, 'static func focusIndex('))
        live = code(ROOT / 'App/CheinDataL13OrdersLive.swift')
        self.assertIn('eventID: activity ? row.ownerID.map { String($0) } : nil', live)

    def test_the_kit_host_waits_for_a_closing_menu(self):
        kit = code(KIT)
        opens = body(kit, 'private func openWhenClear() {')
        self.assertIn('guard CheinSystemPopupGate.isBusy else { return open() }', opens)
        self.assertIn('openAfterClose(request: mount.request)', opens)

    def test_no_view_of_these_pages_carries_two_system_menus(self):
        chained = re.compile(r'\.cheinActions\((?:[^\n]*)\)\n\s*\.(?:cheinActions|confirmationDialog)\(')
        for path in sorted(L11.glob('*.swift')):
            self.assertIsNone(chained.search(code(path)), path.name)


if __name__ == '__main__':
    unittest.main()
