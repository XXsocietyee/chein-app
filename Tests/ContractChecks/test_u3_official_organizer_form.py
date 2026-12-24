"""ui-3 (batch-25 pictures, 12-24): official-organizer pause form as the HTML draws it.

zzz-r2-1219f.js :1023 `.r2ta-ta.sm`: the 补充说明 note is a filled rounded field inside the card (6 % ink, radius 12,
min 44, 200 characters). :1093 `.r2ta-chips{gap:8px}`: chip faces stand 8 pt apart between lines too.
"""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
OPS = ROOT / 'CheinUI/Sources/L11Checkout/L11OfficialOps.swift'


class OfficialOrganizerFormTests(unittest.TestCase):
    def setUp(self):
        self.src = OPS.read_text(encoding='utf-8')

    def test_note_is_filled(self):
        note = self.src.split('private struct L11OpsNote: View {', 1)[1]
        self.assertIn('.background(CheinPaper.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))', note)
        # Moved for look-events 1224 #6: two rows (rows=2 textarea), 64 pt; test_l11_look_events_1224.py pins it.
        self.assertIn('minHeight: L11OpsNote.minHeight', note)
        self.assertIn('var limit = 200', note)
        self.assertIn('L11OpsNote(placeholder: CheinCopy(zh: "补充说明", en: "Add a note").text(lang)', self.src)
        self.assertNotIn('没有合适选项时必填', self.src)

    def test_chip_rows_use_the_html_gap(self):
        self.assertIn('static let chipRowSpacing: CGFloat = 8 - 2 * 5', self.src)
        self.assertIn('L11OpsWrap(rowSpacing: L11OpsWrap.chipRowSpacing) {', self.src)
        self.assertEqual(self.src.count('y += line + (rowSpacing ?? spacing)'), 2)


if __name__ == '__main__':
    unittest.main()
