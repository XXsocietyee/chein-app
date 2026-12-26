"""allin4-01 (12-26): 推荐主题 and 附近 of 首页 use the chosen city, held at the source."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class ChosenCity(unittest.TestCase):
    def test_the_query_sends_the_city_and_keeps_to_the_limit(self):
        core = read("Core/TopicService.swift")
        self.assertIn("public static let cityKeywordLimit = 50", core)
        body = part(core, "public func listDocument(", "public func detail(")
        refused = body.index("city.utf16.count > TopicQuery.cityKeywordLimit { throw APIError.invalidRequest }")
        self.assertLess(refused, body.index('try await post("api/topic/list"'))
        self.assertIn('if let city = query.cityKeyword { fields["city_keyword"] = city }', body)

    def test_an_empty_city_is_read_once_more_without_it(self):
        core = read("Core/HomeFeedService.swift")
        for line in ("cityPoolSize = 30", "recommendedCount = 5", "nearbyCount = 6"):
            self.assertIn(line, core)
        again = part(core, "private func cityTopics(", "private func activities(")
        first = again.index("TopicQuery(pageSize: pageSize, cityKeyword: city)")
        kept = again.index("guard found.isEmpty else { return found }")
        second = again.index("TopicQuery(pageSize: pageSize), token")
        self.assertTrue(first < kept < second)
        # A failed read goes up as a failure.
        self.assertNotIn("try?", again)
        self.assertNotIn("catch", again)

    def test_the_rank_is_rating_then_recommended_then_the_servers_order(self):
        rank = part(read("Core/HomeFeedService.swift"), "static func topRated(", "private func cityTopics(")
        self.assertIn("topic.feedFacts.ratingTotal, total > 0", rank)
        self.assertIn("(rating(row.element), row.element.isRecommend, -row.offset)", rank)
        self.assertIn('ratingTotal: c.int("ratingTotal")', read("Core/TopicContracts.swift"))

    def test_the_home_reads_again_and_drops_the_city_before(self):
        home = read("CheinUI/Sources/L01Frame/L01HomeA1.swift")
        change = part(home, ".onChange(of: cityKey)", ".onChange(of: source.account?.id)")
        self.assertIn("model.load(city: key,", change)
        self.assertIn('guard phase == "normal", city == shownCity else {', part(home, "func refresh(city:", "func appear(city:"))
        retry = part(home, "func retrySections(", "private func startFeedsOver()")
        self.assertIn("guard mine == generation, city == shownCity else { return }", retry)

    def test_every_city_a_player_can_pick_has_the_chinese_name_the_server_knows(self):
        chinese = re.compile(r"[\u4e00-\u9fff]{2,50}")
        picker = part(read("CheinUI/Sources/L02Discover/Fixtures.swift"), "static let all: [L02City] = [", "\n    ]")
        names = re.findall(r'zh: "([^"]*)"', picker)
        sheet = part(read("CheinUI/Sources/L01Frame/L01Home.swift"), "static let hot = [", "]")
        hot = re.findall(r'"([^"]*)"', sheet)
        self.assertTrue(names and hot)
        for name in names + hot:
            self.assertRegex(name, chinese)
            self.assertTrue(chinese.fullmatch(name) and name.endswith("市"), name)
        # The picker keeps the Chinese name in an English app too, and the page sends the Chinese short form.
        self.assertIn('manualCity = city.zh.hasSuffix("市") ? String(city.zh.dropLast()) : city.zh',
                      read("CheinUI/Sources/L02Discover/MapCity.swift"))
        self.assertIn("manualCity = L01HomeCity.short(key, .zh)", read("CheinUI/Sources/L01Frame/L01Home.swift"))
        home = read("CheinUI/Sources/L01Frame/L01HomeA1.swift")
        self.assertEqual(home.count("L01HomeCity.short($0, .zh) }\n"), 2)


if __name__ == "__main__":
    unittest.main()
