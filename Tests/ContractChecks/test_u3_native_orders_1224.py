"""UI-3 native behaviour, orders lane (12-24): audit B numbers 3, 30, 28, 29, 24, 25, 11-15.

Source guards for CheinUI/Sources/L13Orders: each fails when its fault comes back.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L13 = 'CheinUI/Sources/L13Orders/'


def read(name):
    return (ROOT / (L13 + name)).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class SupportSheetClosesBeforePushTests(unittest.TestCase):
    """No. 3: 投诉建议 / 在线客服 close the 联系客服 sheet before the page is pushed."""

    def test_each_pushing_service_row_closes_the_sheet_first(self):
        rows = body(read('Screen.swift'), 'private var serviceRows: some View', 'private func ruleLine')
        for page in ('session.go("channel-chat"', 'session.go("complaint")'):
            at = rows.index(page)
            opened = rows.rfind('service(L13Copy.', 0, at)
            self.assertIn('session.sheet = nil', rows[opened:at], page)


class ComingBackKeepsTheShownListTests(unittest.TestCase):
    """No. 30: a re-read on coming back never swaps a shown list or order for the skeleton."""

    PAGES = (
        ('OrderListView.swift', 'let shown: Bool = isLive && !session.orders.isEmpty'),
        ('OrderDetailView.swift', 'let shown: Bool = !L13OrderDetailStates.covers(live)'),
        ('TicketViews.swift', 'let shown: Bool = live == "normal" && session.liveTickets != nil'),
        ('CouponViews.swift', 'let shown: Bool = live == "normal" && session.liveCoupons != nil'),
    )

    def test_the_skeleton_only_when_nothing_is_shown(self):
        for name, guard in self.PAGES:
            reload = body(read(name), 'private func reloadLive() async {', '\n    }\n')
            self.assertIn(guard, reload, name)
            for line in reload.splitlines():
                if re.search(r'live = (focus == nil \? )?"loading"', line):
                    self.assertTrue(line.strip().startswith('if !shown') or 'focus' in line, (name, line))
            self.assertNotRegex(reload, r'\n        live = "loading"\n', name)

    def test_a_failed_read_keeps_what_is_shown(self):
        self.assertIn('live = (next == "error" && shown) ? "partial" : next', read('OrderListView.swift'))
        self.assertIn('live = (next == "error" && shown) ? "stale" : next', read('OrderDetailView.swift'))
        for name in ('TicketViews.swift', 'CouponViews.swift'):
            reload = body(read(name), 'private func reloadLive() async {', '\n    }\n')
            self.assertIn('if shown && next == "error" { return }', reload, name)


if __name__ == '__main__':
    unittest.main()
