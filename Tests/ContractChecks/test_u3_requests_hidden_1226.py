"""Owner's 1.0 list: the live inbox draws no 私信请求 row, also when the server marks a request."""
import pathlib
import unittest

L06 = pathlib.Path(__file__).resolve().parents[2] / 'CheinUI/Sources/L06Messages'


class RequestsHidden(unittest.TestCase):
    def test_live_inbox_has_no_request_row(self):
        rules = (L06 / 'IMRequests.swift').read_text(encoding='utf-8')
        self.assertIn('static func shown(live: Bool) -> Bool { !live }', rules)
        page = (L06 / 'IMListView.swift').read_text(encoding='utf-8')
        rows = page[page.index('private var pendingRequests:'):]
        self.assertIn('L06IMRequests.shown(live: live) else { return [] }', rows[:rows.index('\n    }\n')])
        self.assertEqual(page.count('L06IMRequests.Entry('), 1)
        entry = page.index('L06IMRequests.Entry(')
        self.assertIn('if !pendingRequests.isEmpty {', page[entry - 120:entry])


if __name__ == '__main__':
    unittest.main()
