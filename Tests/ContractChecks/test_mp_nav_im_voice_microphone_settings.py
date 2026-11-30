"""mp-nav r3 row (33): 私信语音 with the microphone turned off keeps a way forward to Settings.

The MP chat has no voice recorder; the app's voice compose is app-only, so the iOS permission edge follows the MP
`wx.openSetting` pattern used elsewhere (去设置). Before, a denied microphone threw `IMVoiceFailure.unavailable` and
showed the generic "Couldn't record or play" line on every tap, with no route to the app's Settings page."""
import json
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
VIEW = (W / 'App/IMVoiceViews.swift').read_text()
DEVICE = (W / 'App/IMVoiceDevice.swift').read_text()
STRINGS = json.loads((W / 'Resources/Localizable.xcstrings').read_text())['strings']


class IMVoiceMicrophoneSettingsTests(unittest.TestCase):
    def test_device_reports_denied_permission(self):
        self.assertIn('static var microphoneDenied: Bool { AVAudioApplication.shared.recordPermission == .denied }', DEVICE)

    def test_failed_record_reads_permission_and_offers_settings(self):
        self.assertIn('self.microphoneDenied = IMVoiceDevice.microphoneDenied', VIEW)
        self.assertIn('if microphoneDenied { microphoneSettings } else if error {', VIEW)
        start = VIEW.index('@ViewBuilder private var microphoneSettings: some View {')
        body = VIEW[start:VIEW.index('/// k60-states row 190', start)]
        self.assertIn('CYPermissionPrimer.openSettings(using: openURL)', body)
        self.assertIn('"d7.notifyPermission.settings"', body)

    def test_back_from_settings_clears_the_note(self):
        self.assertIn('else { clearMicrophoneDeniedIfGranted() }', VIEW)

    def test_copy_in_both_languages(self):
        for key in ('d7.imVoice.micDenied', 'd7.notifyPermission.settings'):
            loc = STRINGS[key]['localizations']
            self.assertTrue(loc['en']['stringUnit']['value'])
            self.assertTrue(loc['zh-Hans']['stringUnit']['value'])


if __name__ == '__main__':
    unittest.main()
