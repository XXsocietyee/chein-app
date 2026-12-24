"""UI-3 (12-24, batch 28): discover rows (handoff/review-1222/native-briefs-1224/discover-rows.md).
Source guards: there is no Swift compiler here; the paging rule itself has Swift tests (L02SavedPagingTests)."""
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


def block(source, start, end='\n    }\n'):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


def my_likes():
    page = strip_comments(read(L02 / 'SavedNotify.swift'))
    return block(page, 'struct L02MyLikes: View {', '\nstruct ')


class SavedPageWithNoVisibleRow(unittest.TestCase):
    """Part 1: an answer that adds no visible row while the server has more reads on, at most five times."""

    def test_the_rule_is_one_static_function(self):
        paging = strip_comments(read(L02 / 'L02SavedPaging.swift'))
        self.assertIn('static let ownReads = 5', paging)
        self.assertIn('static func follow(_ answer: Answer, visible: Int, ended: Bool, readsInARow: Int) -> Follow {', paging)
        self.assertIn('guard reading == nil, !ended, !failed, !waitsForTap else { return nil }', paging)
        tests = read(ROOT / 'CheinUI/Tests/L02DiscoverTests/L02SavedPagingTests.swift')
        for name in ('aPageWithAVisibleRowWaits', 'oneEmptyPageReadsOn', 'fiveEmptyPagesOfferLoadMore',
                     'theEndOfTheListWaits', 'aStaleTicketChangesNothing'):
            self.assertIn(f'@Test func {name}()', tests, name)

    def test_the_page_reads_on_after_a_page_with_no_visible_row(self):
        likes = my_likes()
        load = block(likes, 'private func loadMore(_ kind: String) {')
        self.assertIn('current.note(answer, visible: visibleCount(fresh, kind: kind))', load)
        self.assertIn('if next == .readOn { loadMore(kind) }', load)
        # The count is kept before the paging is stored, so the next read sees it.
        self.assertLess(load.index('current.note(answer'), load.index('store(current, kind)'))

    def test_visible_means_after_every_filter(self):
        likes = my_likes()
        self.assertIn('@ObservedObject private var blocked = CheinBlocked.shared', likes)
        self.assertIn('(livePosts ?? L02Favs.posts).filter { showsPost($0.id) }', likes)
        self.assertIn('!session.hiddenFavs.contains(Self.favKey("post", id)) && !blocked.contains(liveAuthors[id])', likes)
        self.assertIn('return fresh.filter { !session.hiddenFavs.contains(Self.favKey("topic", $0)) }.count', likes)

    def test_load_more_after_five_and_the_count_starts_again(self):
        likes = my_likes()
        self.assertIn('} else if let paging = currentPaging, paging.waitsForTap {\n                loadMoreRow', likes)
        row = block(likes, 'private var loadMoreRow: some View {')
        self.assertIn('Button { tapMore() } label: {', row)
        self.assertIn('Text(L02MCCopy.loadMore.text(lang))', row)
        self.assertIn('.buttonStyle(L02PressStyle())', row)
        tab = block(likes, '.onChange(of: tab) { _, _ in', '\n        }\n')
        self.assertIn('postPaging?.tapMore()', tab)
        self.assertIn('topicPaging?.tapMore()', tab)

    def test_the_reader_sends_the_author(self):
        # Without the member id no saved post is ever by a blocked person; the argument is the last of the init.
        adapter = strip_comments(read(ROOT / 'App/CheinDataL02DiscoverSocialLive.swift'))
        saved = block(adapter, 'private static func savedPost(_ row: SquarePost) -> L02LiveSavedPost {')
        self.assertIn('legacy: row.generation == .legacySquare, authorID: row.memberID > 0 ? row.memberID : nil)', saved)
        data = strip_comments(read(L02 / 'L02DiscoverSocialData.swift'))
        self.assertIn('authorAvatar: String? = nil, legacy: Bool = false, authorID: Int? = nil) {', data)


class ShopRowOpensItsPage(unittest.TestCase):
    """Part 2: a live shop row with a usable shop id opens poi-detail with only merchantId."""

    def setUp(self):
        self.search = strip_comments(read(L02 / 'Search.swift'))

    def test_the_parameter_is_only_merchant_id(self):
        way = block(strip_comments(read(L02 / 'L02DiscoverData.swift')), 'enum L02ShopWay {', '\n}\n')
        self.assertIn('return ["merchantId": String(id)]', way)
        self.assertIn('let id = Int(raw), id > 0 else { return nil }', way)
        self.assertNotIn('"id"', way)
        self.assertNotIn('"poiId"', way)
        opener = block(self.search, 'private func open(_ item: L02Result) {')
        self.assertIn('let shop: [String: String]? = isLive && item.type == "merchant" ? L02ShopWay.params(item.item) : nil', opener)
        self.assertIn('session.open(CheinLink.to("poi-detail"), params: shop)\n                return', opener)
        # It goes before the push that sends `id`.
        self.assertLess(opener.index('params: shop)'), opener.index('session.open(destination(item), item: item.item ?? item.id)'))

    def test_the_row_looks_like_the_other_rows_that_open(self):
        card = block(self.search, 'private func merchantCard(_ item: L02Result) -> some View {', 'private func sampleMerchantCard(')
        way = card.split('if isLive, L02ShopWay.params(item.item) != nil {', 1)[1].split('} else if isLive {', 1)[0]
        self.assertIn('tapCard(item, label: CheinCopy(zh: "查看商家：', way)
        self.assertIn('rowBody(item, note: item.label.l02(lang), chevron: true)', way)
        plain = card.split('} else if isLive {', 1)[1].split('} else {', 1)[0]
        self.assertIn('rowBody(item, note: item.label.l02(lang), chevron: false)', plain)
        self.assertNotIn('tapCard', plain)
        self.assertNotIn('Button', plain)
        # The comment that said there is no way in is gone.
        self.assertNotIn('has no way in', read(L02 / 'Search.swift'))

    def test_the_map_opens_a_shop_without_a_place_the_same_way(self):
        live = strip_comments(read(L02 / 'L02SearchMapLive.swift'))
        dest = block(live, 'static func destination(_ place: L02SMPlace')
        self.assertIn('if place.kind == .shop, let shop = L02ShopWay.params(place.shopID) { return .shop(shop) }', dest)
        self.assertIn('return .placeCard(params)', dest)
        self.assertIn('case .shop(let params):', live)
        self.assertIn('session.open(CheinLink.to("poi-detail"), params: params)', live)
        self.assertIn('shopID: point.merchantID.trimmingCharacters(in: .whitespacesAndNewlines)', live)
        # The city nodes hand over their shop id (the last argument of L02LiveMapPoint.init).
        adapter = strip_comments(read(ROOT / 'App/CheinDataL02DiscoverLive.swift'))
        self.assertIn('cover: node.imageURL,\n                    merchantID: node.merchantID.map(String.init) ?? ""\n                ))', adapter)
        data = strip_comments(read(L02 / 'L02DiscoverData.swift'))
        self.assertIn('cover: String? = nil, merchantID: String = "") {', data)


if __name__ == '__main__':
    unittest.main()
