"""G8-pages home-search parity: source contracts only (no Swift compile, no UI run).

Each assertion pins one FIX row of docs/parity-g8/pages/home-search.md against the WeChat
mini-program (pages/index, pages/search2, pages/search2/result) copy, order or state it mirrors.
"""
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class G8PagesHomeSearchParity(unittest.TestCase):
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

    # pages/index utils/index/home-greeting.js: 你好 / 你好，{昵称}.
    def test_home_greeting_is_mp_verbatim(self):
        core = read('Core/HomeSearchTabParity.swift')
        block = core.split('public static func greetingText(', 1)[1].split('public static func isPlaceholderNickname', 1)[0]
        self.assertIn('"你好"', block)
        self.assertIn('"你好，\\(trimmed)"', block)
        self.assertNotIn('今天去哪', block)

    # pages/index sec-reco head is the title alone; no 参加条件以详情为准 footnote.
    def test_editors_picks_head_has_no_footnote(self):
        view = read('App/HomeFeedView.swift')
        self.assertNotIn('Text("homeFeed.editorsPicksFootnote")', view)

    # pages/index sec-feed: v3-disc search + chips sit above the 主题 / 活动 tabs, always shown.
    def test_discovery_search_and_chips_precede_feed_tabs(self):
        view = read('App/HomeFeedView.swift')
        stream = view.split('@ViewBuilder private var streamSection: some View {', 1)[1]
        search = stream.index('CYFormSearchRow(prompt: Text("homeFeed.localSearch.prompt")')
        chips = stream.index('ForEach(HomeTopicChip.allCases')
        picker = stream.index('Picker(selection: $kind)')
        self.assertLess(search, chips)
        self.assertLess(chips, picker)
        self.assertNotIn('if kind == .topics, !model.pagination.items.isEmpty || !topicQuery.isEmpty {', stream)
        self.assertEqual(self.zh('homeFeed.localSearch.prompt'), '搜索路线、地标或氛围')

    # pages/index cy-empty 暂时没有主题 / 暂时没有活动: title only, no switch-tab action.
    def test_stream_empty_state_has_no_extra_action(self):
        view = read('App/HomeFeedView.swift')
        self.assertNotIn('homeFeed.empty.switchKind', view)
        self.assertCopy({'homeFeed.topicsEmpty': '暂时没有主题', 'homeFeed.activitiesEmpty': '暂时没有活动'})

    # home-action-banner.js R11 F-12: the banner title is the action; no second action label.
    def test_action_banner_slide_has_title_only(self):
        views = read('App/HomeSearchTabParityViews.swift')
        slide = views.split('private struct HomeActionBannerSlide: View {', 1)[1].split('private var titleText', 1)[0]
        self.assertNotIn('actionCapsule', slide)

    # search2/result publish(): failure copy by lane outcome.
    def test_search_result_failure_copy(self):
        view = read('App/GlobalSearchView.swift')
        self.assertIn('"searchMap.partialFailureNoResults"', view)
        self.assertIn('Text(LocalizedStringKey(Self.failureKey(value)))', view)
        self.assertCopy({
            'searchMap.allFailed': '搜索服务暂不可用，请重试',
            'searchMap.partialFailure': '部分搜索没有完成，结果可能不全',
            'searchMap.partialFailureNoResults': '部分搜索没有完成，请重试后再确认结果',
        })

    # search2/result cy-empty 没有找到 with sub="".
    def test_search_result_empty_has_no_tip(self):
        view = read('App/GlobalSearchView.swift')
        self.assertNotIn('GlobalSearchEmptyDescription(keyword: filter.keyword)', view)
        self.assertCopy({'globalSearch.empty': '没有找到', 'searchMap.refreshResults': '重新搜索'})

    # search2/result contentError: 内容搜索未完成，重试本页.
    def test_unified_content_failure_copy(self):
        mounts = read('App/SocialRoamMounts.swift')
        self.assertIn('Text("searchMap.unified.failed")', mounts)
        self.assertCopy({'searchMap.unified.failed': '内容搜索未完成，重试本页', 'searchMap.retryPage': '重试本页'})

    # search2 筛选 sheet: 开始日期 / 结束日期 and the primary 搜索 button.
    def test_search_filter_sheet_copy(self):
        self.assertCopy({
            'searchMap.startDate': '开始日期',
            'searchMap.endDate': '结束日期',
            'searchMap.apply': '搜索',
            'searchMap.resetFilters': '重置',
            'searchMap.dates': '日期',
            'searchMap.price': '价格',
            'searchMap.sort': '排序',
            'search.sort.recent': '最近',
        })


if __name__ == '__main__':
    unittest.main()
