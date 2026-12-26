"""The walk's live pages against the approved HTML (12-26): what a player sees, not the sample page."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = "CheinUI/Sources/L03RoamLive/"
WALK = "App/CheinDataL03RoamWalkLive.swift"


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class Start(unittest.TestCase):
    def setUp(self):
        self.page = read(LANE + "RoamStartView.swift")

    def test_the_open_walk_line_has_the_approved_words(self):
        line = part(self.page, "static func unfinished(meters", "static let free")
        self.assertIn("上一次漫游还没结束 · 已走 \\(km) km", line)
        self.assertIn("return L03StartCopy.unfinishedLive", line)
        self.assertNotIn("有一次漫游还没结束", self.page)

    def test_a_player_sees_the_real_map(self):
        card = part(self.page, "@ViewBuilder private var map", "/// The picked route's line")
        self.assertIn("if isLive, let surface = L03WalkWire.map {", card)
        self.assertIn("fitsRoute: true", card)
        surface = part(read(WALK), "private struct L03WalkRealMap", "/// A stop of the followed route")
        self.assertIn(".allowsHitTesting(!scene.fitsRoute)", surface)


class CityMap(unittest.TestCase):
    def test_a_player_sees_the_real_map_with_the_spots(self):
        page = read(LANE + "RoamMapView.swift")
        live = part(page, "@ViewBuilder private var cityMap", "L03Map(")
        self.assertIn("if isLive, let surface = L03WalkWire.map {", live)
        self.assertIn("present(.pin(id))", live)
        self.assertIn("L03RoamPinSheet(poi: livePOI(place), point: livePoint(place))", page)
        self.assertLess(live.index("locationAllowed == true"), live.index("await loadPlaces()"))
        layers = part(page, "private var layersSheet", "private func layer(")
        self.assertIn("if realMap {\n                layer(L03Text.fog", layers)
        self.assertIn("if !realMap {\n                layer(L03Text.names", layers)


class Walk(unittest.TestCase):
    def setUp(self):
        self.page = read(LANE + "RoamWalkLiveView.swift")
        self.live = read(WALK)

    def test_the_dock_is_the_approved_one(self):
        dock = part(self.page, "private var dock: some View", "private var canEnd")
        order = ["arrivalCard(arrival)", "stateChip(paused)", "L03WalkNextRule.line(snap)", 'symbol: "xmark"', "pauseButton(paused)"]
        self.assertEqual(sorted(order, key=dock.index), order)

    def test_the_side_column_and_the_menu(self):
        side = part(self.page, "private var sideButtons", "/// The approved cards")
        order = ["L03FogLayersButton", 'symbol: "safari"', 'symbol: "camera"']
        self.assertEqual(sorted(order, key=side.index), order)
        # 已回到当前位置 is said only when there is a position and the map moves.
        self.assertLess(side.index("if snap.fix != nil"), side.index("L03Text.backHere"))
        self.assertIn(".onChange(of: scene.recenter) { _, _ in position = .userLocation", self.live)
        menu = part(self.page, "private func openMore()", "private func resumeRecovered()")
        self.assertLess(menu.index("L03Text.settings"), menu.index("L03Text.endRoam"))
        self.assertNotIn("shareLive", menu)

    def test_the_seal_falls_only_after_the_server_said_yes(self):
        visit = part(self.page, "private func visit(_ place", "private func landed()")
        self.assertLess(visit.index("await data.visit("), visit.index("seal = L03SealRequest("))
        self.assertLess(visit.index("case .confirmed:"), visit.index("seal = L03SealRequest("))
        self.assertLess(visit.index("seal = L03SealRequest("), visit.index("case .tooFar("))
        # The prototype's count of seals starts at a sample number.
        self.assertIn(".l03SealStage($seal, counts: false)", self.page)
        self.assertIn("if counts { chrome.seals += 1 }", read(LANE + "L03Seal.swift"))

    def test_the_answer_of_a_check_in_is_seen(self):
        # The page's notice stands under a sheet.
        visit = part(self.page, "private func visit(_ place", "private func landed()")
        self.assertLess(visit.index("placesShown = false"), visit.index("await data.visit("))

    def test_a_check_in_waits_for_the_running_sample(self):
        visit = part(self.live, "func visit(placeID: String)", "guard let owner = controller, let raw = Int(placeID),")
        self.assertIn("await waitUntilFree(owner)", visit)

    def test_leaving_says_that_the_walk_pauses(self):
        self.assertIn("pauseQuietly(owner) { owner.pause() }", part(self.live, "func disappear()", "func setForeground("))
        self.assertIn("漫游会暂停", self.page)
        self.assertNotIn("L03Text.leaveMsg", self.page)

    def test_an_approximate_position_has_its_own_card(self):
        self.assertIn("accuracyAuthorization == .reducedAccuracy", self.live)
        self.assertIn("return .locationApproximate", self.live)
        self.assertIn("openLocationSettings()", part(self.page, "private var approxCard", "/// `recover`"))

    def test_a_reopened_walk_shows_what_this_phone_holds(self):
        card = part(self.page, "private var recoverCard", "private var cardActions")
        self.assertIn("L03WalkText.recoverLine(startedAt: snap.startedAt", card)
        again = part(self.page, "private func resumeRecovered()", "private func endRecovered()")
        self.assertLess(again.index("await data.recover()"), again.index("L03WalkRecoverRule.goesOn("))
        self.assertLess(again.index("L03WalkRecoverRule.goesOn("), again.index("await data.resume("))


class Results(unittest.TestCase):
    def setUp(self):
        self.page = part(read(LANE + "RoamWalkLiveView.swift"), "private var recap: some View", "// MARK: actions")

    def test_the_order_is_the_approved_one(self):
        body = part(self.page, "private var recap: some View", "private var recapBar")
        order = ["recapMap", "recapHead(result)", "recapFigures(result)", "recapStamps(stamps)", "recapReward(result)"]
        self.assertEqual(sorted(order, key=body.index), order)

    def test_no_sample_figures(self):
        # The sample's 用时 is never under 72 minutes, and its 回放 draws an invented line.
        self.assertNotIn("recapClock", self.page)
        self.assertNotIn("L03ReplayBlock", self.page)

    def test_the_picture_is_offered_only_with_the_walk_on_this_phone(self):
        live = read(WALK)
        self.assertIn("if canShare {", self.page)
        self.assertIn("owner.completedHistory else { return false }", live)
        self.assertIn("L04RecordPictureSheet(session: session, timestamp: kept.timestamp)", live)


if __name__ == "__main__":
    unittest.main()
