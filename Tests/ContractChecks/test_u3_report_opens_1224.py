"""QA-386: 举报 in a menu of the messages pages opens the reasons only after that menu has left the screen."""
from pathlib import Path
import unittest

BASE = Path(__file__).resolve().parents[2] / 'CheinUI/Sources/L06Messages'


def body(name, start, end):
    return (BASE / name).read_text(encoding='utf-8').split(start, 1)[1].split(end, 1)[0]


class ReportOpens(unittest.TestCase):
    def waits_before(self, text, opening):
        self.assertLess(text.index('await CheinSystemPopupGate.closed()'), text.index(opening))
        self.assertNotIn('milliseconds(', text)

    def test_chat(self):
        self.waits_before(body('ChatLive.swift', 'func reportLive(', 'func hideLive('), 'reportReasons {')

    def test_post_comment_and_group(self):
        self.waits_before(body('Session.swift', 'func report(', 'func logRoom('), 'reportWhat = what')

    def test_profile(self):
        self.waits_before(body('PeopleViews.swift', 'func afterMenu(', 'var items: [L06PeopleAction]'), 'work()')


if __name__ == '__main__':
    unittest.main()
