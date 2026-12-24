"""UI-3 discover standard (12-23): notify-settings in live shows only what works. Source guards."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = 'CheinUI/Sources/L02Discover/SavedNotify.swift'


def settings():
    return (ROOT / PAGE).read_text(encoding='utf-8').split('struct L02NotifySettings: View {', 1)[1]


class NotifySettingsLiveTests(unittest.TestCase):
    def test_reminder_groups_only_with_samples(self):
        body = settings()
        self.assertIn('if !isLive {\n                        ForEach(Array(L02NotifyGroups.rows.enumerated())', body)

    def test_quiet_hours_only_with_samples(self):
        body = settings()
        self.assertIn('if !isLive {\n                L02SNValueCell(\n                    title: CheinCopy(zh: "勿扰时段"', body)

    def test_push_permission_stays_real(self):
        body = settings()
        self.assertIn('if key == "push", let data = L02SocialLive.data {', body)
        self.assertIn('_ = await data.requestPush()', body)
        self.assertIn('ActivityAuthorizationInfo().areActivitiesEnabled', body)


if __name__ == '__main__':
    unittest.main()
