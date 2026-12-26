"""Roam pages: English, the largest text, and what the mini-program lets a player do (ui-1 allin9-02, 12-26).
Source checks: Swift cannot be built here."""
import collections
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = ROOT / "CheinUI/Sources/L03RoamLive"
PAIR = re.compile(r'CheinCopy\(\s*zh: "((?:[^"\\]|\\.)*)",\s*en: "((?:[^"\\]|\\.)*)"')


def read(name):
    return (LANE / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


def pairs():
    for path in sorted(LANE.glob("*.swift")):
        for match in PAIR.finditer(path.read_text(encoding="utf-8")):
            yield match[1], match[2]


class English(unittest.TestCase):
    # One Chinese word, two English ones on purpose: one and many, or a label and a button.
    TWO = {"商家", "官方线路", "据点", "拍照"}

    def test_one_chinese_line_has_one_english_line(self):
        found = collections.defaultdict(set)
        for zh, en in pairs():
            found[zh].add(en)
        split = {zh: sorted(en) for zh, en in found.items() if len(en) > 1 and zh not in self.TWO}
        self.assertEqual(split, {})

    def test_no_english_line_holds_chinese(self):
        # ＋ and － are the zoom signs of the HTML, not words.
        for zh, en in pairs():
            self.assertNotRegex(re.sub(r"\\\(.*?\)|[＋－]", "", en), r"[\u3001\u3002\u4e00-\u9fff\uff00-\uffef]", zh)

    def test_the_place_page_says_spot_in_every_state(self):
        model = read("L03Model.swift")
        for name in ("cantOpen", "cantOpenDetail", "nodeDetail", "offlineStop", "missingNode"):
            line = re.search(r"static let " + name + r" = .*", model)[0]
            self.assertNotRegex(line, r"\b[Ss]top\b")

    def test_voiceover_names_take_the_comma_of_the_language(self):
        for name in ("POIDetailLiveParts.swift", "POIDetailView.swift", "PlaceCardSheet.swift", "RoamNearbyView.swift"):
            text = read(name)
            self.assertIn("L03Text.comma(lang)", text, name)
            self.assertNotIn('"，"', text, name)

    def test_the_list_page_is_named_in_the_plural(self):
        self.assertIn('routes = CheinCopy(zh: "官方线路", en: "Official routes")', read("L03Model.swift"))


class LargestText(unittest.TestCase):
    def test_a_notice_keeps_every_word(self):
        notice = part(read("L03Chrome.swift"), "private var notice: some View", "struct L03Push")
        self.assertNotIn("lineLimit", notice)
        self.assertNotIn("in: Capsule()", notice)

    def test_the_shared_row_stands_as_a_column(self):
        kit = read("L03Chrome.swift")
        row = part(kit, "struct L03AdaptiveRow<", "struct L03Banner")
        self.assertIn("typeSize.isAccessibilitySize", row)
        self.assertIn("VStackLayout(alignment: .leading", row)
        for start, end in (("struct L03Banner: View", "private var ink"), ("struct L03UndoBar", "struct L03SheetHost")):
            body = part(kit, start, end)
            self.assertIn("L03AdaptiveRow {", body)
            self.assertNotIn("Spacer(", body)

    def test_the_pin_sheet_buttons_and_figures_are_not_cut(self):
        self.assertEqual(part(read("L03Map.swift"), "struct L03RoamPinSheet", "struct L03ShareSheet").count("L03AdaptiveRow"), 2)
        stats = part(read("L03R4Kit.swift"), "Text(item.label)", ".frame(maxWidth: .infinity")
        self.assertNotIn("lineLimit", stats)

    def test_the_held_button_wraps_instead_of_cutting_its_words(self):
        button = part(read("L03Seal.swift"), "struct L03SealHoldButton: View", "private var press")
        self.assertIn("ViewThatFits(in: .horizontal)", button)
        self.assertNotIn("minimumScaleFactor", button)
        self.assertNotIn("Capsule()", button)
        for name in ("RoamWalkLiveView.swift", "RoamSessionView.swift"):
            self.assertIn("L03OneTwoRow {", read(name))
            self.assertNotIn("GeometryReader { row in", read(name))

    def test_the_walk_lists_and_results_stand_as_columns(self):
        page = read("RoamWalkLiveView.swift")
        self.assertIn("L03AdaptiveRow(spacing: 10) {", part(page, "private var pausedCard", "private func waitCard"))
        row = part(page, "private func placeRow(", "private func placeWords(")
        self.assertIn("L03AdaptiveRow(spacing: CheinRadius.s) {", row)
        self.assertNotIn("Spacer(", row)
        self.assertIn("VStackLayout", part(page, "private func recapFigures(", "private func recapStat("))
        self.assertIn("isAccessibilitySize ? 0.35 : 0.7", part(page, "private func stat(", "private var banners"))

    def test_nearby_rows_put_the_badge_under_the_words(self):
        page = read("RoamNearbyView.swift")
        for start, end in (("private func teamRow(", "private func placeRow("), ("private func placeRow(", "private func sheetBody(")):
            row = part(page, start, end)
            self.assertIn("L03AdaptiveRow {", row)
            self.assertNotIn("Spacer(", row)
        card = part(read("L03NearbySheets.swift"), "private func row(_ label", "private func copy(")
        self.assertIn("L03AdaptiveRow(", card)

    def test_the_city_map_banner_stands_as_a_column(self):
        self.assertIn("L03AdaptiveRow(", part(read("RoamMapView.swift"), "private var banners", "private var dock: some View"))

    def test_a_stamp_title_has_room_for_its_words(self):
        self.assertIn("isAccessibilitySize ? 264 : 150", part(read("OfficialViews.swift"), "private func stamp(", "private func open("))

    def test_the_place_tiles_and_recovery_buttons_have_room(self):
        page = read("POIDetailLiveView.swift")
        self.assertIn("L03TileGrid(count: count) {", part(page, "private func actions(", "private func tile("))
        self.assertIn("L03AdaptiveRow(spacing: 10) {", part(page, "private func challengeBlock(", "private func challengeCard("))
        row = part(read("POIDetailLiveParts.swift"), "private func reviewRow(", "private func quotes(")
        self.assertIn("L03AdaptiveRow(alignment: .firstTextBaseline) {", row)

    def test_before_you_go_puts_the_state_under_the_word(self):
        row = part(read("RoamStartView.swift"), "private func check(", "private func sheetView(")
        self.assertIn("L03AdaptiveRow(spacing: L03Measure.tight) {", row)
        self.assertNotIn("Spacer(", row)


class ServerWords(unittest.TestCase):
    def test_an_english_page_keeps_its_own_line(self):
        rule = part(read("L03PlaceSafety.swift"), "enum L03ServerLine", "enum L03SafetyCopy")
        self.assertIn("guard lang == .en else { return message }", rule)
        self.assertIn("return han ? nil : message", rule)
        nearby = read("RoamNearbyView.swift")
        self.assertEqual(nearby.count("chrome.say(L03ServerLine.shown(message, lang, own:"), 2)
        self.assertIn("failureReason = L03ServerLine.shown(message, lang)", nearby)
        place = read("POIDetailLiveParts.swift")
        self.assertNotIn("errorRow(message,", place)
        self.assertNotIn("Text(error)", place)


class NearbyParity(unittest.TestCase):
    """Mini-program `subpackageRoam/nearby` (index.js, map-layers.js)."""

    def test_the_shops_have_their_kinds_too(self):
        rule = read("L03NearbyPlaceLive.swift")
        self.assertIn("$0.isShop && (tag.isEmpty || $0.tags.contains(tag))", rule)
        self.assertIn("kindLimit = 12", rule)
        page = read("RoamNearbyView.swift")
        self.assertIn("menuChip(shopChip, index: 3, options: shopOptions, counts: shopCounts)", page)

    def test_themes_and_events_are_on_the_map_and_in_the_list(self):
        app = (ROOT / "App/CheinDataL03RoamLiveLive.swift").read_text(encoding="utf-8")
        reads = part(app, "func nearbyEvents(", "private static func tags(")
        self.assertIn("session.roamNearbyEventsReader", reads)
        self.assertIn("reader.roamEvents(radiusM: radius)", reads)
        # `isMapItem`: every event, and a theme only with its kind of play.
        for case in ('case ("activity", _): kind = .event', 'case ("topic", 1?)', 'case ("topic", 2?)', "default: return nil"):
            self.assertIn(case, reads)
        routes = (ROOT / "Core/ChinaReviewedRouteCapability.swift").read_text(encoding="utf-8")
        self.assertIn('"/api/roam/hangout/nearby": .liveInProduction', routes)
        page = read("RoamNearbyView.swift")
        self.assertIn("L03NearbyPlaces.joined(pois, events)", part(page, "private func loadPlaces() async", "private func applyLive("))
        opened = part(page, "private func openLivePlace(", "private func readPicked(")
        self.assertIn("if let page = place.ownPage {", opened)

    def test_half_an_answer_is_said(self):
        page = read("RoamNearbyView.swift")
        self.assertIn("if answer.cut, !places.isEmpty { return }", page)
        self.assertIn("placesCut && !shownPlaces.isEmpty { placesNote }", page)
        self.assertIn("(placesCut && shownPlaces.isEmpty)", page)

    def test_the_place_card_says_the_rating_and_the_visit(self):
        face = part(read("L03NearbySheets.swift"), "@ViewBuilder private var back", "if !place.desc.zh.isEmpty")
        self.assertIn("L03NearbyPlaceFacts.line(facts, visited: visited, lang: lang)", face)
        self.assertIn("visited: picked?.found ?? false", read("RoamNearbyView.swift"))
        reviews = part(read("POIDetailLiveParts.swift"), "private func reviews(", "private func reviewRow(")
        self.assertIn("L03PartsCopy.score(place.rating, count: place.ratingCount)", reviews)
        app = (ROOT / "App/CheinDataL03RoamLiveLive.swift").read_text(encoding="utf-8")
        self.assertIn("ratingCount: node.ratingCount", app)

    def test_a_live_team_can_be_reported(self):
        app = (ROOT / "App/CheinDataL03RoamLiveLive.swift").read_text(encoding="utf-8")
        send = part(app, "func reportTeam(", "private func unconfirmed(")
        self.assertIn("TeamReportSubmission.run(access: session.teamOrientBoardAccess", send)
        # A lost answer is neither thanked for nor called refused.
        self.assertIn("case .failed(.network): return .unconfirmed", send)
        self.assertEqual(send.count("return .done"), 1)
        page = read("RoamNearbyView.swift")
        self.assertIn("sheet = .report(team.id)", page)
        self.assertIn("status != .leader", page)
        routes = (ROOT / "Core/ChinaReviewedRouteCapability.swift").read_text(encoding="utf-8")
        self.assertIn('"/api/team/report": .liveInProduction', routes)


class PlaceParity(unittest.TestCase):
    """Mini-program `scene-roam-poi-detail` and `roam-place-card`."""

    def test_a_waiting_reward_opens_the_code_not_a_second_challenge(self):
        page = read("POIDetailLiveView.swift")
        dock = part(page, "private func dock(", "// MARK: Observers")
        self.assertIn("let redeem = snapshot.needRedeem ?? place.pendingRedeem", dock)
        self.assertLess(dock.index("if redeem {"), dock.index("L03Text.startChallenge"))
        self.assertIn("openCode(place)", dock)
        card = part(page, "private func challengeCard(", "private func openChallenge(")
        self.assertLess(card.index("if redeem {\n                        if parts?.codeOpen"), card.index("else { openChallenge(place) }"))

    def test_a_place_taken_offline_says_so(self):
        head = part(read("POIDetailLiveView.swift"), "private func header(", "private func businessLine(")
        self.assertIn("if place.closed {", head)
        app = (ROOT / "App/CheinDataL03RoamLiveLive.swift").read_text(encoding="utf-8")
        self.assertIn("closed: node.status == 0", app)

    def test_the_place_card_names_the_rating_the_server_sent(self):
        card = read("PlaceCardSheet.swift")
        self.assertIn("rating = detail.rating", part(card, "private func readFavourite(", "private func loadFavourite("))
        self.assertIn("rating.map { (PlaceCardText.rating, $0) }", part(card, "private var rows: some View", "// MARK: Actions"))


class WalkParity(unittest.TestCase):
    """Mini-program `pages/roam` and `utils/roam-idle.js`."""

    def test_standing_still_is_said_and_changes_nothing_else(self):
        data = read("L03RoamWalkData.swift")
        rule = part(data, "struct L03WalkIdle", "final class L03WalkModel")
        self.assertIn("radius: Double = 3", rule)
        self.assertIn("hold: TimeInterval = 60", rule)
        self.assertIn("model.idle ? L03WalkText.idle", part(read("RoamWalkLiveView.swift"), "private func stateChip(", "private func arrivalCard("))


if __name__ == "__main__":
    unittest.main()
