"""QA-470 / 471 / 472: the order's own ticket opens, reading back keeps its place, a card without a title says what it is."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class OwnTicketAndSystemChat(unittest.TestCase):
    def test_entry_code_never_opens_the_plain_deck(self):
        src = read("CheinUI/Sources/L13Orders/OrderDetailView.swift")
        entry = src.split("private func openEntry() {")[1].split("@ViewBuilder")[0]
        self.assertIn('session.go(CheinLink.to("ticket-detail"), params: ["id": order.id])', entry)
        self.assertIn('session.go(CheinLink.to("ticket-wallet"), params: ["focusId": order.id])', entry)
        self.assertNotIn('session.go(CheinLink.to("ticket-wallet"))', entry)

    def test_the_wallet_opens_on_the_ticket_without_a_code(self):
        self.assertIn("session.goTickets(focus: ticketID)", read("CheinUI/Sources/L13Orders/Screen.swift"))
        self.assertIn('go(wallet, params: focus.map { ["focusId": $0] } ?? [:])', read("CheinUI/Sources/L13Orders/Session.swift"))

    def test_the_held_row_outlives_the_read(self):
        src = read("CheinUI/Sources/L06Messages/ChatLive.swift")
        load = src.split("func loadLiveEarlier() {")[1].split("// MARK:")[0]
        self.assertIn("if model.messages.count == count { model.keepTop = nil }", load)

    def test_a_real_system_chat_opens_at_the_newest_message(self):
        src = read("CheinUI/Sources/L06Messages/ChatView.swift")
        # QA-566 (allin7 dialogs): the rule moved into `opensAtEnd(system:live:phase:empty:)`; a chat without messages
        # opens at the top, a real system chat with messages still at its newest one.
        self.assertIn('Self.opensAtEnd(system: isSystem, live: live.isOn, phase: model.phase, empty: model.messages.isEmpty)', src)
        self.assertIn('return !(system && !live || phase == "empty")', src)
        self.assertIn('.defaultScrollAnchor(opensAtEnd ? .bottom : .top)', src)

    def test_a_chat_being_read_is_not_called_unavailable(self):
        # QA-476: 会话不可用 stood in the bar for the seconds of the first read.
        src = read("CheinUI/Sources/L06Messages/ChatView.swift")
        line = src.split("var lockedLine: CheinCopy {")[1].split("var lockedComposer")[0]
        self.assertIn('live.isOn && ["loading", "error"].contains(model.phase)', line)
        self.assertEqual(src.count("会话不可用"), 2)  # the comment and lockedLine

    def test_a_card_is_never_called_card(self):
        src = read("CheinUI/Sources/L06Messages/U3ChatLive.swift")
        self.assertIn("card.title.isEmpty ? untitled(card.kind) : plain(card.title)", src)
        self.assertNotIn('CheinCopy(zh: "卡片", en: "Card")', src)


if __name__ == "__main__":
    unittest.main()
