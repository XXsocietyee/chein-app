"""u3-allin13 signup: ticket and amount rows stack at the largest text sizes; the free button keeps 免费报名."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    return text.split(start)[1].split(end)[0]


KIT = "CheinUI/Sources/L11Checkout/LiveCheckoutKit.swift"
SHEET = "App/RegistrationSheetView.swift"


class SignupRowsAtAX5(unittest.TestCase):
    def test_value_row_puts_its_value_under_the_title(self):
        row = part(read(KIT), "public struct L11LiveValueRow", "public struct L11LiveLineRow")
        self.assertIn("@Environment(\\.dynamicTypeSize) private var typeSize", row)
        self.assertIn("private var stacked: Bool { typeSize.isAccessibilitySize }", row)
        self.assertIn("if stacked { valueText }", row)
        self.assertIn("if !stacked { valueText }", row)
        self.assertNotIn(".layoutPriority(1)", row)

    def test_ticket_sheet_price_goes_under_the_name(self):
        sheet = part(read(KIT), "public struct L11LiveTicketSheet", "public struct L11LiveSuccessHeader")
        self.assertIn("if typeSize.isAccessibilitySize { price(option) }", sheet)
        self.assertIn("if !typeSize.isAccessibilitySize { price(option) }", sheet)
        self.assertIn(".accessibilityAddTraits(selected ? .isSelected : [])", sheet)

    def test_ticket_card_fields_stack(self):
        card = part(read(KIT), "public struct L11LiveTicketCard", "public struct L11LiveGroup")
        self.assertIn("typeSize.isAccessibilitySize", card)
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: 12))", card)

    def test_fee_and_total_rows_stack(self):
        row = part(read(SHEET), "private struct RegistrationAmountRow: View", "private struct RegistrationIssueText:")
        self.assertIn("private var stacked: Bool { typeSize.isAccessibilitySize }", row)
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: 4))", row)
        self.assertIn(".multilineTextAlignment(stacked ? .leading : .trailing)", row)
        self.assertNotIn("HStack(alignment: .center, spacing: 12)", row)

    def test_free_button_reads_sign_up_free(self):
        sheet = read(SHEET)
        self.assertIn('case .confirmSignup: return PlayCloseCopy.text("免费报名", "Sign up free", locale)', sheet)
        self.assertNotIn("免费领取", sheet)


if __name__ == "__main__":
    unittest.main()
