"""ui-3 (#1030 follow-up): the live meeting-point sheets use the shared map rows (CheinMapApp), and an address that
is not usable shows no map rows. Source guards only (not compiled)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class LiveAddressSheetTests(unittest.TestCase):
    def test_sheet_uses_the_shared_map_rows_only_with_a_usable_address(self):
        sheet = read("CheinUI/Sources/L11Checkout/LiveAddressSheet.swift")
        self.assertIn("static func usable(address: String) -> String? { CheinMapApp.usable(address) }", sheet)
        rows = sheet.split("if let text = usableAddress {")[1].split("if let outcome {")[0]
        self.assertIn("ForEach(Array(apps.enumerated())", rows)
        self.assertIn("open(app)", rows)
        self.assertIn("copy(text)", rows)
        # Before the guard: the address line only, no map row and no copy row.
        head = sheet.split("if let text = usableAddress {")[0].split("public var body: some View {")[1]
        self.assertNotIn("open(app)", head)
        self.assertNotIn("copy(", head)
        self.assertIn("apps = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed()", sheet)
        self.assertIn("guard await !app.open(name: name, address: address, point: point) else { return }", sheet)
        self.assertNotIn("maps.apple.com", sheet)

    def test_live_pages_open_the_sheet_and_no_own_maps_link_is_left(self):
        detail = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        self.assertIn("L11LiveAddressSheet(name: place, address: event.address ?? place, point: event.point, onClose: { placeOpen = false })", detail)
        self.assertNotIn("L11PlaceLink", detail)
        sheet = read("App/RegistrationSheetView.swift")
        self.assertIn("L11LiveAddressSheet(name: placeSheet, address: placeSheet", sheet)
        self.assertIn("let place = checkout.venue.flatMap { CheinMapApp.usable($0) }", sheet)
        self.assertNotIn("maps.apple.com", sheet)
        self.assertNotIn("func venueMapURL", sheet)
        chrome = read("CheinUI/Sources/L11Checkout/Chrome.swift")
        self.assertNotIn("正在打开 Apple 地图", chrome)
        self.assertIn("if full, CheinMapApp.usable(address) != nil {", chrome)
        self.assertIn("if let text = CheinMapApp.usable(address) {", chrome)

    def test_title_is_the_meeting_point_and_hints_say_what_opens(self):
        sheet = read("CheinUI/Sources/L11Checkout/LiveAddressSheet.swift")
        self.assertIn('.cheinSheetBar(CheinCopy(zh: "集合点", en: "Meeting point").text(lang), close: onClose)', sheet)
        self.assertNotIn(".cheinSheetBar(name,", sheet)
        self.assertIn("guard await !app.open(name: name, address: address, point: point)", sheet)
        detail = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        self.assertIn('t("打开集合点", "Opens the meeting point")', detail)
        app = read("App/RegistrationSheetView.swift")
        self.assertIn('PlayCloseCopy.text("打开集合点", "Opens the meeting point", locale)', app)
        self.assertNotIn("registration.sheet.opensInMaps", app)

    def test_the_event_point_reaches_the_map_rows(self):
        sheet = read("CheinUI/Sources/L11Checkout/LiveAddressSheet.swift")
        self.assertIn("point: CheinMapPoint? = nil", sheet)
        self.assertIn("app.open(name: name, address: address, point: point)", sheet)
        app = read("App/RegistrationSheetView.swift")
        point = app.split("private var eventPoint: CheinMapPoint? {")[1].split("}\n")[0:3]
        self.assertIn("guard summary.hasValidCoordinates else { return nil }", "}".join(point))
        self.assertIn("return CheinMapPoint(latitude: summary.latitude, longitude: summary.longitude)", app)
        self.assertIn("point: eventPoint, onClose:", app)

    def test_the_event_page_hands_over_the_full_address_and_the_point(self):
        # QA-467: two places can share a name, so the sheet, 复制地址 and the map apps get the stored address.
        live = read("App/CheinDataL11CheckoutLive.swift")
        self.assertIn("address: nonempty(summary.address),", live)
        self.assertIn("point: summary.hasValidCoordinates ? CheinMapPoint(latitude: summary.latitude, longitude: summary.longitude) : nil", live)


if __name__ == "__main__":
    unittest.main()
