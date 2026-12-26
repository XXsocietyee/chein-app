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
        # UI-3 (12-22): the old form parked `pages/shezhi/shezhi` on a router with no session, so the link opened
        # nothing. It now opens the new notification settings page through the shortcuts inbox.
        source = read('App/MPParityDeepLinkEntry.swift')
        self.assertIn('static let notificationSettings = "notify-settings"', source)
        self.assertIn('notificationSettingsPage = NotificationTapPage.notificationSettings', source)
        self.assertIn('openSettingsFor notification: UNNotification?)', source)
        self.assertIn('MPNotificationTapRouter.shared.deliver(QuestOutsidePage(request: CheinOpenRequest(page: MPNotificationTapRouter.notificationSettingsPage)', source)
        self.assertIn('notify-settings', read('CheinUI/Sources/L02Discover/pages.txt').split())

    def test_settings_page_is_a_reviewed_landing(self):
        self.assertIn('pages["pages/shezhi/shezhi"] = Rule(', read('Core/MiniProgramPageLink.swift'))
        self.assertIn('case "pages/shezhi/shezhi":', read('App/MPReviewedPageScreen.swift'))


if __name__ == '__main__':
    unittest.main()
