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


    def test_legal_and_about_call_actually_dial(self):
        """QA-140: 呼叫 on the legal page and 拨打 in About open the dialer through the shared line."""
        legal = (ROOT / "CheinUI/Sources/L15Account/LegalScreen.swift").read_text(encoding="utf-8")
        self.assertIn(".confirmationDialog(", legal)
        self.assertIn("CheinSupportLine.call {", legal)
        self.assertNotIn("hub.choose(", legal)
        about = (ROOT / "CheinUI/Sources/L15Account/AboutScreen.swift").read_text(encoding="utf-8")
        self.assertIn("callPhone(CheinSupportLine.digits)", about)
        self.assertNotIn('"Call 152 2902 0419")) { hub.say', about)

if __name__ == "__main__":
    unittest.main()
