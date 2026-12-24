"""UI-3 (12-24, batch 28): shop rows of 搜索结果 and 我的收藏 paging. Source guards (no Swift compiler here); the pure
parts are tested in CheinUI/Tests/L02DiscoverTests (L02SearchShopTests, L02SavedPagingTests)."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


class ShopRowTests(unittest.TestCase):
    def test_live_shop_row_stays_plain(self):
        # Review of #1052 (ui-3): no swapped native page; the way into poi-detail with a shop id comes from ui-1 later.
        for path in (L02 / 'Search.swift', L02 / 'Catalog.swift', L02 / 'L02DiscoverData.swift',
                     ROOT / 'App/CheinDataL02DiscoverLive.swift'):
            src = strip_comments(read(path))
            for banned in ('l02ShopPage', 'l02-shop', 'shopFrame', 'SearchMapMerchantDetailView'):
                self.assertNotIn(banned, src, f'{path.name}: {banned}')


class SavedPagingTests(unittest.TestCase):
    def test_adapter_reads_further_pages(self):
        adapter = strip_comments(read(ROOT / 'App/CheinDataL02DiscoverSocialLive.swift'))
        self.assertIn('func savedPage(kind: String, page: Int, size: Int)', adapter)
        self.assertIn('reader.favoritePosts(pageNumber: page, pageSize: size)', adapter)
        self.assertIn('reader.favoriteTopics(pageNumber: page, pageSize: size)', adapter)
        self.assertIn('scope: scope.uuidString', adapter)

    def test_page_uses_the_pure_paging(self):
        page = strip_comments(read(L02 / 'SavedNotify.swift'))
        likes = page.split('struct L02MyLikes: View {', 1)[1].split('\nstruct ', 1)[0]
        for part in ('L02SavedPaging(size: L02LiveSaved.pageSize', '.begin()', '.receive(ticket:', '.fail(ticket:',
                     '.removed(id)', 'case .accountChanged:', 'data.savedPage(kind: kind, page: read.page'):
            self.assertIn(part, likes, part)
        self.assertIn('CheinCopy(zh: "加载失败"', likes)
        # Review point 4: each list has its own read; one list's read never blocks the other.
        load = likes.split('private func loadMore(_ kind: String) {', 1)[1].split('\n    }\n', 1)[0]
        self.assertNotIn('topicPaging?.reading == nil', load)
        self.assertNotIn('postPaging?.reading == nil', load)
        self.assertIn('guard let read = paging?.begin() else { return }', load)
        # Review point 3: lazy stacks from the scroll view to the cards, so .onAppear means on screen.
        self.assertIn('ScrollView {\n            LazyVStack(alignment: .leading, spacing: 0) {\n                CheinPaperSegmented', re.sub(r'\n\s*//[^\n]*', '', read(L02 / 'SavedNotify.swift')))
        self.assertIn('LazyVStack(spacing: CheinRadius.s + CheinRadius.xs / 4) {\n                if tab == 0 {', likes)

    def test_late_rows_show_at_once(self):
        # ui-3 (12-24): a lazy row from index 9 on shows at once while scrolling; the first nine keep the entrance.
        kit = strip_comments(read(L02 / 'L02SNKit.swift'))
        rise = kit.split('struct L02SNRise:', 1)[1].split('\nextension View', 1)[0]
        self.assertIn('static let entering = 9', rise)
        self.assertIn('private var shown: Bool { on || reduceMotion || index >= Self.entering }', rise)
        self.assertIn('guard !on, index < Self.entering else { return }', rise)

    def test_no_empty_state_while_the_server_has_more(self):
        # ui-3 (12-24): 暂无收藏 only once the paging ended; before that the page reads on and shows the loading row.
        page = strip_comments(read(L02 / 'SavedNotify.swift'))
        self.assertIn('if currentIDs.isEmpty, let paging = currentPaging, !paging.showsEmpty {', page)
        # Moved (ui-3 12-24, discover rows): the button 加载更多 after five reads in a row sits between the two.
        self.assertIn('if paging.failed { moreFailedRow } else if paging.waitsForTap { loadMoreRow } else { loadingRow }', page)
        self.assertIn('.onChange(of: currentIDs.isEmpty) { _, empty in', page)
        self.assertIn('paging?.resumeWhenNothingShows()', page)
        self.assertLess(page.index('!paging.showsEmpty {'), page.index('L02SNStateBox(symbol: "tray", title: emptyTitle.text(lang))'))
        self.assertIn('var showsEmpty: Bool { ended }', strip_comments(read(L02 / 'L02SavedPaging.swift')))

    def test_live_more_picture_is_debug_only(self):
        sample = read(L02 / 'U3DiscoverLiveSample.swift').strip()
        self.assertTrue(sample.startswith('#if DEBUG'))
        self.assertTrue(sample.endswith('#endif'))
        self.assertIn('"my-likes": ["live", "live-empty", "live-more"]', sample)
        self.assertIn('my-likes@live-more', read(L02 / 'host-states.txt').split())
        self.assertIn('"live-more"]', read(L02 / 'Catalog.swift'))

    def test_task_and_appear_not_on_a_conditional_group(self):
        for name in ('SavedNotify.swift', 'L02SearchMapLive.swift'):
            src = strip_comments(read(L02 / name))
            self.assertIsNone(re.search(r'Group\s*\{\s*if[^}]*\}\s*\.(task|onAppear)', src), name)


if __name__ == '__main__':
    unittest.main()
