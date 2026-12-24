"""market-membership on iOS (ui-3 standard 12-23, review 12-24).

Both ways in show only while the Apple pass is on sale. Without the Apple part, the platform read is used for one case
only: an owned, active pass shows the active page with its dates, no plans and `purchasesEnabled: false`. Anything else
is the failed state; never priced plans and never 通行证暂未开放 (App Store 3.1.1).
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / 'App/CheinDataL12PassesLive.swift'


class MembershipAppleOnlyTests(unittest.TestCase):
    def test_membership_reads_only_an_owned_pass_outside_apple(self):
        src = LIVE.read_text(encoding='utf-8')
        body = src.split('func membership() async -> CheinLoad<L12LiveMembership> {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('ApplePassRuntime.shared(for: session).membership()', body)
        self.assertIn('return Self.ownedOnly(overview)', body)
        for banned in ('saleablePlans', 'blocked("not-open")', 'planPriceText', 'MPCommerceGate'):
            self.assertNotIn(banned, body)
        owned = src.split('static func ownedOnly(_ overview: PlatformPassOverview) -> CheinLoad<L12LiveMembership> {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('guard holding.active else { return .failed(message: "") }', owned)
        self.assertIn('plans: [], purchasesEnabled: false', owned)
        self.assertNotIn('not-open', owned)


if __name__ == '__main__':
    unittest.main()
