"""allin-01 (12-26): sign-in, account switch and links on live data, the parts no Swift unit test can reach."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class SessionAndLinks(unittest.TestCase):
    def test_the_next_person_is_compared_with_the_last_member_not_only_the_current_one(self):
        source = read('App/AppSession.swift')
        commit = between(source, 'func commitNewSession(', 'return true')
        self.assertIn('account?.id ?? lastMemberID, old != result.account.id { forgetMember() }', commit)
        self.assertLess(commit.index('forgetMember()'), commit.index('commitAuthenticatedSession('))
        self.assertIn('lastMemberID = account.id', between(source, 'private func commitAuthenticatedSession(', '\n    }\n'))
        self.assertIn('lastMemberID = nil', between(source, 'private func forgetMember()', '\n    }\n'))
        # An expiry keeps the copies for the same person, so it must keep the id as well.
        self.assertNotIn('lastMemberID', between(source, 'func expireIfMatching(', '\n    }\n'))

    def test_no_participant_list_is_kept_on_the_phone(self):
        """QA-535: only the server list. The old key is removed at launch and never read or written."""
        account = read('App/AccountView.swift')
        self.assertNotIn('CYParticipant', account)
        self.assertIn('ProfileParticipantsView(', between(account, 'memberQuickAccessLinks', 'account.participantAddresses'))
        self.assertIn('removeObject(forKey: DeletedAccountLocalData.sharedParticipantsKey)',
                      between(read('App/QuestifyApp.swift'), 'init() {', 'var body: some Scene'))
        holders = [path.name for folder in ('App', 'Core', 'CheinUI/Sources') for path in (ROOT / folder).rglob('*.swift')
                   if 'cy.member.participants.v1' in path.read_text(encoding='utf-8')]
        self.assertEqual(holders, ['DeletedAccountLocalData.swift'])

    def test_every_page_opened_from_outside_closes_the_sheets_first(self):
        intake = between(read('App/NativeSessionLinkIntake.swift'), 'func body(content: Content)', 'private func takeDeepLink()')
        self.assertIn('.onChange(of: open?.id)', intake)
        self.assertIn('NativeSessionLinkSheets.clear()', intake)

    def test_the_update_cover_puts_the_keyboard_away_before_it_shows(self):
        show = between(read('CheinUI/Sources/L15Account/L15AppUpdateGate.swift'), 'func sync(shows:', 'else if let window')
        self.assertLess(show.index('endEditing(true)'), show.index('window.isHidden = false'))

    def test_the_code_step_checks_its_number_whenever_the_page_comes_back(self):
        login = read('CheinUI/Sources/L01Frame/L01Login.swift')
        self.assertIn('.task {\n            leaveCodeStepWithoutNumber()', login)
        self.assertIn('{ _, value in\n            leaveCodeStepWithoutNumber()', login)


if __name__ == '__main__':
    unittest.main()
