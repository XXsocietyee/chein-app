"""allin10-11 (12-26): what the club, posts, template, roam and home readers take from the server, held at the source.

Only facts that must stay: the paths, the names of the fields read, and which of them may be missing. Something the
server answers and the app reads wrongly is in the report of the pull request, not here.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def source(name):
    return (ROOT / name).read_text(encoding="utf-8")


def part(name, start, end):
    text = source(name)
    head = text.index(start)
    return text[head:text.index(end, head + len(start))]


class Routes(unittest.TestCase):
    PATHS = {
        "Core/ClubService.swift": ["api/club/home", "api/club/list"],
        "Core/DiscoveryService.swift": ["api/category/list", "api/template/list", "api/template/topic-template/list"],
        "Core/HomeFeedService.swift": ["api/activity/list"],
        "Core/TopicService.swift": ["api/topic/list"],
        "Core/RoamEntryNearby.swift": ["api/roam/entry/nearby"],
        "Core/ProfileService.swift": ["api/registration/list"],
        "Core/MessagingService.swift": ["api/im/conversations"],
        "App/CheinDataL01FrameLive.swift": ["api/club/post/like"],
    }

    def test_each_path_is_read_and_is_live_in_the_release_table(self):
        table = source("Core/ChinaReviewedRouteCapability.swift")
        for name, paths in self.PATHS.items():
            text = source(name)
            for path in paths:
                with self.subTest(path=path):
                    self.assertIn(f'"{path}"', text)
                    if path != "api/club/post/like":  # opened by the player grant, not by a row of its own
                        self.assertIn(f'"/{path}": .liveInProduction', table)


class Clubs(unittest.TestCase):
    def test_only_the_id_of_a_club_is_required(self):
        body = part("Core/ClubContracts.swift", "public struct ClubRecord", "public struct ClubMember:")
        reader = body[body.index("public init(from decoder"):body.index("private static func literalCount")]
        self.assertEqual(reader.count("try c.decode("), 1)
        self.assertIn("id = try c.decode(Int.self, forKey: .id)", reader)
        for name in ("name", "logo", "cover", "city", "memberCount", "joinPolicy"):
            self.assertRegex(reader, r"decodeIfPresent\(\w+\.self, forKey: \.%s\)" % name)

    def test_the_club_home_has_four_lists(self):
        body = part("Core/ClubContracts.swift", "public struct ClubHome:", "/// Home events are")
        self.assertIn("case owned, joined, nearby, events", body)


class Posts(unittest.TestCase):
    def test_a_club_row_that_cannot_be_read_is_left_out_and_the_page_stays(self):
        page = part("App/CheinDataL01FrameLive.swift", "static func clubFeedPage", "private static func clubRow")
        self.assertIn('payload["rows"] as? [[String: Any]]', page)
        self.assertIn('payload["hasMore"] as? Bool', page)
        self.assertIn("guard let item = try? ClubCommunityFeedItem(row: entry, clubID: nil) else { continue }", page)

    def test_a_like_is_done_only_with_the_state_the_server_set(self):
        like = part("App/CheinDataL01FrameLive.swift", "func l01ClubLike", "/// 主页 › 帖文 (decision 7")
        self.assertIn('guard let state = answer.1?["liked"] as? Bool else { return .unconfirmed }', like)
        self.assertIn("return state == liked ? .done : .unconfirmed", like)

    def test_a_refusal_keeps_the_sentence_and_an_unclear_answer_is_not_a_failure(self):
        answer = part("App/CheinDataL01FrameLive.swift", "static func clubWriteAnswer", "/// MP utils/post-feed-actions.js `follow`")
        self.assertIn("if status >= 500 { return (.unconfirmed, nil) }", answer)
        self.assertIn("guard let code else { return (.unconfirmed, nil) }", answer)
        self.assertIn("guard code == 200 else { return (.failed(message: message), nil) }", answer)


class Lists(unittest.TestCase):
    def test_the_activity_without_a_name_keeps_the_list(self):
        body = part("Core/ActivitySummary.swift", "public init(from decoder: Decoder) throws {", "/// The mini detail action")
        self.assertIn('name=try c.decodeIfPresent(String.self,forKey:.name) ?? ""', body)
        self.assertIn("minimumAmount=try c.decodeIfPresent(Decimal.self,forKey:.minAmout)", body)

    def test_the_end_of_a_feed_comes_from_the_total(self):
        # The server answers its last page again for a page number past the end, so the length alone is no end.
        more = part("Core/HomeFeedContracts.swift", "public var hasMore: Bool {", "public init(items: [HomeFeedItem], number")
        self.assertIn("if let total, total >= 0, number > 0, size > 0", more)

    def test_the_play_templates_end_when_a_page_brings_nothing_new(self):
        pages = part("Core/DiscoveryService.swift", "public func playTemplates(", "private static func playTemplatePage")
        self.assertIn("if parsed.rows.count < Self.playTemplatePageSize || fresh.isEmpty { break }", pages)

    def test_the_nearby_row_reads_the_names_of_the_server(self):
        keys = part("Core/RoamEntryNearby.swift", "enum CodingKeys: String, CodingKey { case id, kind", "}")
        for name in ("name", "picUrl", "topicId", "productType", "viewerHasTicket", "latitude", "longitude",
                     "addressName", "distance", "startDate", "endDate"):
            self.assertIn(name, keys)


if __name__ == "__main__":
    unittest.main()
