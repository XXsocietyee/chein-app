"""UI-3 (12-24, batch 28): native behaviour of discover, search and saved (audit A,
handoff/review-1222/native-behaviour-ui3a-1224.md). Source guards: there is no Swift compiler here."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L02 = ROOT / 'CheinUI/Sources/L02Discover'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def block(source, start, end='\nstruct '):
    assert start in source, start
    return source.split(start, 1)[1].split(end, 1)[0]


class FilterChoicesArePushed(unittest.TestCase):
    """5: 选择日期 and 全部品类 are pages in the 筛选 sheet's own stack, not a sheet on the sheet."""

    def test_filter_sheet_pushes_its_choices(self):
        sheet = block(strip_comments(read(L02 / 'Search.swift')), 'struct L02FilterSheet: View {')
        self.assertIn('CheinSheetRoot {', sheet)
        self.assertIn('.navigationDestination(item: $page)', sheet)
        self.assertNotIn('L02SRSheet(', sheet)
        self.assertNotIn('L02Cover(', sheet)
        self.assertNotIn('.overlay {', sheet)
        # Back takes the wheels' date over; a category pick pops back.
        self.assertIn('.onDisappear { commitDate(key) }', sheet)
        self.assertIn('page = nil', sheet)


class GuardOnlyWhenChanged(unittest.TestCase):
    """4: a swipe down asks before it loses a changed filter or a typed code, and only then."""

    def test_filter_sheet_passes_its_draft(self):
        sheet = block(strip_comments(read(L02 / 'Search.swift')), 'struct L02FilterSheet: View {')
        self.assertIn('CheinSheetHost(kind: .tall, isDirty: changed, onClose: onClose)', sheet)
        self.assertIn('get: { draft != session.filter }', sheet)

    def test_code_sheet_passes_the_typed_code(self):
        scan = strip_comments(read(L02 / 'Scan.swift'))
        self.assertIn('L02SCSheet(isDirty: codeTyped, onClose: { askCode = false })', scan)
        self.assertIn("get: { !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }", scan)
        host = block(scan, 'fileprivate struct L02SCSheet<Content: View>: View {')
        self.assertIn('CheinSheetHost(isDirty: isDirty, onClose: onClose)', host)


if __name__ == '__main__':
    unittest.main()
