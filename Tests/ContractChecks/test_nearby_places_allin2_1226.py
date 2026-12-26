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
        self.assertEqual(adapter.count("return Self.unanswered()"), 6)

    def test_a_dropped_team_read_is_not_an_empty_area(self):
        teams = part(read(ADAPTER), "func nearbyTeams(", "func applyToTeam(id: String) async")
        self.assertLess(teams.index("guard coordinator.context == query else"), teams.index("return .loaded("))
        # The coordinator sets its context only with an answer, and says nothing about a cancelled read.
        load = part(read("Core/NearbyTeamCoordinator.swift"), "public func loadNearby(", "public func loadMine(")
        self.assertIn("self.context = context", load)
        self.assertIn("!(error is CancellationError)", load)

    def test_the_pages_never_stay_on_loading(self):
        nearby = read(LANE + "RoamNearbyView.swift")
        teams = part(nearby, "private func loadLive() async", "private func loadPlaces() async")
        for name, code in (("roam-nearby", teams), ("official", read(LANE + "OfficialViews.swift"))):
            for at in code.split("case .loading:")[1:]:
                self.assertIn("L03CutRead.mode(left: Task.isCancelled)", at[:320], name)
        places = part(nearby, "private func loadPlaces() async", "private func applyLive(")
        self.assertIn('if !Task.isCancelled { livePlaces = .failed(message: "") }', places)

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


class PlacesLayer(unittest.TestCase):
    PAGE = LANE + "RoamNearbyView.swift"

    def test_the_places_come_from_the_roam_pois_read(self):
        page = read(self.PAGE)
        load = part(page, "private func loadPlaces() async", "private func applyLive(")
        self.assertIn("await data.nearbyPlaces(radiusMeters: radius)", load)
        self.assertIn("guard seq == liveSeq else { return }", load)
        app = part(read(ADAPTER), "func nearbyPlaces(", "// MARK: nearby teams")
        self.assertIn("reader.roamPlaces(radiusM: radius)", app)
        for field in ("latitude: place.coordinate?.latitude", "sanitizeHTTPSURL(place.coverImage)", "!$0.isDemoBrowse"):
            self.assertIn(field, app)
        self.assertIn('"/api/roam/pois": .liveInProduction', read("Core/ChinaReviewedRouteCapability.swift"))

    def test_places_without_an_answer_are_not_called_empty(self):
        page = read(self.PAGE)
        self.assertIn("if placesUnanswered { return L03NearbyCopy.nearby.text(lang) }", page)
        self.assertLess(page.index("if placesUnanswered {\n            placesNote"), page.index("stripTeams.isEmpty && shownPlaces.isEmpty"))

    def test_the_card_opens_the_real_place(self):
        page = read(self.PAGE)
        face = part(page, "private var placeCardFace", "private func openLivePlace(")
        self.assertIn('leaveCard(to: "poi-challenge", param: "poiId")', face)
        self.assertIn('leaveCard(to: "poi-detail", param: "id")', face)
        self.assertIn("CheinMapPoint(latitude: place.latitude, longitude: place.longitude)", page)
        # A live page never opens the sample place, team or camera from a state.
        self.assertIn("guard !isLive else { return }", part(page, "private func openFromState(", "stripAll ="))

    def test_people_nearby_stay_out(self):
        for name in ("RoamNearbyView.swift", "L03NearbyPlaceLive.swift", "L03NearbySheets.swift"):
            self.assertNotIn("nearby-runners", read(LANE + name))
        self.assertNotIn("nearby-runners", read(ADAPTER))


class LiveRoute(unittest.TestCase):
    def test_the_route_map_draws_the_stops_of_the_route(self):
        page = read(LANE + "OfficialViews.swift")
        chosen = part(page, "private var routeMap", "private var stats")
        self.assertIn("if isLive, let liveWalk, liveWalk.drawsLine {", chosen)
        self.assertIn("liveWalk = walk", part(page, "private func loadLive() async", "private var alongButton"))
        drawn = read(LANE + "L03RouteStopsMap.swift")
        self.assertIn("route.line.map", drawn)
        self.assertNotIn("L03Data", drawn)

    def test_only_the_newest_read_backs_a_request(self):
        teams = part(read(ADAPTER), "func nearbyTeams(", "func applyToTeam(id: String) async")
        self.assertIn("if read == nearbyRead {\n            nearbyCoordinator = coordinator", teams)


class CityMap(unittest.TestCase):
    def test_a_route_and_a_topic_may_share_a_number(self):
        page = read(LANE + "RoamMapView.swift")
        self.assertNotIn("liveTopics.contains(", page)
        rows = part(page, "@ViewBuilder private var segmentRows", "private var segmentControl")
        self.assertIn('ForEach(liveTopics) { topic in', rows)
        self.assertIn('CheinLink.to("topic-detail"), params: ["id": topic.id]', rows)

    def test_a_long_list_scrolls_inside_the_card(self):
        dock = part(read(LANE + "RoamMapView.swift"), "private var dockContent", "private var rowCount")
        self.assertIn("rowCount > L03RoamMapLive.dockRows", dock)
        self.assertIn("ScrollView {", dock)


if __name__ == "__main__":
    unittest.main()
