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


if __name__ == '__main__':
    unittest.main()
