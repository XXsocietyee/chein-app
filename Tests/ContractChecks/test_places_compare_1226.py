"""Places against the approved HTML (ui-1 allin5-06, 12-26). Source checks: Swift cannot be built here."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LANE = "CheinUI/Sources/L03RoamLive/"


def read(name):
    return (ROOT / LANE / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class Nearby(unittest.TestCase):
    def setUp(self):
        self.page = read("RoamNearbyView.swift")

    def test_the_range_sheet_has_the_five_ranges_and_opens_on_twenty(self):
        self.assertIn("radii: [Int] = [1000, 3000, 5000, 10_000, 20_000]", self.page)
        self.assertIn("var range = L03NearbyCopy.radii.count - 1", self.page)
        self.assertNotIn("L03Data.ranges", self.page)

    def test_the_open_list_names_its_range_and_count(self):
        rows = part(self.page, "private var list: some View", "private var listCount")
        self.assertIn("Text(listHeader(count: listCount))", rows)
        pane = part(self.page, "private var listPane", "private var panel:")
        self.assertIn("maxHeight: .infinity", pane)

    def test_a_reread_keeps_the_list_open(self):
        load = part(self.page, "private func loadLive() async", "private func loadPlaces() async")
        self.assertIn("let list = expanded", load)
        self.assertEqual(load.count("L03NearbyRule.reread("), 2)

    def test_card_and_row_show_the_same_team_badge(self):
        self.assertIn("photoCard(badge: teamBadge(team)", self.page)
        self.assertIn("Text(teamBadge(team))", part(self.page, "private func teamRow(", "private func placeRow("))

    def test_a_card_fits_a_narrow_phone(self):
        card = part(self.page, "private func photoCard<", "private var usesStatusCard")
        self.assertIn("min(350, width - 2 * CheinSpace.side)", card)
        self.assertNotIn("width: 350", card)

    def test_the_error_card_gives_the_reason_that_was_read(self):
        card = part(self.page, 'if shown == "error" {', "if !expanded { Spacer")
        self.assertIn("Text(failureReason)", card)


class PlaceCard(unittest.TestCase):
    def test_the_sheet_is_as_tall_as_its_content(self):
        card = read("PlaceCardSheet.swift")
        self.assertIn(".presentationDetents([opening, .large])", card)
        self.assertIn(".height(barHeight + contentHeight)", card)

    def test_you_are_on_the_map_while_the_way_is_worked_out(self):
        card = read("PlaceCardSheet.swift")
        self.assertIn("showsYou: Bool { showsLine || route.phase == .loading }", card)
        self.assertIn("(showsLine ? PlaceCardText.mapWithYou", card)

    def test_the_visitor_line_has_the_colour_and_gap_of_the_html(self):
        row = read("PlaceCardVisitors.swift")
        self.assertIn("PlaceCardInk.people", row)
        self.assertIn("HStackLayout(spacing: 10)", row)


class PlaceDetail(unittest.TestCase):
    def setUp(self):
        self.page = read("POIDetailLiveView.swift")

    def test_the_two_dock_buttons_share_the_row_as_in_the_html(self):
        dock = part(self.page, "private func dockButtons(", "// MARK: Observers")
        self.assertIn("part: shared ? 1 : nil", dock)
        self.assertIn("part: shared ? 1.4 : nil", dock)
        self.assertNotIn("layoutPriority", dock)

    def test_the_shop_list_repeats_neither_the_title_nor_the_hours(self):
        rows = part(self.page, "private func merchantRows(", "private func shopGroup(")
        self.assertIn("name != place.name", rows)
        self.assertNotIn("value.hours", rows)
        # 收费方式 is what a shop asks of a club; players do not see it (review, pictures 34).
        self.assertNotIn("L03POICopy.fee", rows)

    def test_every_state_scrolls_and_the_failed_one_has_its_title(self):
        states = part(self.page, "var body: some View", "// MARK: Reads")
        self.assertEqual(states.count("L03StatePage {"), 5)
        self.assertIn("read == .failed ? L03Text.nodeDetail : L03Text.spot", states)

    def test_the_state_box_is_the_htmls(self):
        box = part(read("L03Chrome.swift"), "struct L03StateBox: View", "struct L03StatePage")
        self.assertIn("L03HaloTile(symbol: symbol)", box)


class Official(unittest.TestCase):
    def test_a_missing_route_has_a_way_on(self):
        page = read("OfficialViews.swift")
        self.assertIn("actionTitle: L03OfficialFixture.otherRoutes.text(lang)) { others() }", page)
        self.assertIn('chrome.go(CheinLink.to("official-routes"))', part(page, "private func others()", "private var alongButton"))

    def test_a_route_without_stops_keeps_three_figures(self):
        self.assertIn('nodes.isEmpty ? "—"', read("OfficialViews.swift"))


class PlacePhoto(unittest.TestCase):
    def test_a_refused_camera_is_not_cut_at_the_largest_text(self):
        page = read("L03PlaceCapture.swift")
        stage = part(page, "private var stage: some View {\n        if typeSize", "private var finder")
        self.assertIn("finder.fixedSize(horizontal: false, vertical: true)", stage)
        self.assertIn("finder.aspectRatio(4 / 5, contentMode: .fit)", stage)


if __name__ == "__main__":
    unittest.main()
