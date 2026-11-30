"""G2 pages-player parity: source contracts only (no Swift compile, no UI run).

Each assertion pins one fix recorded in docs/parity-g2/pages-player.md against the
WeChat mini-program (chengyinhub-xcx) copy or route it mirrors.
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G2PagesPlayerParity(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.catalog = json.loads(read('Resources/Localizable.xcstrings'))['strings']

    def zh(self, key):
        return self.catalog[key]['localizations']['zh-Hans']['stringUnit']['value']

    def en(self, key):
        return self.catalog[key]['localizations']['en']['stringUnit']['value']

    def assertCopy(self, expected):
        for key, value in expected.items():
            with self.subTest(key=key):
                self.assertEqual(self.zh(key), value)
                self.assertTrue(self.en(key).strip())

    # square/detail: legacy api/creativesquare/info answers 410, MP reads api/v1/community/posts/{id}.
    def test_square_detail_deep_link_reads_community_v1(self):
        screen = read('App/MPReviewedPageScreen.swift')
        block = screen.split('case "pages/square/detail/index":', 1)[1].split('case "', 1)[0]
        self.assertIn('SquareDetailView(id: id, contentGeneration: .communityV1,', block)

    # search2 / search2/result / searchmap verbatim copy.
    def test_search_and_map_copy(self):
        self.assertCopy({
            'searchMap.placeholder.player': '搜索主题、活动、俱乐部、商家',
            'searchMap.allFailed': '搜索服务暂不可用，请重试',
            'searchMap.partialFailure': '部分搜索没有完成，结果可能不全',
            'searchMap.w208.capsule.failed': '加载失败，点这里重试',
            'searchMap.w208.sheet.failed': '活动加载失败',
            'searchMap.w208.sheet.refreshingNodes': '正在更新商家节点…',
            'mapPagination.failed': '更多活动加载失败',
        })

    # talent/list 帖文 tab: cy-empty title="还没有帖文" regardless of joined clubs.
    def test_discover_feed_empty_title(self):
        view = read('App/ClubCommunityViews.swift')
        block = view.split('if clubID == nil, snapshot.posts.isEmpty {', 1)[1].split('} else if', 1)[0]
        self.assertIn('ContentUnavailableView("club.tab.feed.empty"', block)
        self.assertCopy({'club.tab.feed.empty': '还没有帖文'})

    # subpackageMember order / invoice / points-history.
    def test_member_order_invoice_points_routes(self):
        screen = read('App/MPReviewedPageScreen.swift')
        order = screen.split('case "subpackageMember/order/order":', 1)[1].split('case "', 1)[0]
        self.assertIn('reviewedID(query, key: "detailId") { SessionOwnedOrderDetailView(session: session, id: id) }', order)
        edit = screen.split('case "subpackageMember/invoice-title-edit/index":', 1)[1].split('default:', 1)[0]
        self.assertIn('InvoiceLaunchTitleEditLink(model: $0, titleID: Int64(id)', edit)
        history = read('App/InvoiceLaunchHistoryView.swift')
        self.assertIn('row.status.playerState == .issuing ? "detailTag.issuing" : row.status.labelKey', history)
        wallet = read('App/WalletCommerceViews.swift')
        self.assertIn('if points, let change = row.changePoints, change.value == 0 { return false }', wallet)
        self.assertCopy({'orderLifecycle.state.refunding': '正在退款',
                         'profile.orderParity.refundApplication.review': '退款审核中',
                         'playerJourney.parity.state.activityCancelled': '活动已取消'})


if __name__ == '__main__':
    unittest.main()
