"""K50-P03 lane-layout: MP official-detail/index.wxml:2 puts the SIGNUP recovery card (`recoveryShown`)
first in od-root. The native detail draws it as the first row under the hero and shares one flow with 参与情况."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DETAIL = (ROOT / "App/OfficialEventDetailView.swift").read_text(encoding="utf-8")
ACTIONS = (ROOT / "App/OfficialActionViews.swift").read_text(encoding="utf-8")
GAP = (ROOT / "App/PlayerGapViews.swift").read_text(encoding="utf-8")


class OfficialDetailSignupRecoveryTop(unittest.TestCase):
    def test_recovery_is_first_list_row(self):
        # f20cadc18: the List became a ScrollView / LazyVStack under the full-bleed hero photo; the recovery card is
        # the first row after the hero, above the facts and everything else.
        start = DETAIL.index("return ScrollView {\n            LazyVStack(")
        rows = DETAIL[start:].split("\n", 2)[2]
        lines = [line.strip() for line in rows.split("\n") if line.strip()]
        self.assertEqual(lines[0], "officialFullBleedHero(event: event, presentation: presentation)")
        self.assertEqual(lines[1], "signupRecovery()")
        self.assertEqual(DETAIL.count("signupRecovery()") - DETAIL.count("func signupRecovery()"), 1)
        self.assertLess(DETAIL.index("signupRecovery()", start), DETAIL.index("OfficialDetailFactsStrip(", start))

    def test_recovery_part_and_shared_flow(self):
        self.assertIn("part: .recovery, sharedFlow: flow", DETAIL)
        self.assertIn("signupFlow: signupFlow)", DETAIL)
        self.assertIn("part: signupFlow == nil ? .all : .action", ACTIONS)
        self.assertIn("sharedFlow: signupFlow", ACTIONS)

    def test_parts_split_on_mp_recovery_shown(self):
        self.assertIn("case .unknown, .settled: return true", GAP)
        self.assertIn("case .idle, .busy, .storageError: return false", GAP)


if __name__ == "__main__":
    unittest.main()
