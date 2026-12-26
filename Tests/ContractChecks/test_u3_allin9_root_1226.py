"""allin9 root (12-26): wiring lost when the old app root was retired (2e431d2a3, b5040145e).

One class per repaired point. Each test reads the Swift source the way the other contract checks do.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def code_only(text):
    """Swift source without line comments, so a comment never satisfies a wiring check."""
    return re.sub(r'//[^\n]*', '', text)


def body_of(text, start):
    """The braced block that opens at the first `{` after `start`."""
    begin = text.index(start)
    open_at = text.index('{', begin)
    depth = 0
    for index in range(open_at, len(text)):
        char = text[index]
        if char == '{':
            depth += 1
        elif char == '}':
            depth -= 1
            if depth == 0:
                return text[open_at:index + 1]
    raise AssertionError('unbalanced block after ' + start)


class SignOutNotificationClear(unittest.TestCase):
    """(2) Sign-out and account switch remove the delivered notifications and the badge of the account before."""

    def test_forget_member_runs_the_clear(self):
        session = code_only(read('App/AppSession.swift'))
        forget = body_of(session, 'private func forgetMember()')
        self.assertIn('deliveredNotificationsClear', forget)
        self.assertIn('await clear()', forget)

    def test_forget_member_is_called_only_by_sign_out_and_a_changed_member(self):
        session = code_only(read('App/AppSession.swift'))
        callers = [m.start() for m in re.finditer(r'\bforgetMember\(\)', session)]
        # the definition, logout(), and the changed member in commitNewSession: never bootstrap (cold start)
        self.assertEqual(len(callers), 3)
        self.assertIn('forgetMember()', body_of(session, 'func logout() async'))
        commit = body_of(session, 'func commitNewSession(')
        self.assertRegex(commit, r"old != result\.account\.id \{[^\n]*forgetMember\(\) \}")
        self.assertNotIn('forgetMember', body_of(session, 'func bootstrap() async'))

    def test_only_the_production_root_installs_the_system_clear(self):
        app = code_only(read('App/QuestifyApp.swift'))
        self.assertIn('import L02Discover', app)
        container = body_of(app, 'init(composition: AppCompositionRoot? = nil')
        self.assertIn('if composition == nil { session?.deliveredNotificationsClear = { await U3PushLocalClear.run() } }',
                      container)

    def test_the_local_clear_still_empties_delivered_and_badge(self):
        push = code_only(read('CheinUI/Sources/L02Discover/U3PushNotifications.swift'))
        run = body_of(push, 'public static func run() async')
        self.assertIn('removeAllDeliveredNotifications()', run)
        self.assertIn('setBadgeCount(0)', run)

    def test_unit_tests_cover_cold_start_sign_out_and_switch(self):
        tests = read('Tests/AppUnitTests/SignOutConfirmationIdentityTests.swift')
        for name in ('testColdStartRestoreDoesNotClearNotifications',
                     'testSignOutClearsDeliveredNotificationsOnce',
                     'testAccountSwitchAfterExpiryClearsButSameMemberKeeps'):
            self.assertIn('func ' + name + '()', tests)


if __name__ == '__main__':
    unittest.main()
