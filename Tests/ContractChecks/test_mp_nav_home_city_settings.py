"""mp-nav r3 (19): MP `offerLocationSettings` / `showHomeCityLocationError` (pages/index/index.js:120-125, 1402,
1459-1481). Tapping the 首页 city to locate used to do nothing on a denied permission or a failed fix; it now asks
去设置 once (iOS Settings, silent re-locate on return when granted) and otherwise shows the MP toasts. Source guards only."""
from pathlib import Path
import json
import unittest
R = Path(__file__).resolve().parents[2]
KEYS = ('homeCity.settings.title', 'homeCity.settings.message', 'homeCity.settings.open',
        'homeCity.settings.later', 'homeCity.locate.device', 'homeCity.locate.empty')


class HomeCitySettingsTests(unittest.TestCase):
    def test_prompt_opens_settings_and_relocates_when_granted(self):
        s = (R / 'App/HomeCityLocationConsentHost.swift').read_text()
        self.assertIn('struct HomeCityLocationSettingsPrompt: ViewModifier', s)
        self.assertIn('UIApplication.openSettingsURLString', s)
        self.assertIn('if Self.locationGranted(CLLocationManager().authorizationStatus) { onGranted() }', s)

    def test_relocate_reports_denied_once_then_toasts(self):
        s = (R / 'App/SessionHomeFeedView.swift').read_text()
        self.assertIn('.modifier(HomeCityLocationSettingsPrompt(isPresented: $showsHomeCitySettings', s)
        body = s.split('private func relocateHomeCity()', 1)[1].split('private func locateHomeCityAfterSettings', 1)[0]
        self.assertIn('== .locationDenied', body)
        self.assertIn('!homeCitySettingsOffered', body)
        self.assertIn('"homeCity.locate.device"', body)
        self.assertIn('"homeCity.locate.empty"', body)
        self.assertNotIn('guard let fix = try? await capture() else { return }', body)

    def test_strings_have_en_and_zh(self):
        strings = json.loads((R / 'Resources/Localizable.xcstrings').read_text())['strings']
        for key in KEYS:
            loc = strings[key]['localizations']
            self.assertTrue(loc['en']['stringUnit']['value'], key)
            self.assertTrue(loc['zh-Hans']['stringUnit']['value'], key)


if __name__ == '__main__':
    unittest.main()
