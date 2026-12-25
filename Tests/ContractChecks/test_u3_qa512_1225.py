import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SHEET = (ROOT / "App/RegistrationSheetView.swift").read_text(encoding="utf-8")


class SignUpTotalHasItsCurrency(unittest.TestCase):
    """QA-512: the sign-up total had no yuan sign and said the currency was unconfirmed, right before paying."""

    def test_no_amount_to_pay_is_shown_without_a_currency(self):
        quote = SHEET.split("private var quoteSection: some View {")[1].split("private var feeCardOffersRetry")[0]
        total = quote.split('key: "registration.form.total"')[1].split(".accessibilityIdentifier")[0]
        self.assertIn("currencyCode: RegistrationUIMoney.payableDisplayCode(quote.currency)", total)
        self.assertIn("listedPrice: flow.selectedTicket?.price == .zero", total)
        self.assertIn("gatedPayAmount(review.quote.payAmount, currency: review.quote.currency)", SHEET)
        self.assertNotIn("RegistrationUIMoney.display(amount, locale: locale)", SHEET)
        result = SHEET.split('key: "registration.form.total", amount: result.payableAmount')[1][:260]
        self.assertIn("RegistrationUIMoney.payableDisplayCode($0.currency)", result)

    def test_a_free_ticket_offers_no_coupons(self):
        self.assertIn("else if Self.positive(flow.selectedTicket?.price), case .ready(let coupons) = couponPhase", SHEET)


if __name__ == "__main__":
    unittest.main()
