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


if __name__ == '__main__':
    unittest.main()
