"""QA-487 / QA-488: a value row keeps its value on one line, and a finished free play never shows payment words."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class FreePlayFinished(unittest.TestCase):
    def test_the_value_has_room_beside_the_title(self):
        row = read("CheinUI/Sources/L11Checkout/LiveCheckoutKit.swift").split("public struct L11LiveValueRow")[1].split("public struct L11LiveLineRow")[0]
        self.assertNotIn(".layoutPriority(1)", row)

    def test_the_old_payment_form_is_gone(self):
        page = read("App/TopicSelfPlaySheet.swift").split("@MainActor struct TopicSelfPlayUnavailableSheet")[0]
        for old in ("Form {", "topic.priceUnknown", "contextSelfPlay.paymentNotice", "mp.pass.checkout", "present(.missing"):
            self.assertNotIn(old, page)
        self.assertIn("model.flow.order?.payableAmount", page)
        self.assertIn("await model.flow.refreshOrder()", page)

    def test_a_free_order_is_never_called_paid(self):
        sheet = read("App/PaymentProviderReturnSheet.swift")
        self.assertIn('if model.flow.detail?.payableAmount == .zero { return "registration.result.success" }', sheet)

    def test_the_topic_page_waits_after_the_sign_up(self):
        page = read("CheinUI/Sources/L17Topics/Topics.swift")
        self.assertIn("onDismiss: { rereadAfterSignUp() }", page)
        self.assertIn("if signUpReread, !applied { return .updating }", page)


if __name__ == "__main__":
    unittest.main()
