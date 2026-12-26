"""u3 allin15 contracts (12-26): the corrected expectations keep protecting behaviour.

Source checks only. They make sure the stale assertions repaired in this group were replaced by
assertions on today's reviewed behaviour, not dropped.
"""
from pathlib import Path
import unittest

HERE = Path(__file__).resolve().parent


def read(name):
    return (HERE / name).read_text(encoding="utf-8")


class AllIn15ContractsKeepTheirProtection(unittest.TestCase):
    def test_growth_score_still_bans_fixed_sizes_and_pins_the_display_token(self):
        src = read("test_accessibility_hardening_wave.py")
        body = src.split("def test_no_fixed_system_size_fonts(self):", 1)[1].split("\n    def ", 1)[0]
        self.assertIn("self.assertNotIn('.system(size:', src('App/GrowthCenterView.swift'))", body)
        self.assertIn("self.assertNotIn('.system(size:', wallet)", body)
        self.assertIn(".cyText(.display, weight: .semibold, monospacedDigit: true)'), 2)", body)

    def test_domain_rules_keep_every_file_under_a_rule(self):
        src = read("test_global_chrome_domain_contract.py")
        for rel in ["App/PublicMerchantHomeView.swift", "App/ProjectEditView.swift", "App/TemplateAuthoringView.swift"]:
            self.assertIn(f'read_swift("{rel}")', src, rel)
        self.assertIn('.cyDomainScreen(.player)", public_home)', src)
        self.assertIn('operationScope == "MERCHANT" ? .merchant : .player)', src)
        merchant = src.split("def test_merchant_and_coop_screens_use_merchant_light_domain_not_player_dark", 1)[1]
        merchant = merchant.split("src = read_swift(rel)", 1)[0]
        self.assertGreaterEqual(merchant.count('"App/'), 17)
        editor = src.split("def test_creator_studio_and_topic_editor_use_topic_editor_domain", 1)[1]
        editor = editor.split("src = read_swift(rel)", 1)[0]
        for rel in ["App/SessionPublishingModesView.swift", "App/StoryRuleEditorView.swift", "App/CreatorContentViews.swift"]:
            self.assertIn(rel, editor)


if __name__ == "__main__":
    unittest.main()
