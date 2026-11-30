"""mp-club r3 pass 115: a retired club edit visit never shows a dead Retry or an endless skeleton."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]
VIEW = ROOT / "App/ClubOperationsViews.swift"
CATALOG = ROOT / "Resources/Localizable.xcstrings"


class ClubOperationsVisitClosedTests(unittest.TestCase):
    def setUp(self):
        self.source = VIEW.read_text(encoding="utf-8")

    def test_background_retire_clears_loading(self):
        self.assertIn(
            "if draftVisit.enabled { draftVisit.retire(); profileDraft.retire(); snapshot = nil; loading = false };",
            self.source,
        )

    def test_retired_visit_shows_close_row_before_retry(self):
        row = self.source.index("ClubOperationsVisitClosedRow { dismiss() }")
        retry = self.source.index('Button("club.ops.retryRead")')
        self.assertLess(row, retry)
        gate = self.source[self.source.rindex("if snapshot == nil", 0, row):row]
        self.assertIn("!draftVisit.matches(target: target, identity: identity, access: access)", gate)
        self.assertIn("} else if snapshot == nil, identity != nil, access.isConfigured, !loading {", self.source[row:retry])

    def test_copy_in_both_languages(self):
        strings = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
        for key in ["club.ops.visitClosed", "club.ops.visitClosed.reopen"]:
            loc = strings[key]["localizations"]
            self.assertTrue(loc["en"]["stringUnit"]["value"])
            self.assertTrue(loc["zh-Hans"]["stringUnit"]["value"])


if __name__ == "__main__":
    unittest.main()
