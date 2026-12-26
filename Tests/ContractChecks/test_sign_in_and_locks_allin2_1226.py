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
        self.assertIn('model.codeChanged()', code)
        change = between(read('App/AuthChannelModel.swift'), 'func codeChanged() {', '\n    }\n')
        self.assertIn('coordinator.clearIssue()', change)
        self.assertNotIn('resetPhoneFeedback', change)


class ProfileLocks(unittest.TestCase):
    def test_a_save_without_an_answer_is_settled_only_after_its_request_ended(self):
        source = read('Core/ProfileEditCoordinator.swift')
        self.assertIn('unresolved.ended, unresolved.payload.matches(value)', between(source, 'private func acknowledgeShown(', '\n    }\n'))
        release = between(source, 'private func releaseUnsaved(', '\n    }\n')
        self.assertIn('unresolved.ended', release)
        # The read right after the save may be too early to say "not saved": only `load` may.
        self.assertEqual(source.count('releaseUnsaved('), 2)
        self.assertIn('releaseUnsaved(value', between(source, 'public func load(resendsUploads: Bool)', '\n    }\n'))


if __name__ == '__main__':
    unittest.main()
