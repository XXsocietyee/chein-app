"""QA-493: 取消报名 follows the server's `refundable`; a free order reads 免费 in 我的 too.
QA-470: 去票夹 on a route page opens the wallet on that route's ticket."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class QA493(unittest.TestCase):
    def test_free_order_without_a_refund_right_offers_support_not_cancel(self):
        page = read("CheinUI/Sources/L13Orders/OrderDetailView.swift")
        footer = page[page.index("private var footer: some View"):page.index("private var entryButton")]
        rule = footer.index("} else if order.canRefund == false, order.free {")
        self.assertLess(rule, footer.index("cancelFree()"))
        self.assertIn("session.sheet = .customerService", footer[rule:footer.index("cancelFree()")])
        self.assertEqual(page.count("cancelFree()"), 2)  # the button and the function

    def test_status_line_promises_no_cancel_the_server_refuses(self):
        page = read("CheinUI/Sources/L13Orders/OrderDetailView.swift")
        self.assertRegex(page, r'if order\.free, order\.statusTag != nil \|\| order\.canRefund == false \{ return nil \}')

    def test_me_list_uses_the_order_pages_free_rule(self):
        self.assertIn("free: L13LiveMap.isFree(row)", read("App/CheinDataL01FrameLive.swift"))
        orders = read("App/CheinDataL13OrdersLive.swift")
        self.assertIn("let free = isFree(row)", orders)
        self.assertRegex(orders, re.compile(r"static func isFree\(_ row: ProfileOrder\) -> Bool \{\s+row\.historyFacts\.totalAmountIsZero"))
        self.assertIn("order.free ? (lang == .en ? \"Free\" : \"免费\") : price(order.amount)",
                      read("CheinUI/Sources/L01Frame/L01MeLive.swift"))

    def test_route_page_opens_its_own_ticket(self):
        page = read("CheinUI/Sources/L17Topics/Topics.swift")
        self.assertEqual(page.count('session.go(CheinLink.to("ticket-wallet")'), 1)  # openWallet() only
        self.assertIn('params: L17Live.serverID(topicID).map { ["focusId": "topic-\\($0)"] } ?? [:])', page)
        self.assertEqual(page.count("openWallet()"), 6)
        wallet = read("CheinUI/Sources/L13Orders/TicketViews.swift")
        self.assertIn("$0.topicID == topic && !$0.completed", wallet)
        self.assertIn("topicID: row.ownerType == 1 ? row.ownerID.map { String($0) } : nil", read("App/CheinDataL13OrdersLive.swift"))


if __name__ == "__main__":
    unittest.main()
