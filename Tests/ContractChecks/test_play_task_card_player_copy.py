import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
CARD = ROOT / "App/DesignSystem/CYBusinessComponents.swift"
SUMMARY = ROOT / "App/PlayTaskSummaryView.swift"
CATALOG = ROOT / "Resources/Localizable.xcstrings"


class PlayTaskCardPlayerCopyChecks(unittest.TestCase):
    """QA-096: the station task card shows players their state, never request / receipt / draft ids."""

    def test_card_never_draws_internal_ids(self):
        text = CARD.read_text(encoding="utf-8")
        for key in ("cyTask.retryHint", "cyTask.receiptNo", "cyTask.draftId", '"cyTask.submitting \\('):
            self.assertNotIn(key, text)

    def test_station_copy_has_no_receipt_jargon(self):
        literals = re.findall(r'copy\.t\("([^"]*)", "([^"]*)"\)', SUMMARY.read_text(encoding="utf-8"))
        self.assertTrue(literals)
        for zh, en in literals:
            for phrase in ("回执", "幂等"):
                self.assertNotIn(phrase, zh)
            self.assertNotIn("receipt", en.lower())
        strings = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
        for key in ("cyTask.queryReceipt", "cyTask.viewReceipt", "cyTask.offline %@", "cyTask.viewDraft"):
            for lang in ("zh-Hans", "en"):
                value = strings[key]["localizations"][lang]["stringUnit"]["value"]
                for phrase in ("回执", "草稿", "receipt", "draft", "切勿"):
                    self.assertNotIn(phrase, value, (key, lang))


if __name__ == "__main__":
    unittest.main()
