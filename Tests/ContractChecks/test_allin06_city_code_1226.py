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

    def test_signing_in_from_the_page_makes_a_new_code_service(self):
        live = (ROOT / "App/CheinDataL04CityCodeLive.swift").read_text(encoding="utf-8")
        start = live[live.index("func start() async {"):live.index("func tick() async {")]
        self.assertLess(start.index("coordinator = make()"), start.index("await coordinator?.present()"))
        # The reason: the service is enabled only for the player it was made for.
        core = (ROOT / "Core/VerificationCodePresentation.swift").read_text(encoding="utf-8")
        self.assertIn("let captured, current() == captured", core)

    def test_the_coordinator_never_reissues_without_an_expiry(self):
        # The reason for the retry: after `.expired` without an expiry a tick returns before it could issue.
        core = (ROOT / "Core/VerificationCodePresentation.swift").read_text(encoding="utf-8")
        tick = core[core.index("public func tick() async {"):core.index("private func tickTicket(")]
        self.assertIn("guard let expiry else { return }", tick)
        self.assertIn("if target.kind == .cityVoucher { await issue() }", tick)


if __name__ == "__main__":
    unittest.main()
