"""U3 discover standard (12-23): topic-list and activity-list (L02Discover/TopicActivity.swift) follow the approved HTML
(proto/studio-1221 home-search/zzz-a1-1219f.js `topic-list` / `activity-list`) and stay honest when live.
Source guards (no Swift compiler here)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = 'CheinUI/Sources/L02Discover/TopicActivity.swift'


def read(path=SOURCE):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


def topic_list():
    return between(read(), 'struct L02TopicList: View {', '\nprivate struct L02TAPaperChip')


def activity_list():
    return between(read(), 'struct L02ActivityList: View {', '\nfileprivate struct L02A1Meter')


class TopicListCityTests(unittest.TestCase):
    def test_live_subtitle_names_no_city(self):
        body = between(topic_list(), 'private var subtitle: String {', '\n    private var head')
        live = between(body, 'if L02Live.data != nil {', '\n        }\n')
        self.assertNotIn('session.city', live)
        self.assertIn('guard let rows = liveTopics', live)
        self.assertIn('"\\(rows.count) 个主题"', live)
        self.assertIn('"\\(rows.count) themes"', live)

    def test_live_empty_state_has_no_city_and_no_switch(self):
        body = between(topic_list(), 'current == "empty" {', '} else if showsList')
        live = between(body, 'if L02Live.data != nil {', '} else {')
        self.assertIn('"还没有推荐主题"', live)
        self.assertNotIn('session.city', live)
        self.assertNotIn('switchCity', live)
        self.assertNotIn('citySheet', live)
        # Previews keep the city and the 切换城市 action.
        self.assertIn('还没有推荐主题", en: "No featured themes in \\(session.city.short(.en)) yet"', body)
        self.assertIn('L02Copy.switchCity', body)


class TopicListFailureTests(unittest.TestCase):
    def test_offline_banner_only_for_a_real_offline_failure(self):
        body = between(topic_list(), 'case .failed(let message):', 'case .loading:')
        self.assertIn('liveState = message == "offline" ? "offline" : "normal"', body)
        self.assertNotIn('liveState = "offline"\n', body)
        # The adapter marks a lost connection with exactly this message.
        adapter = read('App/CheinDataL02DiscoverLive.swift')
        self.assertIn('return "offline"', adapter)


class ActivityListSignInTests(unittest.TestCase):
    def test_reloads_when_it_appears_with_another_sign_in_state(self):
        body = activity_list()
        self.assertIn('guard let data = L02Live.data, liveEvents != nil, data.l02SignedIn != liveSignedIn else { return }', body)
        guard = between(body, 'data.l02SignedIn != liveSignedIn else { return }', '}')
        self.assertIn('await loadLive()', guard)
        self.assertIn('var l02SignedIn: Bool { get }', read('CheinUI/Sources/L02Discover/L02DiscoverData.swift'))


class TopicActivityCopyTests(unittest.TestCase):
    def test_refresh_pill_says_updating_on_both_lists(self):
        src = read()
        self.assertIn('static let updating = CheinCopy(zh: "更新中…", en: "Updating…")', src)
        self.assertEqual(src.count('L02TARefreshPill(text: L02TACopy.updating.text(lang))'), 2)
        self.assertNotIn('正在更新推荐主题', src)
        self.assertNotIn('正在更新活动列表', src)

    def test_end_row_says_no_more_without_dots(self):
        src = read()
        self.assertIn('static let noMore = CheinCopy(zh: "没有更多了", en: "No more")', src)
        self.assertIn('Text((liveMore ? L02Copy.loadingMore : L02TACopy.noMore).text(lang))', topic_list())
        self.assertNotIn('noMoreDot).text', src)

class TopicListCategoryEmptyTests(unittest.TestCase):
    def test_category_empty_box_is_title_only(self):
        body = between(topic_list(), 'if shown.isEmpty {', '} else {')
        self.assertIn('"这个分类还没有主题"', body)
        self.assertNotIn('detail:', body)
        self.assertNotIn('下还没有主题', topic_list())

class TopicListTagDotTests(unittest.TestCase):
    def test_row_tag_has_no_dot_the_activity_status_keeps_it(self):
        # ui-3 review 12-24 10:55 #5 (pictures 27 part 4): the topic row's tag has no dot; the activity status keeps it.
        src = topic_list()
        self.assertIn('topicTag(topic.tag.text(lang).isEmpty ? topic.meta.text(lang) : topic.tag.text(lang))', src)
        tag = between(src, 'private func topicTag(_ title: String) -> some View {', '\n    }\n')
        self.assertNotIn('CheinPaperDot', tag)
        self.assertIn('Text(title)', tag)
        self.assertIn('CheinPaperDot(event.status.text(lang), tint:', activity_list())

class ActivityListSignedOutTests(unittest.TestCase):
    def test_signed_out_box_is_calendar_and_title_only(self):
        body = between(activity_list(), 'current == "signed-out" || mineSignedOut {', '} else {')
        self.assertIn('symbol: "calendar"', body)
        self.assertIn('"登录后查看我的活动"', body)
        self.assertNotIn('detail:', body)
        self.assertNotIn('你参与过的官方活动会出现在这里', read())

class ActivityListMetaTests(unittest.TestCase):
    def test_missing_count_shows_only_the_time(self):
        body = between(activity_list(), 'private func meta(_ event: L02Event) -> String {', '\n    }\n')
        self.assertIn('guard let count = event.people else { return event.time.text(lang) }', body)
        self.assertNotIn('—参与', read())
        self.assertNotIn('— joined', read())

class ActivityListMeterTests(unittest.TestCase):
    def test_meter_only_below_100_percent(self):
        src = activity_list()
        self.assertIn('if event.pct >= 0 && event.pct < 100 {', src)
        self.assertNotIn('if event.pct >= 0 {', src)

class RetryHapticTests(unittest.TestCase):
    def test_retry_box_fires_no_success_haptic(self):
        box = between(read(), 'fileprivate struct L02TARetryBox: View {', '\n}\n')
        self.assertNotIn('.cheinHaptic(.success', box)
        self.assertNotIn('done += 1', box)

if __name__ == '__main__':
    unittest.main()
