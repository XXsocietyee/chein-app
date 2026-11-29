"""mp-nav r3: chein://ticket/<id> (event-countdown widget) opens the pass sheet on that wallet ticket. Source guards only."""
from pathlib import Path
import unittest
R = Path(__file__).resolve().parents[2]


class TicketLinkFocusWiringTests(unittest.TestCase):
    def read(self, p):
        return (R / p).read_text()

    def test_root_keeps_the_linked_ticket_id(self):
        s = self.read('App/QuestifyApp.swift')
        self.assertIn('case .ticket(let id):', s)
        self.assertIn('deepLinkTicketID = id; deepLinkTicketPass = true', s)
        self.assertIn('ticketPassFocusID:deepLinkTicketID,presentsTicketPass:$deepLinkTicketPass', s)

    def test_passport_and_account_hand_it_to_the_pass_sheet(self):
        self.assertIn('ticketPassFocusID: ticketPassFocusID', self.read('App/PassportView.swift'))
        s = self.read('App/AccountView.swift')
        self.assertIn('ticketPassFocus = ticketPassFocusID; showsTicketPass = true', s)
        self.assertIn('focusTicketID: ticketPassFocus)', s)
        self.assertIn('onDismiss: { ticketPassFocus = nil;', s)

    def test_pass_sheet_leads_with_the_focus_ticket_after_a_swipe_choice(self):
        s = self.read('App/TicketPassSheet.swift')
        sel = s.index('if let selectedID, let t = snapshot.tickets.first(where: { $0.id == selectedID }) { return t }')
        foc = s.index('if let focusTicketID, let t = snapshot.tickets.first(where: { $0.id == focusTicketID }) { return t }')
        pick = s.index('return CYPassCardPick.index(in: snapshot.tickets)')
        self.assertLess(sel, foc)
        self.assertLess(foc, pick)

    def test_widget_link_carries_the_wallet_id(self):
        self.assertIn('URL(string: "chein://ticket/\\(id)")', self.read('Core/QuestWidgetBoard.swift'))


if __name__ == '__main__':
    unittest.main()
