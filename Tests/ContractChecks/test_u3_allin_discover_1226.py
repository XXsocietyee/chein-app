"""UI-3 (12-26): all-in pass over the discover pages (handoff/review-1222/u3-allin-1226/brief.md, area discover).
Source guards: there is no Swift compiler here; the date order and the reason rule have Swift tests
(U3AllinDiscover1226Tests in L02SearchMapLiveTests.swift)."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'


def read(name):
    return (L02 / name).read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def between(source, start, end):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


class HomeFeed(unittest.TestCase):
    def setUp(self):
        self.page = strip_comments(read('HomeFeed.swift'))

    def test_live_refresh_toast_only_when_every_read_answered(self):
        body = between(self.page, 'private func pullRefresh() async {', 'session.say(CheinCopy(zh: "已刷新", en: "Up to date"), lang)\n        try?')
        live = between(body, 'await loadLive()', 'return')
        self.assertIn('if liveFailed.isEmpty && mode != "error" {', live)
        self.assertLess(live.index('if liveFailed.isEmpty'), live.index('已刷新'))
        self.assertLess(live.index('if liveFailed.isEmpty'), live.index('settleTicks += 1'))

    def test_live_empty_states_offer_no_city_switch(self):
        live_empty = between(self.page, 'live == "empty" && isLive {', '} else if live == "empty" {')
        self.assertNotIn('switchCity', live_empty)
        self.assertNotIn('citySheet', live_empty)
        rails = between(self.page, 'isLive && recoTopics.isEmpty {', '} else {\n                ScrollView')
        self.assertNotIn('switchCity', rails)
        near = between(self.page, 'isLive && nearbyTopics.isEmpty && upcomingItems.isEmpty {', 'CheinSealList(nearRows)')
        self.assertNotIn('switchCity', near)


class TopicList(unittest.TestCase):
    def test_failed_next_page_offers_retry_not_the_end(self):
        page = strip_comments(read('TopicActivity.swift'))
        failed = between(page, 'case .failed(let message):', 'case .loading:')
        self.assertIn('liveMoreFailed = (liveMore || liveMoreFailed)', failed)
        self.assertLess(failed.index('liveMoreFailed ='), failed.index('liveMore = false'))
        footer = between(page, 'private var listBody: some View {', 'private var cards')
        self.assertIn('if liveMoreFailed {', footer)
        self.assertIn('L02TACopy.moreRetry', footer)
        self.assertIn('await loadLive(reset: false)', between(footer, 'if liveMoreFailed {', '} else {'))
        self.assertIn('static let moreRetry = CheinCopy(zh: "更多主题加载失败，点按重试"', page)


class FixedCirclesCapTheirLetters(unittest.TestCase):
    def test_caps(self):
        cases = [
            ('G1CMerchantIntro.swift', '.frame(width: 26, height: 26)'),
            ('G1DMapArt.swift', '.frame(width: L02MCMetric.pin, height: L02MCMetric.pin)'),
            ('L02SNKit.swift', '.frame(width: size, height: size)\n        .clipShape(Circle())'),
            ('SavedNotify.swift', '.background { iconFill.clipShape(Circle()) }'),
        ]
        for name, anchor in cases:
            source = strip_comments(read(name))
            self.assertIn(anchor, source, name)
            after = source.split(anchor, 1)[1][:200]
            self.assertIn('.dynamicTypeSize(...DynamicTypeSize.xxxLarge)', after, name)

    def test_notice_title_stacks_at_accessibility_sizes(self):
        page = strip_comments(read('SavedNotify.swift'))
        row = between(page, 'private struct L02SNNoticeRow: View {', '\nstruct ')
        self.assertIn('typeSize.isAccessibilitySize', between(row, 'private var titleLayout: AnyLayout {', 'private var titleLine'))
        self.assertIn('titleLayout {', between(row, 'private var titleLine: some View {', 'private var bodyLine'))


class Reasons(unittest.TestCase):
    def test_reason_rule(self):
        session = strip_comments(read('Session.swift'))
        rule = between(session, 'enum L02Reason {', '\n}\n')
        for part in ('text.count <= 80', '"exception"', '"error"', 'hasChinese(text)', 'CheinCopy(zh: text, en: general.en)'):
            self.assertIn(part, rule)

    def test_pages_use_it(self):
        square = strip_comments(read('Square.swift'))
        self.assertNotIn('return CheinCopy(zh: message, en: message)', square)
        self.assertIn('L02Reason.copy(message', between(square, 'private func writeFailure(_ result: L02LiveWrite) -> CheinCopy {', '\n    }\n'))
        saved = strip_comments(read('SavedNotify.swift'))
        notices = between(saved, 'struct L02Notifications: View {', 'private struct L02SNNoticeRow')
        self.assertIn('case .failed(let message):', between(notices, 'private func writeFailure(_ result: L02LiveWrite) -> CheinCopy {', '\n    }\n'))


class MyLikes(unittest.TestCase):
    def setUp(self):
        saved = strip_comments(read('SavedNotify.swift'))
        self.page = between(saved, 'struct L02MyLikes: View {', '\nstruct L02Notifications')

    def test_unanswered_unsave_comes_back_on_the_next_read(self):
        unsave = between(self.page, 'private func unsave(_ key: String) {', 'private func loadMore')
        self.assertIn('unconfirmed.insert(key)', between(unsave, 'case .unknown:', 'case .signInRequired:'))
        load = between(self.page, 'private func loadLive(first: Bool) async {', 'private func retry()')
        first = between(load, 'case .loaded, .empty:', 'case .failed, .loading:')
        self.assertIn('session.hiddenFavs.remove(key)', first)
        self.assertIn('unconfirmed.removeAll()', first)

    def test_signed_out_and_reason_lines(self):
        unsave = between(self.page, 'private func unsave(_ key: String) {', 'private func loadMore')
        self.assertIn('请先登录', between(unsave, 'case .signInRequired:', 'case .failed(let message):'))
        self.assertIn('L02Reason.copy(message', between(unsave, 'case .failed(let message):', '\n            }\n'))


class BackFromSettings(unittest.TestCase):
    def test_notify_settings_rereads_on_active(self):
        saved = strip_comments(read('SavedNotify.swift'))
        page = between(saved, 'struct L02NotifySettings: View {', '\nstruct L02SavedShare')
        self.assertIn('@Environment(\\.scenePhase) private var scenePhase', page)
        hook = between(page, '.onChange(of: scenePhase) { _, next in', '}\n        }')
        self.assertIn('next == .active', hook)
        self.assertIn('await readLivePush()', hook)

    def test_search_map_brings_locate_back(self):
        page = strip_comments(read('L02SearchMapLive.swift'))
        self.assertIn('@Environment(\\.scenePhase) private var scenePhase', page)
        hook = between(page, '.onChange(of: scenePhase) { _, next in', '}\n')
        self.assertIn('L02Live.data?.l02LocationAllowed == true', hook)
        self.assertIn('denied = false', between(page, '.onChange(of: scenePhase) { _, next in', '\n        }\n'))

    def test_area_count_not_said_for_offline_kept_results(self):
        page = strip_comments(read('L02SearchMapLive.swift'))
        area = between(page, 'private func searchArea() {', 'private func runSearch()')
        self.assertIn('&& !offlineKept', area)
        self.assertLess(area.index('!offlineKept'), area.index('这片区域有'))


class SearchDates(unittest.TestCase):
    def test_query_orders_the_days(self):
        data = strip_comments(read('L02DiscoverData.swift'))
        custom = between(data, 'case "3":', 'default:')
        self.assertIn('first > last', custom)

    def test_day_is_clamped_to_the_month(self):
        page = strip_comments(read('Search.swift'))
        commit = between(page, 'private func commitDate(_ key: String) {', '\n    }\n')
        self.assertIn('range(of: .day, in: .month', commit)
        self.assertIn('min(max(day, 1), last)', commit)


class SquareLive(unittest.TestCase):
    def setUp(self):
        self.page = strip_comments(read('Square.swift'))

    def test_no_follow_on_a_live_post(self):
        self.assertIn('if !own && livePost == nil { followPill }', self.page)
        self.assertIn('!item.removed && livePost == nil {\n                followBadge(item)', self.page)

    def test_reply_and_delete_say_so_before_the_sheet(self):
        # u3-allin2-square-1226: a live post now goes to post-detail before reply or delete can be tapped, so no
        # "not available" message is left on this page (test_u3_allin2_square_1226.py guards the hand-over).
        loaded = between(self.page, 'case .loaded(let post):', 'case .empty:')
        self.assertIn('session.replaceFrame("post-detail", params: next)', loaded)
        self.assertNotIn('notLiveYet', self.page)
        self.assertNotIn('暂时还不能用', self.page)


if __name__ == '__main__':
    unittest.main()
