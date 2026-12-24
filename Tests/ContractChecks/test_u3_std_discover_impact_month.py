"""U3 discover standard (12-23): impact-month (L01Frame/ImpactSafety.swift, L01ImpactMonthLive.swift) shows only what the
live recap gives and follows the approved HTML (proto/studio-1221 impact/impact.js `impact-month`).
Source guards (no Swift compiler here)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = 'CheinUI/Sources/L01Frame/ImpactSafety.swift'
LIVE = 'CheinUI/Sources/L01Frame/L01ImpactMonthLive.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


def month_page():
    return between(read(PAGE), 'struct ImpactMonthPage: View {', '\n    // MARK: empty')


class ImpactMonthKickerTests(unittest.TestCase):
    def test_live_kicker_only_from_the_loaded_recap(self):
        body = between(month_page(), 'private var dateLine: CheinCopy? {', '\n    }\n')
        live = body.split('guard let live else', 1)[1].split('\n', 1)[1]
        self.assertIn('if case .loaded(let value) = live, liveSignedIn {', live)
        self.assertNotIn('上海', live)
        self.assertNotIn('2026', live)
        self.assertTrue(live.rstrip().endswith('return nil'))

    def test_kicker_is_drawn_only_when_there_is_a_line(self):
        page = month_page()
        self.assertIn('if let dateLine {\n                    G1BKicker(text: dateLine)', page)
        self.assertNotIn('G1BKicker(text: dateLine)\n                if let live', page)


class ImpactMonthSignedOutTests(unittest.TestCase):
    def test_live_signed_out_detail_is_the_html_text(self):
        live = between(month_page(), 'private func liveBody(', 'switch value {')
        self.assertIn('detail: CheinCopy(zh: "登录后查看本月足迹", en: "Sign in to see this month")', live)
        self.assertNotIn('你这个月走过的路线', read(PAGE))


class ImpactMonthLiveListTests(unittest.TestCase):
    def test_route_list_has_no_helper_foot(self):
        routes = between(read(LIVE), 'private var routes: some View {', 'static func monthName')
        self.assertIn('G1BList {', routes)
        self.assertNotIn('foot:', routes)
        self.assertNotIn('这里只列出最近的路线', read(LIVE))


if __name__ == '__main__':
    unittest.main()
