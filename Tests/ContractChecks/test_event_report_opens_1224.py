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
        anchor = body(self.share, 'struct L11LiveMenuAnchor: ViewModifier {')
        self.assertEqual(anchor.count('.cheinActions('), 1)
        self.assertNotIn('.report', anchor)

    def test_the_reasons_open_in_the_host_that_waits(self):
        tools = body(self.share, 'struct L11LiveTools: ViewModifier {')
        self.assertIn('.overlay(alignment: .bottom) { reasonsHost }', tools)
        host = body(tools, '@ViewBuilder private var reasonsHost: some View {')
        self.assertIn('if tool == .report {', host)
        self.assertIn('CheinActionsHost(', host)
        self.assertIn('actions: reasons', host)
        self.assertIn('onClose: closeReasons', host)

    def test_the_row_opens_the_step_and_a_reason_sends_the_report(self):
        self.assertRegex(self.share, r't\("举报活动", "Report event"\), role: \.destructive\) \{ tool = \.report \}')
        reasons = body(self.share, 'private var reasons: [CheinPopupAction] {')
        self.assertIn('report(reason.zh)', reasons)
        self.assertIn('safety.report(.activity(id: id)', self.share)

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
