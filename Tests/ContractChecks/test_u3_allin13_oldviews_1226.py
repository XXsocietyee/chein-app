"""u3-allin13 oldviews (12-26): the four old App screens the native pages still fall back to."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class RoamPlaceCodeIsTheServers(unittest.TestCase):
    def test_place_code_link_opens_the_issued_code_page(self):
        text = read("App/RoamItemDetailView.swift")
        self.assertIn("RoamCityVoucherCodeView(", text)
        self.assertNotIn("CYCityNodeCodeView", text)
        # No code is ever made up on the phone.
        self.assertNotIn('"CY\\(partA)', text)
        self.assertNotIn("chengyin://citynode/verify", text)

    def test_issued_code_page_still_asks_the_server(self):
        text = read("App/RoamSubpageParityViews.swift")
        body = text[text.index("struct RoamCityVoucherCodeView"):]
        self.assertIn("kind: .cityVoucher", body[:1500])
        self.assertIn("verificationCodeFactory", body[:1500])


class TemplateDetailStopTotal(unittest.TestCase):
    def test_both_totals_read_the_server_location_count(self):
        text = read("App/DiscoveryTemplateDetailView.swift")
        self.assertIn("static func routeStopCount(_ item: PublicTopicTemplateDetail) -> Int", text)
        self.assertIn("return max(item.locationCount ?? 0, listed)", text)
        self.assertEqual(text.count("let stopCount = Self.routeStopCount(item)"), 2)
        self.assertNotIn("item.chapters.reduce(0) { $0 + $1.nodes.count }", text)


class ClubInlineJoinRefusal(unittest.TestCase):
    def test_refusal_keeps_a_short_chinese_server_sentence(self):
        text = read("App/ClubHomeView.swift")
        self.assertIn("case .rejected(let failure):", text)
        self.assertIn("ClubInlineJoinReason.text(failure.message, locale: locale)", text)
        helper = text[text.index("enum ClubInlineJoinReason"):]
        helper = helper[:helper.index("\n}\n")]
        self.assertIn("languageCode == .chinese", helper)
        self.assertIn("PlayerSafeMessage.display(server)", helper)
        self.assertIn("text.count <= 80", helper)
        self.assertIn('"exception"', helper)
        self.assertIn('"error"', helper)
        # Our own line stays for English pages and anything else.
        self.assertIn('else { inlineJoin[id] = .notice("club.action.rejected") }', text)
        self.assertTrue(re.search(r"case \.reason\(let sentence\)\? = inline \{\s*Text\(verbatim: sentence\)", text))

    def test_ai_plan_stays_closed(self):
        text = read("App/ClubHomeView.swift")
        self.assertIn("if PlayerLaunch.aiFeaturesEnabled && !discoveryScope.isMerchantViewer", text)
        self.assertIn("public static let aiFeaturesEnabled = false", read("Core/PlayerLaunch.swift"))


if __name__ == "__main__":
    unittest.main()
