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
        # UI-3 (12-22): the old `route(payload, fallsBackHome:)` only parked the intent (no session is installed since
        # 12-16). The table keeps the rule: a retired collection detail opens its topic, anything else 首页; a City
        # notice that named its place opens that place and the 漫游 tab, never 首页.
        self.assertIn('guard let parsed = NotificationTapPage.parsed(raw) else { return CheinOpenRequest(page: home) }', s)
        self.assertIn('return (text: trimmed, path: c.path, query: query)', s)
        self.assertIn('PushTapRouter.pageNotFoundIntent(page: parsed.text)', s)
        self.assertIn('return CheinOpenRequest(page: home)', s)
        self.assertIn('if let place = userInfo[CityNotifications.territoryKey] as? String, !place.isEmpty { return CheinOpenRequest(page: roam) }', s)
        self.assertIn('if !territoryId.isEmpty { CityDeepLinks.shared.openProperty(territoryId, shield: shield) }', s)


if __name__ == '__main__':
    unittest.main()
