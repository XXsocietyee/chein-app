"""The consent screens, permission string, settings and review notes state the same location facts. Source text only."""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ZH_USES = '首页城市、附近内容、到点打卡、现场玩法和漫游记录'
EN_USES = 'home city, nearby results, check-ins, on-site play and roam records'
ZH_SHARE = '只有你开启共享，其他玩家才能看到'
EN_SHARE = 'only if you turn on sharing'
FULL = ('App/UsageConsentGateView.swift', 'CheinUI/Sources/L01Frame/L01LoginForms.swift',
        'CheinUI/Sources/L15Account/PrivacyScreen.swift', 'CheinUI/Sources/L15Account/SettingsScreen.swift',
        'Resources/MemberProfile.xcstrings')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class LocationPurposeText(unittest.TestCase):
    def test_consent_and_settings_name_every_use_and_the_sharing_rule(self):
        for path in FULL:
            text = read(path)
            self.assertIn(ZH_USES, text, path)
            self.assertIn(EN_USES, text.replace('Home city', 'home city'), path)
            self.assertIn(ZH_SHARE, text, path)
            self.assertIn(EN_SHARE, text, path)
        home = read('CheinUI/Sources/L01Frame/L01HomeA1.swift')
        self.assertIn('位置用于城市、附近、打卡、玩法和漫游', home)
        self.assertIn('Location is for your city, nearby, check-ins, play and roams', home)

    def test_old_exclusive_claims_are_gone(self):
        for path in FULL + ('CheinUI/Sources/L01Frame/L01HomeA1.swift',):
            text = read(path)
            for claim in ('位置仅用于', '位置只用于', '定位只在你漫游', '不在后台持续采集', '只在游戏中使用',
                          'Location is only', 'Location is used only', 'never collected in the background', 'Only used in play'):
                self.assertNotIn(claim, text, (path, claim))

    def test_permission_string_and_review_notes_cover_nearby_and_both_kinds_of_sharing(self):
        entry = json.loads(read('Resources/InfoPlist.xcstrings'))['strings']['NSLocationWhenInUseUsageDescription']['localizations']
        en, zh = (entry[key]['stringUnit']['value'] for key in ('en', 'zh-Hans'))
        for part in ('home city', 'nearby places, teams and events', 'check-ins', 'roam route', 'only if you turn on sharing',
                     'nearby players', 'teams in the same session'):
            self.assertIn(part, en)
        for part in ('首页城市', '附近的地点、队伍和活动', '到点打卡', '漫游足迹', '只有你开启共享', '附近玩家', '同场队伍'):
            self.assertIn(part, zh)
        notes = read('docs/release/app-review-notes.md')
        self.assertNotIn("does not share a player's location", notes)
        for part in ('city orienteering run', 'only after that player turns on sharing', 'teams in the same session'):
            self.assertIn(part, notes)

    def test_refusal_is_stored_and_read_at_launch(self):
        gate = read('App/UsageConsentGateView.swift')
        self.assertIn('refused: policy.refused', gate)
        self.assertNotIn('declinedThisLaunch', gate)
        decline = read('Core/UsageConsentPolicy.swift').split('public func decline()', 1)[1].split('\n    }', 1)[0]
        self.assertIn('storeCurrentVersions(Self.refusalKey)', decline)

    def test_diagnostics_and_analytics_wait_for_the_agreement(self):
        flush = read('App/MetricKitReporter.swift').split('private func flush()', 1)[1].split('\n    }', 1)[0]
        self.assertIn('UsageConsentEnvironment.policy.granted', flush)
        client = read('App/PlayerParityBViews.swift').split('var analyticsEventClient: AnalyticsEventClient? {\n        // ', 1)[1]
        self.assertEqual(len(re.findall(r'guard UsageConsentEnvironment\.policy\.granted', client.split('\n    }\n', 1)[0])), 2)


if __name__ == '__main__':
    unittest.main()
