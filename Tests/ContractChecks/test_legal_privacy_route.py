import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class LegalPrivacyRouteChecks(unittest.TestCase):
    def test_privacy_guide_keeps_its_document_on_the_session_screen(self):
        """QA-117: legal?type=privacy must not fall back to the user agreement on the old screen."""
        route = (ROOT / "CheinUI/Sources/CheinRoute/CheinRoute.swift").read_text(encoding="utf-8")
        self.assertIn('if id == "legal" && params["type"] == "privacy" { return "legal-privacy" }', route)
        self.assertIn('case "legal-privacy": "legal-privacy"', route)
        self.assertIn('"legal", "legal-privacy", "deregister"', route)
        app = (ROOT / "App/QuestifyApp.swift").read_text(encoding="utf-8")
        self.assertIn('case "legal-privacy":\n            SettingsLegalDocumentView(type: .privacyPolicy', app)

    def test_deregister_consent_reads_its_state(self):
        """QA-117: the consent ring is a toggle announced 已勾选 / 未勾选, never 已选择 while unchecked."""
        text = (ROOT / "CheinUI/Sources/L15Account/DeregisterScreen.swift").read_text(encoding="utf-8")
        self.assertNotIn(".accessibilityAddTraits(agreed ? .isSelected : [])", text)
        self.assertIn('agreed ? C("已勾选", "Checked") : C("未勾选", "Not checked")', text)


if __name__ == "__main__":
    unittest.main()
