"""Sign-out, an expired login and another account all drop the previous account's widget values and Lock Screen cards."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class WidgetSignOutClearTests(unittest.TestCase):
    def test_every_account_assignment_reports_the_owner(self):
        session = read('App/AppSession.swift')
        self.assertIn('var account: Account? { willSet { noteAccountPersistence(newValue);', session)
        note = read('App/AppSession+DiscoveryReading.swift').split('func noteAccountPersistence', 1)[1].split('func noteWidgetOwner', 1)[0]
        # Before the guard: a sign-out must not depend on a remembered id or a configured storage scope.
        self.assertLess(note.index('noteWidgetOwner(nextID)'), note.index('guard let transition'))

    def test_a_restore_that_ends_signed_out_reports_the_guest(self):
        session = read('App/AppSession.swift')
        restore = session.split('func bootstrap() async', 1)[1].split('func cancelSessionRestorationRetry', 1)[0]
        # Signed out before, no saved login, and an expired login in both restore paths.
        self.assertEqual(restore.count('noteWidgetOwner(nil)'), 4)

    def test_the_owner_change_clears_widgets_and_cards(self):
        publisher = read('App/QuestWidgetBoardPublisher.swift').split('static func ownerChanged', 1)[1].split('// MARK:', 1)[0]
        for call in ('QuestWidgetStore.clearAccountValues()', 'QuestLiveActivityCenter.shared.accountChanged()',
                     'QuestPlanActivityCenter.shared.accountChanged()', 'CityIslandModel.shared.accountChanged()'):
            self.assertIn(call, publisher)
        island = read('App/CityIslandModel.swift').split('func accountChanged()', 1)[1].split('\n    }\n', 1)[0]
        for call in ('alert = nil', 'endRoute()', 'endGuide()', 'refresh()'):
            self.assertIn(call, island)

    def test_every_stored_section_is_cleared(self):
        board = read('Core/QuestWidgetBoard.swift')
        source = board + read('Core/QuestLiveActivityContent.swift')
        keys = set(re.findall(r'static let (\w+) = "questWidget\.', source)) - {'key'}  # QuestWidgetOwner.key is not in the App Group
        self.assertGreaterEqual(len(keys), 6)
        cleared = board.split('static var accountSections', 1)[1].split('/// Returns and clears the parked page path', 1)[0]
        for key in keys:
            self.assertRegex(cleared, r'\b' + key + r'\b')


if __name__ == '__main__':
    unittest.main()
