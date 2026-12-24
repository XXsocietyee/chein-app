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
    def test_live_shop_row_opens_the_shop_page_or_nothing(self):
        search = strip_comments(read(L02 / 'Search.swift'))
        card = search.split('private func merchantCard(', 1)[1].split('private func sampleMerchantCard', 1)[0]
        self.assertIn('if let id = L02Live.shopID(item), L02Live.data?.l02ShopPage(id: id) != nil {', card)
        self.assertIn('chevron: false', card)
        self.assertNotIn('poi-detail', card)
        self.assertIn('session.open(L02Live.shopFrame, item: String(id))', search)

    def test_shop_frame_draws_only_the_live_page(self):
        catalog = strip_comments(read(L02 / 'Catalog.swift'))
        frame = catalog.split('case L02Live.shopFrame:', 1)[1].split('default:', 1)[0]
        self.assertIn('L02Live.data?.l02ShopPage(id: id)', frame)
        self.assertNotIn('Sample', frame)

    def test_adapter_uses_the_apps_shop_page(self):
        adapter = strip_comments(read(ROOT / 'App/CheinDataL02DiscoverLive.swift'))
        self.assertIn('AnyView(SearchMapMerchantDetailView(id: id, reader: session.searchMapReader))', adapter)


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
        self.assertIn('postPaging?.reading == nil, topicPaging?.reading == nil', likes)

    def test_live_more_picture_is_debug_only(self):
        sample = read(L02 / 'U3DiscoverLiveSample.swift').strip()
        self.assertTrue(sample.startswith('#if DEBUG'))
        self.assertTrue(sample.endswith('#endif'))
        self.assertIn('"my-likes": ["live", "live-empty", "live-more"]', sample)
        self.assertIn('my-likes@live-more', read(L02 / 'host-states.txt').split())
        self.assertIn('"live-more"]', read(L02 / 'Catalog.swift'))

    def test_task_and_appear_not_on_a_conditional_group(self):
        for name in ('SavedNotify.swift', 'Search.swift', 'L02SearchMapLive.swift', 'Catalog.swift'):
            src = strip_comments(read(L02 / name))
            self.assertIsNone(re.search(r'Group\s*\{\s*if[^}]*\}\s*\.(task|onAppear)', src), name)


if __name__ == '__main__':
    unittest.main()
