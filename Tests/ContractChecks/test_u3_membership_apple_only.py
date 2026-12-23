"""ui-3 standard (12-23, column E): market-membership on iOS is the Apple pass only.

Both ways in show only while the Apple pass is on sale. When the Apple part is gone by the time the page reads,
the page shows the failed state with 重试. It never falls to the platform read, whose priced plans and
通行证暂未开放 page iOS 1.0 must not show (App Store 3.1.1).
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
LIVE = ROOT / 'App/CheinDataL12PassesLive.swift'


class MembershipAppleOnlyTests(unittest.TestCase):
    def test_membership_has_no_platform_fallback(self):
        src = LIVE.read_text(encoding='utf-8')
        body = src.split('func membership() async -> CheinLoad<L12LiveMembership> {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('ApplePassRuntime.shared(for: session).membership()', body)
        for banned in ('makePlatformPassReader', 'overview(', 'saleablePlans', 'blocked("not-open")', 'planPriceText'):
            self.assertNotIn(banned, body)
        self.assertTrue(body.rstrip().endswith('return .failed(message: "")'))


if __name__ == '__main__':
    unittest.main()
