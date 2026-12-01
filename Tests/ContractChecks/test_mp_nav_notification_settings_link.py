"""mp-nav r3 (28): iOS Settings › Notifications › "Chein Notification Settings" opens the in-app 设置 page."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class NotificationSettingsLinkTests(unittest.TestCase):
    def test_every_authorization_request_offers_the_in_app_settings_link(self):
        for path in ['App/NativeNotificationPermissionAdapter.swift', 'App/CityKit/CityNotifications.swift',
                     'App/IMInviteReminderController.swift', 'App/AppleLocalReminderProvider.swift']:
            source = read(path)
            self.assertIn('requestAuthorization(options:', source, path)
            self.assertIn('.providesAppNotificationSettings]', source, path)

    def test_delegate_opens_the_settings_page_through_the_tap_router(self):
        source = read('App/MPParityDeepLinkEntry.swift')
        self.assertIn('notificationSettingsPage = "pages/shezhi/shezhi"', source)
        self.assertIn('openSettingsFor notification: UNNotification?)', source)
        self.assertIn('MPNotificationTapRouter.shared.open(pagePath: MPNotificationTapRouter.notificationSettingsPage)', source)

    def test_settings_page_is_a_reviewed_landing(self):
        self.assertIn('pages["pages/shezhi/shezhi"] = Rule(', read('Core/MiniProgramPageLink.swift'))
        self.assertIn('case "pages/shezhi/shezhi":', read('App/MPReviewedPageScreen.swift'))


if __name__ == '__main__':
    unittest.main()
