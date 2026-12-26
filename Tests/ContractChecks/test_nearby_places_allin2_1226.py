"""Nearby, places and official routes with live data (ui-1 allin2-03, 12-26). Source checks: Swift cannot be built here."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = "CheinUI/Sources/L03RoamLive/"
ADAPTER = "App/CheinDataL03RoamLiveLive.swift"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class CutReads(unittest.TestCase):
    def test_the_adapter_says_loading_only_for_a_page_that_left(self):
        adapter = part(read(ADAPTER), "final class L03RoamLiveLive", "enum L03RoamLiveLiveRegistration")
        self.assertNotIn("catch is CancellationError", adapter)
        self.assertIn('Task.isCancelled ? .loading : .failed(message: "")', adapter)
        self.assertEqual(adapter.count("return Self.unanswered()"), 5)

    def test_a_dropped_team_read_is_not_an_empty_area(self):
        teams = part(read(ADAPTER), "func nearbyTeams(", "func applyToTeam(id: String) async")
        self.assertLess(teams.index("guard coordinator.context == query else"), teams.index("return .loaded("))
        # The coordinator sets its context only with an answer, and says nothing about a cancelled read.
        load = part(read("Core/NearbyTeamCoordinator.swift"), "public func loadNearby(", "public func loadMine(")
        self.assertIn("self.context = context", load)
        self.assertIn("!(error is CancellationError)", load)

    def test_the_pages_never_stay_on_loading(self):
        for name in ("RoamNearbyView.swift", "OfficialViews.swift"):
            page = read(LANE + name)
            for at in page.split("case .loading:")[1:]:
                self.assertIn("L03CutRead.mode(left: Task.isCancelled)", at[:320], name)

    def test_the_city_map_reads_again_until_a_read_has_ended(self):
        page = read(LANE + "RoamMapView.swift")
        self.assertIn("guard isLive, liveRoutes == nil else { return }", page)
        self.assertIn("guard !Task.isCancelled, seq == liveSeq else { return }", page)
        self.assertNotIn("liveStarted", page)


class TopicList(unittest.TestCase):
    def test_a_failed_topic_list_is_an_error(self):
        core = part(read("Core/OfficialRoute.swift"), "public func officialRoutes(", "private static func routeListOffline")
        self.assertIn("case (.rows, .failed(let topicError)): throw topicError", core)
        self.assertNotIn("return presetRows\n", core)
        # No page of the topic list is dropped in silence.
        pages = part(core, "private func platformCityTopics(", "return accumulated\n    }")
        self.assertNotIn("catch", pages)
        self.assertEqual(pages.count("return accumulated"), 1)
        # The hunt's page reads an error as one, not as a season that is over.
        season = part(read("App/CheinDataL05JourneyLive.swift"), "enum XmasHuntSeason", "case .success")
        self.assertIn("return .failed", season)


class OwnReview(unittest.TestCase):
    def test_delete_goes_to_the_server_and_the_list_is_read_again(self):
        app = part(read("App/CheinDataL03PlaceDetailPartsLive.swift"), "final class L03PlaceExtrasLive", "override func review(")
        delete = part(app, "override func delete(", "/// The native row carries")
        self.assertIn("review.memberID == viewer", delete)
        self.assertIn("deleteOwnLegacyComment(commentID: id)", delete)
        self.assertLess(delete.index("deleteOwnLegacyComment"), delete.index("reviews.removeAll"))
        # An unknown outcome and a deleted review both read the list again.
        self.assertEqual(delete.count("production.load()"), 2)
        self.assertIn('"/api/comment/delete": .liveInProduction', read("Core/ChinaReviewedRouteCapability.swift"))

    def test_the_page_asks_first(self):
        page = read(LANE + "POIDetailLiveParts.swift")
        ask = part(page, "private func askDelete(", "private func report(")
        self.assertIn("title: L03Text.deleteReview", ask)
        self.assertIn("chrome.say(L03OwnReview.reply(result), lang)", ask)
        self.assertEqual(page.count("extras.delete(review)"), 1)


if __name__ == "__main__":
    unittest.main()
