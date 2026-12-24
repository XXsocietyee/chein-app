"""UI-3 discover standard (12-23): search / search-results are honest when live.
Source guards (no Swift compiler here)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SEARCH = 'CheinUI/Sources/L02Discover/Search.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class SearchLiveHonestyTests(unittest.TestCase):
    def setUp(self):
        self.src = read(SEARCH)

    def test_live_merchant_row_has_no_way_into_poi_detail(self):
        # Batch 28: a live shop row opens the app's shop page by its server id, or is plain; never poi-detail.
        card = between(self.src, 'private func merchantCard(_ item: L02Result) -> some View {', 'private func sampleMerchantCard(')
        live = card.split('if isLive {', 1)[1].split('sampleMerchantCard(item)', 1)[0]
        self.assertIn('if let id = L02Live.shopID(item), L02Live.data?.l02ShopPage(id: id) != nil {', live)
        plain = live.split('} else {', 1)[1]
        self.assertIn('rowBody(item, note: item.label.l02(lang), chevron: false)', plain)
        self.assertNotIn('Button', plain)
        self.assertNotIn('open(', plain)
        self.assertNotIn('poi-detail', live)
        self.assertNotIn('营业中', live)
        self.assertIn('sampleMerchantCard(item)', card)
        # Samples keep the prototype row and 到店权益.
        sample = between(self.src, 'private func sampleMerchantCard(', 'private func rowBody(')
        self.assertIn('商家 · 营业中', sample)
        self.assertIn('到店权益', sample)

    def test_category_retry_and_clear_alert_follow_the_html(self):
        # proto/pages/home-search/zzz-a1-1219f.js:304 / :307
        self.assertIn('CheinCopy(zh: "点按重试", en: "Tap to retry")', self.src)
        self.assertNotIn('轻点重试', self.src)
        self.assertNotIn('只清除这台设备上最近 10 条搜索记录', self.src)
        alert = between(self.src, 'isPresented: $confirmClear) {', '.l02Screen()')
        self.assertNotIn('message:', alert)

    def test_live_has_no_sort_that_is_never_sent(self):
        self.assertIn('let ordered = isLive || session.filter.recent ? base : base.reversed()', self.src)
        sheet = between(self.src, 'struct L02FilterSheet: View {', '// MARK: sections')
        self.assertIn('private var isLive: Bool { L02Live.data != nil }', sheet)
        guarded = between(sheet, 'if !isLive {', 'actions')
        self.assertIn('heading(CheinCopy(zh: "排序", en: "Sort"))', guarded)
        self.assertEqual(self.src.count('heading(CheinCopy(zh: "排序", en: "Sort"))'), 1)

    def test_live_date_wheel_follows_this_year(self):
        self.assertIn('value: $year, range: yearRange)', self.src)
        self.assertNotIn('range: 2026...2027)', self.src)
        years = between(self.src, 'private var yearRange: ClosedRange<Int> {', '\n    }\n')
        self.assertIn('guard isLive else { return 2026...2027 }', years)
        self.assertIn('return now...(now + 1)', self.src)
        self.assertIn('apply(value.isEmpty ? seedDate(key) : value)', self.src)
        seed = between(self.src, 'private func seedDate(_ key: String) -> String {', '\n    }\n')
        self.assertIn('guard isLive else { return key == "start" ? "2026-12-12" : "2026-12-14" }', seed)

    def test_sample_empty_keyword_is_a_plausible_word(self):
        self.assertIn('static let noMatch = "冰雕"', self.src)
        self.assertIn('state == "empty" ? L02SearchSample.noMatch : "路线"', self.src)
        self.assertNotIn('"zzz" : "路线"', self.src)
        self.assertIn('return v.hasPrefix(L02SearchSample.noMatch) ||', self.src)


if __name__ == '__main__':
    unittest.main()
