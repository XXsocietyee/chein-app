"""ui-3 (12-24): 参与人 is "Participant" in English everywhere; the Chinese stays.

Delete wording as the HTML (zzz-r2-1219f.js :491 Delete participant, :515 Delete this participant?); participant-pick
is titled "Participant info".
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
DIRS = [ROOT / 'CheinUI/Sources/L11Checkout', ROOT / 'CheinUI/Sources/L12Passes']


class ParticipantWordingTests(unittest.TestCase):
    def test_no_attendee_in_english_copy(self):
        for folder in DIRS:
            for path in folder.glob('*.swift'):
                src = path.read_text(encoding='utf-8')
                self.assertNotIn('ttendee"', src, path.name)
                self.assertNotIn('ttendees for', src, path.name)
                self.assertNotIn('Attendee selection', src, path.name)

    def test_participant_texts(self):
        chrome = (DIRS[0] / 'Chrome.swift').read_text(encoding='utf-8')
        self.assertIn('case "participant-pick": CheinCopy(zh: "参与人信息", en: "Participant info")', chrome)
        self.assertIn('t("删除这位参与人？", "Delete this participant?")', chrome)
        self.assertIn('t("删除参与人", "Delete participant")', (DIRS[0] / 'ParticipantPickView.swift').read_text(encoding='utf-8'))
        self.assertIn('static let attendee = CheinCopy(zh: "参与人", en: "Participant")',
                      (DIRS[1] / 'Copy.swift').read_text(encoding='utf-8'))


if __name__ == '__main__':
    unittest.main()
