"""mp-nav r3 (26): a tapped push whose page no rule routes follows the MP `onPageNotFound` (retired collection detail
→ its topic, else home) instead of leaving the player on the open screen. Source guards only (no Swift compiler here)."""
from pathlib import Path
import unittest
R = Path(__file__).resolve().parents[2]


class PushPageNotFoundTests(unittest.TestCase):
    def test_core_fallback_reuses_the_universal_link_rule(self):
        s = (R / 'Core/NativeEntryRouting.swift').read_text()
        self.assertIn('public static func pageNotFoundIntent(page: String) -> NativeEntryIntent?', s)
        self.assertIn('AppUniversalLinkRouter.retiredCatalogTopicID(', s)
        self.assertIn('URLComponents(string: trimmed)?.scheme == nil', s)
        self.assertIn('c.host == nil', s)

    def test_tap_router_falls_back_unless_a_city_place_opened(self):
        s = (R / 'App/MPParityDeepLinkEntry.swift').read_text()
        self.assertIn('PushTapRouter.pageNotFoundIntent(page: page)', s)
        self.assertIn('route(payload, fallsBackHome: !placed)', s)
        self.assertIn('route(payload, fallsBackHome: territoryId.isEmpty)', s)


if __name__ == '__main__':
    unittest.main()
