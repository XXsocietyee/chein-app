"""r17-L18 self-check: the native R2 game shell must draw a keepGoing reply neutral (no red ✗, no error haptic),
same as the legacy form and the mini program ◐. Source contract only, not a Swift build."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class KeepGoingNativeShell(unittest.TestCase):
    def read(self, path):
        return (ROOT / path).read_text()

    def test_host_passes_keep_going_to_the_shell(self):
        host = self.read('App/NativeR2/Games/NativeGameScreenHost.swift')
        self.assertIn('wrongReplyKeepGoing: nativeWrongReply != nil && PlayKitWrongReply.isKeepGoing(segment: raw)', host)

    def test_shell_draws_keep_going_neutral_without_error_haptic(self):
        shell = self.read('App/NativeR2/Games/NativeGameShell.swift')
        section = shell.split('private var wrongReplySection: some View {', 1)[1].split('private var submitBar', 1)[0]
        keep, miss = section.split('} else if let wrongReply {', 1)
        self.assertIn('if let wrongReply, wrongReplyKeepGoing {', keep)
        self.assertIn('circle.lefthalf.filled', keep)
        self.assertIn('playkit.qa.keepGoing', keep)
        self.assertNotIn('.red', keep)
        self.assertNotIn('xmark', keep)
        self.assertIn('xmark.circle', miss)
        # the error haptic / announcement only sees a real miss
        self.assertEqual(shell.count('NativeGameFeedback(wrongReply: wrongReplyKeepGoing ? nil : wrongReply'), 2)
        self.assertNotIn('NativeGameFeedback(wrongReply: wrongReply,', shell)

    def test_legacy_form_and_catalog_key(self):
        self.assertIn('PlayKitWrongReply.isKeepGoing(segment: raw)', self.read('App/PlayKitQuestionForms.swift'))
        self.assertIn('"playkit.qa.keepGoing"', self.read('Resources/Localizable.xcstrings'))


if __name__ == '__main__':
    unittest.main()
