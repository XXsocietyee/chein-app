import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SUPPORT_SITES = [
    "CheinUI/Sources/L13Orders/Copy.swift",
    "CheinUI/Sources/L14Wallet/L14Copy.swift",
    "CheinUI/Sources/L12Passes/Copy.swift",
]
FAKE = re.compile(r"400-820-\d{4}|平均 2 分钟|Avg\. 2 min|about 2 minutes")


class SupportContactCopyChecks(unittest.TestCase):
    """QA-105 / QA-131: support sheets show the operator's published line, never design sample contacts."""

    def test_support_copy_has_no_sample_numbers_or_reply_claims(self):
        for site in SUPPORT_SITES:
            text = (ROOT / site).read_text(encoding="utf-8")
            self.assertIsNone(FAKE.search(text), site)
            self.assertIn("CheinSupportLine.display", text, site)

    def test_support_line_matches_the_published_legal_contact(self):
        line = (ROOT / "CheinUI/Sources/CheinDesign/CheinSupportLine.swift").read_text(encoding="utf-8")
        legal = (ROOT / "Core/SettingsSourceLegalCatalog.swift").read_text(encoding="utf-8")
        digits = re.search(r'digits = "(\d+)"', line).group(1)
        self.assertIn("客服电话：" + digits, legal)

    def test_passes_copy_puts_the_published_line_on_the_clipboard(self):
        model = (ROOT / "CheinUI/Sources/L12Passes/Model.swift").read_text(encoding="utf-8")
        self.assertIn("supportDial = CheinSupportLine.digits", model)

    def test_call_actions_dial_instead_of_toasting(self):
        for site in ["CheinUI/Sources/L13Orders/Screen.swift", "CheinUI/Sources/L13Orders/TicketViews.swift",
                     "CheinUI/Sources/L14Wallet/L14Model.swift"]:
            text = (ROOT / site).read_text(encoding="utf-8")
            self.assertIn("CheinSupportLine.call", text, site)

    def test_sheets_offer_only_what_the_player_can_use(self):
        """QA-414: the four support sheets draw their rows from CheinSupportLine.contact; the app sets the source."""
        for site in ["CheinUI/Sources/L13Orders/Screen.swift", "CheinUI/Sources/L14Wallet/L14Sheets.swift"]:
            text = (ROOT / site).read_text(encoding="utf-8")
            self.assertIn("static var rows: [CheinSupportContact.Row] { CheinSupportLine.contact.rows }", text, site)
        detail = (ROOT / "CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift").read_text(encoding="utf-8")
        self.assertIn("let contact = CheinSupportLine.contact\n", detail)
        self.assertIn("return contact == .sample ? [.chat, .phone] : contact.rows", detail)
        for site, use in [("CheinUI/Sources/L13Orders/Screen.swift", "ForEach(L13Support.rows)"),
                          ("CheinUI/Sources/L13Orders/TicketViews.swift", "ForEach(L13Support.rows)"),
                          ("CheinUI/Sources/L14Wallet/L14Sheets.swift", "ForEach(L14Support.rows)"),
                          ("CheinUI/Sources/L12Passes/ParticipationDetailScreen.swift", "let rows = L12Support.rows")]:
            self.assertIn(use, (ROOT / site).read_text(encoding="utf-8"), site)
        registry = (ROOT / "App/CheinDataLiveRegistry.swift").read_text(encoding="utf-8")
        self.assertIn("CheinSupportLine.source = { [weak session] in", registry)
        self.assertIn("UserMarketMemory.legalDocumentMarket(deployment: session?.operationalMarket)", registry)
        self.assertIn("chat: false", registry)

    def test_checkout_support_is_never_a_dead_tap(self):
        """联系客服 after the phone link in the ticket checkout: 投诉建议 for everyone, then the phone or the e-mail."""
        model = (ROOT / "App/TopicCheckoutLinkModel.swift").read_text(encoding="utf-8")
        self.assertIn("case .contactSupport: after { $0.asksSupport = true }", model)
        self.assertIn("Button(CheinPhoneLinkText.feedback.text(lang)) { model.showsFeedback = true }", model)
        self.assertIn('.navigationDestination(isPresented: $model.showsFeedback) { CheinRoutedPage(id: "complaint") }', model)
        sheet = (ROOT / "App/TopicSelfPlaySheet.swift").read_text(encoding="utf-8")
        self.assertIn("if phoneLink?.coversCheckout != true { model.flow.leave() }", sheet)
        # A read cancelled by the pushed page runs again; otherwise name and phone stay empty.
        checkout = (ROOT / "App/TopicPurchaseCheckoutView.swift").read_text(encoding="utf-8")
        self.assertIn("if Task.isCancelled, phoneLink?.coversCheckout == true { return }", checkout)


if __name__ == "__main__":
    unittest.main()
