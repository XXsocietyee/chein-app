"""ui-3 (12-22): the small Home Screen widgets fit every iPhone (138, 126, 123 or 116 pt inside the margins).

- 漫游打卡 small uses the flexible grid (`QuestStreakSmallGrid`), not the fixed 11 pt `QuestStreakGrid`,
  and leaves the walked line out at this size only;
- 漫游打卡 medium keeps the old fixed grid;
- 城市进度 small uses the flexible ring, 下一站 small and 消息与俱乐部 small fall back with `ViewThatFits`.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
BOARD = 'LiveActivityWidget/QuestBoardWidgets.swift'
NEXT_STOP = 'LiveActivityWidget/QuestNextStopWidget.swift'


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def struct_body(source, name):
    """The text of `struct <name>` up to the next top-level declaration."""
    match = re.search(r'^struct ' + re.escape(name) + r'\b.*?(?=^(?:struct|enum|extension|private struct|#Preview)\b|\Z)',
                      source, re.S | re.M)
    if not match:
        raise AssertionError(f'struct {name} not found')
    return match.group(0)


class SmallWidgetSizesTests(unittest.TestCase):
    def setUp(self):
        self.board = read(BOARD)
        self.next_stop = read(NEXT_STOP)

    def test_small_streak_uses_flexible_grid(self):
        small = struct_body(self.board, 'QuestStreakSmall')
        self.assertIn('QuestStreakSmallGrid(', small)
        self.assertNotIn('QuestStreakGrid(', small)
        self.assertIsNone(re.search(r'cell:\s*11\b', small), 'no fixed 11 pt cell in the small streak widget')
        self.assertIn('showsWalked: false', small)

    def test_small_grid_is_bounded(self):
        grid = struct_body(self.board, 'QuestStreakSmallGrid')
        self.assertRegex(grid, r'QuestStreakRowsLayout\(rows: weeks, columns: 7, gap: 3, maxCell: 10\)')
        self.assertIn('struct QuestStreakRowsLayout: Layout', self.board)

    def test_medium_streak_keeps_old_grid(self):
        medium = struct_body(self.board, 'QuestStreakMedium')
        self.assertIn('QuestStreakGrid(days: days, date: date, weeks: 12, cell: 12)', medium)
        self.assertNotIn('QuestStreakSmallGrid', medium)

    def test_walked_line_default_stays_on(self):
        headline = struct_body(self.board, 'QuestStreakHeadline')
        self.assertIn('var showsWalked = true', headline)
        self.assertIn('widget.streak.a11y', headline, 'VoiceOver still reads the walked days')

    def test_city_small_uses_flexible_ring(self):
        small = struct_body(self.board, 'QuestCitySmall')
        self.assertIn('QuestCityFlexRing(', small)
        self.assertNotIn('scaleEffect(1.3)', small)
        self.assertIn('maxWidth: 76, maxHeight: 76', struct_body(self.board, 'QuestCityFlexRing'))

    def test_next_stop_and_community_fall_back(self):
        small = struct_body(self.next_stop, 'QuestNextStopSmall')
        self.assertIn('ViewThatFits(in: .vertical)', small)
        self.assertNotIn('lineLimit(3)', small)
        self.assertIn('ViewThatFits(in: .vertical)', struct_body(self.board, 'QuestCommunityWidgetView'))


if __name__ == '__main__':
    unittest.main()
