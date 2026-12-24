"""Batch 27 small repairs, round 2 (PICTURES-27C). Source checks: Swift cannot be built here."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI' / 'Sources'


def read(path):
    return (ROOT / path).read_text()


class FailedPullWording(unittest.TestCase):
    """Point 7: a failed pull says 刷新失败，请重试 / Couldn't refresh. Try again in our lanes."""

    LANES = ['L01Frame', 'L03RoamLive', 'L04Passport', 'L05Journey', 'L15Account', 'L16Growth', 'L20Play']
    OLD = ['没能刷新', '刷新失败，请稍后重试', '刷新失败，仍显示上次的结果', 'Showing the last result']

    def test_no_old_form_in_our_lanes(self):
        for lane in self.LANES:
            for path in (SOURCES / lane).rglob('*.swift'):
                text = path.read_text()
                for old in self.OLD:
                    self.assertNotIn(old, text, f'{path.relative_to(ROOT)}: {old}')

    def test_user_profile_refresh_line(self):
        text = read('CheinUI/Sources/L15Account/UserProfileScreen.swift')
        self.assertIn('C("刷新失败，请重试", "Couldn\'t refresh. Try again")', text)


if __name__ == '__main__':
    unittest.main()
