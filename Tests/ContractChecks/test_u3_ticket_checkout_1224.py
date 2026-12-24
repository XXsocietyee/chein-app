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

    def test_the_consent_stands_in_the_dock_and_is_never_on_by_default(self):
        dock = self.view.split('private var dock: some View {')[1].split('private var payTitle')[0]
        self.assertLess(dock.index('L11LiveConsentLine('), dock.index('L11LiveDockButton(payTitle'))
        self.assertIn('isOn: consented, enabled: canEditConsent', dock)
        self.assertIn('enabled: canPay && canCreate, busy: paying, action: submit', dock)
        self.assertNotIn('consented = true', self.view)
        # The notice the consent refers to stays readable on the page.
        self.assertIn('Link(destination: documentURL)', self.view)

    def test_a_failed_price_has_one_retry_and_a_refusal_says_why(self):
        row = self.view.split('private var priceMissingRow: some View {')[1].split('private func billLine')[0]
        self.assertEqual(row.count('actionTitle:'), 1)
        self.assertLess(row.index('checkout.refusal'), row.index('报价加载失败'))

    def test_the_composer_is_closed_not_done(self):
        bar = self.sheet.split('ToolbarItem(placement: .confirmationAction) {')[1].split('.task { await openFlow() }')[0]
        self.assertIn('if showsComposer {', bar)
        self.assertIn('Image(systemName: "xmark")', bar)


if __name__ == '__main__':
    unittest.main()
