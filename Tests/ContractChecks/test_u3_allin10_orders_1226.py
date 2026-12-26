"""orders (all-in 10, 12-26): the named points of the orders row in the tenth group."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class SegmentTapAreaTests(unittest.TestCase):
    """coupon-wallet and order-list tabs: the 36 pt pill keeps its look, its tap area is 44 pt."""

    def test_segment_tap_area_reaches_44(self):
        src = read("CheinUI/Sources/L13Orders/L13Rows.swift")
        bar = body(src, "struct L13SegmentBar: View {", "\n}\n")
        self.assertIn("minHeight: 36", bar)
        self.assertIn(".padding(.vertical, (CheinHit.minimum - 36) / 2)", bar)
        self.assertIn(".contentShape(Rectangle())", bar)
        # The pill is drawn before the padding, so the padding only grows the tap area.
        self.assertLess(bar.index('matchedGeometryEffect(id: "l13-segment"'), bar.index("(CheinHit.minimum - 36) / 2"))
        self.assertIn(".accessibilityAddTraits(selected == index ? .isSelected : AccessibilityTraits())", bar)
        self.assertNotIn("        .padding(3)\n", bar)


class RefundCurrencyTests(unittest.TestCase):
    """refund: the server's `currency` of `api/registration/info` reaches every live figure of the page."""

    def test_quote_carries_the_currency(self):
        data = read("CheinUI/Sources/L13Orders/L13OrdersData.swift")
        self.assertIn("public let currency: String?", body(data, "public struct L13RefundQuote", "\n}\n"))
        live = read("App/CheinDataL13OrdersLive.swift")
        self.assertIn("currency: detail.currency)", body(live, "static func quote("))

    def test_live_figures_use_it(self):
        src = read("CheinUI/Sources/L13Orders/RefundView.swift")
        self.assertIn("quote?.currency ?? confirmed?.currency", src)
        self.assertIn("L13Money.compact(amount, currency: currency)", body(src, "private var backItems"))
        self.assertIn("L13Money.exact(amount, currency: fresh?.currency)", body(src, "private func ask("))
        self.assertIn("L13Money.exact(value, currency: currency)", body(src, "private var successSteps"))
        money = read("CheinUI/Sources/L13Orders/Fixtures.swift")
        self.assertIn('if code == "USD" { return "US$" }', money)


class MenuRowWaitsTests(unittest.TestCase):
    """QA-575: a sheet opened from a row of a closing action sheet waits for `CheinSystemPopupGate.closed()`."""

    def test_sheet_menus_wait(self):
        src = read("CheinUI/Sources/L13Orders/Screen.swift")
        row = body(src, "private func row(_ title: CheinCopy, _ run: @escaping () -> Void) -> L13SheetRow {")
        self.assertIn("let fromMenu: Bool = session.sheet?.isMenu == true", row)
        self.assertIn("guard fromMenu else { return run() }", row)
        self.assertLess(row.index("await CheinSystemPopupGate.closed()"), row.rindex("run()"))

    def test_cover_menus_wait(self):
        src = read("CheinUI/Sources/L13Orders/TicketViews.swift")
        host = body(src, "struct L13CoverHost: View {", "\n}\n")
        action = host[host.index("CheinPopupAction(row.title.text(lang)) {"):]
        action = action[:action.index("onClose:")]
        self.assertIn("close(from: cover.id)", action)
        self.assertLess(action.index("await CheinSystemPopupGate.closed()"), action.index("row.run()"))


class FirstScanOnlyWithAScanTests(unittest.TestCase):
    """QA-584: order-detail draws 首次扫码 (step and status line) only when the server states a scan."""

    def test_live_map_keeps_only_a_real_scan(self):
        live = read("App/CheinDataL13OrdersLive.swift")
        scan = body(live, "static func firstScan(_ row: ProfileOrder")
        self.assertIn("guard OrderLifecycleTime.date(raw) != nil else { return nil }", scan)
        self.assertIn("firstScanAt: firstScan)", live)

    def test_detail_needs_a_scan(self):
        src = read("CheinUI/Sources/L13Orders/OrderDetailView.swift")
        steps = body(src, "private var liveTimeline: [L13TimelineStep] {")
        self.assertIn("if let scanned = time(facts?.firstScanAt) ?? time(facts?.redeemedAt) {", steps)
        self.assertNotIn("time: time(facts?.redeemedAt), phase: .done))", steps)
        line = body(src, "private var statusLine: CheinCopy? {")
        self.assertIn("if session.data != nil, !hasScan { return nil }", line)


if __name__ == "__main__":
    unittest.main()
