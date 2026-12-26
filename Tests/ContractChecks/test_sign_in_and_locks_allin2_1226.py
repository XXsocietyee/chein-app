"""allin2-04 (12-26): the sign-in code step and account locks, the parts no Swift unit test can reach."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class SignInCodeStep(unittest.TestCase):
    login = read('CheinUI/Sources/L01Frame/L01Login.swift')
    host = read('App/LoginView.swift')

    def test_a_send_without_an_answer_opens_the_code_step(self):
        self.assertIn('unconfirmed: model.state.smsUnconfirmed,', self.host)
        self.assertIn('var expectsCode: Bool { sent || unconfirmed }', self.login)
        step = between(self.login, '.onChange(of: channel?.expectsCode, initial: true)', '\n        }\n')
        self.assertIn('codeStep = true', step)
        # The toast and the haptic say that the code was sent: only after the server's answer.
        self.assertIn('channel?.sent == true && session.currentID == "login" { codeSent() }', step)

    def test_an_unconfirmed_send_is_never_called_sent(self):
        header = between(self.login, 'private var headerSubtitle: String? {', 'if link != nil { return nil }')
        self.assertLess(header.index('unconfirmed == true { return number }'), header.index('已发送到'))

    def test_a_new_entry_removes_the_message_about_the_old_code(self):
        code = between(self.host, 'code: Binding(get: { model.code }', '}),')
        # The field may write the same text again by itself; that is no new entry.
        self.assertLess(code.index('guard value != model.code else { return }'), code.index('model.codeChanged()'))
        # The sign-in sheet's phone page is the other place that takes a code.
        self.assertIn('.onChange(of: model.code) { _, value in if !value.isEmpty { model.codeChanged() } }',
                      between(self.host, 'case .phone:', 'case .legal('))
        change = between(read('App/AuthChannelModel.swift'), 'func codeChanged() {', '\n    }\n')
        self.assertIn('coordinator.clearIssue()', change)
        self.assertNotIn('resetPhoneFeedback', change)


class PathControls(unittest.TestCase):
    """The controls of the form that `SignInPathTests` and `AccountPhoneLinkFlowTests` walk through in Core."""
    login = read('CheinUI/Sources/L01Frame/L01Login.swift')

    def test_the_code_step_goes_on_and_back(self):
        dock = between(self.login, 'private var dock: some View {', '} else {')
        self.assertIn('gate(.phone)', dock)
        self.assertIn('action: backToNumber)', dock)
        self.assertIn('CheinResendRow(', between(self.login, 'private var codeFields: some View {', 'private var dock'))
        back = between(self.login, 'private func backToNumber() {', '\n    }\n')
        self.assertIn('codeStep = false', back)
        # The code's message does not move under the number, and the next action shows its own.
        self.assertIn('leftCodeError = channel?.error', back)
        self.assertIn('!codeStep && error == leftCodeError ? nil : error', self.login)
        self.assertIn('leftCodeError = nil', between(self.login, 'private func run(_ action: L01LoginAction) {', 'switch action'))

    def test_the_number_step_goes_on_to_an_expected_code_without_a_second_text(self):
        ask = between(self.login, 'private func askSend() {', '\n    }\n')
        self.assertLess(ask.index('if channel?.expectsCode == true { codeStep = true }'), ask.index('confirmSend = true'))
        self.assertIn('return', between(ask, 'expectsCode == true { codeStep = true }', 'confirmSend = true'))
        self.assertIn('(cooldown > 0 && channel?.expectsCode != true)', self.login)

    def test_only_a_tap_sends_a_text(self):
        # The one call of the host's `send` is in `sendCode`, which only `run(.send)` reaches, from the card or 重新发送.
        self.assertEqual(self.login.count('channel.send()'), 1)
        self.assertEqual(self.login.count('sendCode()'), 2)
        self.assertEqual(self.login.count('gate(.send)'), 3)

    def test_the_link_form_goes_back_one_step_at_a_time(self):
        link = read('CheinUI/Sources/L01Frame/L01PhoneLink.swift')
        self.assertIn('if codeStep { backToNumber() } else { link.cancel() }', link)
        self.assertIn('unconfirmed: unconfirmed, error: error', link)


class ProfileLocks(unittest.TestCase):
    def test_a_save_without_an_answer_is_settled_only_after_its_request_ended(self):
        source = read('Core/ProfileEditCoordinator.swift')
        self.assertIn('unresolved.ended, unresolved.payload.matches(value)', between(source, 'private func acknowledgeShown(', '\n    }\n'))
        release = between(source, 'private func releaseUnsaved(', '\n    }\n')
        self.assertIn('unresolved.ended', release)
        # The read right after the save may be too early to say "not saved": only `load` may.
        self.assertEqual(source.count('releaseUnsaved('), 2)
        self.assertIn('releaseUnsaved(value', between(source, 'public func load(resendsUploads: Bool)', '\n    }\n'))


class PhoneLinkGate(unittest.TestCase):
    def test_the_gate_admits_only_the_exact_requests_of_a_signed_in_member(self):
        root = read('App/AppCompositionRoot.swift')
        head = '} else if AccountPhoneLinkContract.accepts(request, configuration: api, token: captured.token) {'
        self.assertEqual(root.count(head), 1)
        branch = between(root, head, '} else if ')
        password = between(root, '} else if PasswordSignInContract.acceptsMember(request, configuration: api, token: captured.token) {', '} else if ')

        def condition(text):
            return ' '.join(line.strip() for line in text.split('\n') if line.strip() and not line.strip().startswith('//'))
        self.assertEqual(condition(branch), condition(password), 'the same conditions as its neighbour')
        grant = between(read('Core/ChinaReviewedRouteCapability.swift'), 'accountPhoneLinkGrant: Set<String> = [', ']')
        self.assertEqual(grant, '"/api/account/phone/link", "/api/account/phone/link/confirm"')

    def test_the_server_flag_still_decides_whether_linking_is_offered(self):
        self.assertIn('platformTelemetryFlags().isOn(AccountPhoneLinkContract.featureFlagKey)', read('App/AppSession+PhoneLink.swift'))


if __name__ == '__main__':
    unittest.main()
