import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


class FullEventWaitlist(unittest.TestCase):
    """QA-521: a full event never opened the sign-up form, the only place with the waitlist."""

    def test_the_page_asks_and_opens_the_form_on_the_full_ticket(self):
        live = read("App/CheinDataL11CheckoutLive.swift")
        ask = live.split("func waitlist(for event: L11LiveActivity)")[1].split("func officialEvent")[0]
        self.assertIn("await Self.waitlist(detail, action: event.action", ask)
        self.assertIn("waitlistTickets[event.id] = found?.ticketID", ask)
        form = live.split("func registration(activityID: String)")[1].split("func officialSignup")[0]
        self.assertIn(".environment(\\.registrationPreselectedTicketID, waitlistTickets[activityID])", form)

    def test_the_button_opens_the_form_and_the_page_reads_again(self):
        page = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift")
        button = page.split("case .waitlist(let place)?:")[1].split("case .signedUp?:")[0]
        self.assertIn("L11LiveDetailRoot.registrationPage", button)
        self.assertIn("waitlistOpened = true", button)
        self.assertIn("else if waitlistOpened { Task { await pullRefresh() } }", page)

    def test_a_slow_waitlist_answer_never_holds_the_event_back(self):
        load = read("CheinUI/Sources/L11Checkout/L11LiveDetail.swift").split("private func load() async {")[1].split("private func withWaitlist")[0]
        self.assertLess(load.index("activity = .read(result)"), load.index("await withWaitlist(result)"))

    def test_the_form_picks_a_full_ticket_only_for_its_waitlist(self):
        form = read("App/RegistrationSheetView.swift")
        self.assertIn("off: !flow.canPick(ticket))", form)
        dock = form.split("private var checkoutBar: some View {")[1].split("private var waitlistDock")[0]
        self.assertLess(dock.index("if flow.waitlistOnly {"), dock.index("checkoutBarControls"))

    def test_the_form_never_signs_up_on_a_full_ticket_without_a_held_place(self):
        self.assertIn("if selectedTicket?.isSoldOut == true && !hasActiveWaitlistOffer { return .soldOut }",
                      read("Core/RegistrationUIFlow.swift"))


if __name__ == "__main__":
    unittest.main()
