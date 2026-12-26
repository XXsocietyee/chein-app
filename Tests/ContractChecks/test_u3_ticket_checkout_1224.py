"""QA on the real 28 (12-24): 确认订单 of a play ticket. The agreement text lay under the main button and the bar's
buttons covered the rows; the page still had the retired look. It is drawn with the parts of the event sign-up now."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class TicketCheckoutTests(unittest.TestCase):
    def setUp(self):
        self.view = (ROOT / 'App/TopicPurchaseCheckoutView.swift').read_text(encoding='utf-8')
        self.sheet = (ROOT / 'App/TopicSelfPlaySheet.swift').read_text(encoding='utf-8')

    def test_the_page_uses_the_approved_checkout_parts(self):
        self.assertEqual(self.view.count('L11LiveCheckoutPage('), 2)
        for old in ('CYGroupedSectionCard', 'cyBottomCTA', 'CYRevolutField', '.buttonStyle(.cy(', 'Toggle('):
            self.assertNotIn(old, self.view)

    def test_a_free_ticket_without_a_quote_never_says_pay(self):
        free = self.view.split('private var payIsFree: Bool {')[1].split('private var canPay')[0]
        self.assertIn('(quotedPay ?? selected?.listedPrice) == .zero', free)

    def test_the_consent_stands_in_the_dock_and_is_never_on_by_default(self):
        dock = self.view.split('private var dock: some View {')[1].split('private var payTitle')[0]
        self.assertLess(dock.index('L11LiveConsentLine('), dock.index('L11LiveDockButton(payTitle'))
        self.assertIn('isOn: consented, enabled: canEditConsent', dock)
        self.assertIn('enabled: canPay && canCreate, busy: paying, action: submit', dock)
        self.assertNotIn('consented = true', self.view)
        # The notice the consent refers to stays readable on the page.
        self.assertIn('Link(destination: documentURL)', self.view)

    def test_a_missing_price_can_be_read_again(self):
        row = self.view.split('private var priceMissingRow: some View {')[1].split('private func billLine')[0]
        refused, failed = row.split('} else if selected?.kind == .standard {')[:2]
        for part in (refused, failed):
            self.assertEqual(part.count('actionTitle:'), 1)
            self.assertIn('await refreshQuote(', part)
        # The server's reason on the Chinese page only.
        self.assertIn('PlayCloseCopy.text(refusal, "This ticket', refused)
        self.assertIn('"重新获取价格"', refused)

    def test_the_composer_is_closed_not_done(self):
        bar = self.sheet.split('.toolbar {')[1].split('.task { await openFlow() }')[0]
        self.assertIn('if !showsComposer {', bar)
        self.assertNotIn('xmark', bar)
        self.assertIn('onClose: { model.flow.leave(); dismiss() }', self.sheet)
        ticket = self.view.split('private var ticketScreen: some View {')[1].split('private func ticketRow')[0]
        self.assertIn('ToolbarItem(placement: .cancellationAction)', ticket)
        self.assertIn('Image(systemName: "xmark")', ticket)


if __name__ == '__main__':
    unittest.main()
