"""ui-1 12-24 (FRAME-STACK-29): pages opened from a tab are system pushes; the orders sheet is a kit sheet."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def block(text, start, end='\n}\n'):
    return text.split(start, 1)[1].split(end, 1)[0]


class OrdersSheetTests(unittest.TestCase):
    def test_orders_open_as_a_kit_sheet_with_one_bar(self):
        sheet = block(read('CheinUI/Sources/CheinApp/CheinAppRoot.swift'), 'private struct CheinOrdersSheet')
        self.assertIn('CheinSheetRoot {', sheet)
        self.assertIn('.cheinSheetBar(CheinCopy(zh: "我的订单", en: "My orders").text(lang)) { dismiss() }', sheet)
        # No loose chevron over the list: the sheet's Close is the only way out.
        self.assertNotIn('CheinBackButton', sheet)


if __name__ == '__main__':
    unittest.main()
