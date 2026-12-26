"""orders (all-in 13, 12-26): the named points of the orders row in the thirteenth group."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class PendingOrderPaymentTests(unittest.TestCase):
    """order-detail: payment is closed in 1.0, so a live unpaid order has no 去支付 and one clear line."""

    def test_release_keeps_registration_pay_closed(self):
        cap = read("Core/ChinaReviewedRouteCapability.swift")
        forced = body(cap, "public static func forcedOff(_ path: String) -> String? {")
        self.assertIn('key == "/api/registration/pay" || key == "/api/registration/pay/app"', forced)
        self.assertIn("public static var paymentEnabled: Bool { testDerivation?(.payment) ?? false }", cap)

    def test_live_pending_order_says_payment_is_not_in_the_app(self):
        src = read("CheinUI/Sources/L13Orders/OrderDetailView.swift")
        line = body(src, "private var statusLine: CheinCopy? {")
        pending = line[line.index("case .pendingPayment:"):line.index("case .notStarted:")]
        self.assertIn("if isPaying { return L13Copy.payConfirmingLine }", pending)
        self.assertIn("if session.data != nil { return L13LiveCopy.payUnavailable }", pending)
        self.assertLess(pending.index("payConfirmingLine"), pending.index("payUnavailable"))

    def test_no_pay_button_in_the_pending_footer(self):
        src = read("CheinUI/Sources/L13Orders/OrderDetailView.swift")
        start = src.index("        case .pendingPayment:\n            // MP order-detail `cancelOrder`")
        footer = src[start:src.index("        case .inProgress, .nonRefundable:", start)]
        self.assertIn("L13Copy.cancelOrder", footer)
        self.assertNotIn("L13Copy.pay", footer.replace("L13Copy.processingShort", ""))
        self.assertNotIn("payAmount", footer)


if __name__ == "__main__":
    unittest.main()
