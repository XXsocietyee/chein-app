"""citynode-code live: a code that expired without a new one ends in a retry, never in an endless wait."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class CityCodeExpired(unittest.TestCase):
    def test_a_stuck_expired_code_offers_a_retry(self):
        live = (ROOT / "App/CheinDataL04CityCodeLive.swift").read_text(encoding="utf-8")
        waiting = live[live.index("case .review, .loading, .paused:"):live.index("case .expired:")]
        self.assertIn("return .loading", waiting)
        expired = live[live.index("case .expired:"):live.index("case .login:")]
        self.assertIn("return .failed(nil)", expired)

    def test_the_coordinator_never_reissues_without_an_expiry(self):
        # The reason for the retry: after `.expired` without an expiry a tick returns before it could issue.
        core = (ROOT / "Core/VerificationCodePresentation.swift").read_text(encoding="utf-8")
        tick = core[core.index("public func tick() async {"):core.index("private func tickTicket(")]
        self.assertIn("guard let expiry else { return }", tick)
        self.assertIn("if target.kind == .cityVoucher { await issue() }", tick)


if __name__ == "__main__":
    unittest.main()
