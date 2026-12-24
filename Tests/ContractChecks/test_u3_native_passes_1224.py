"""ui-3 native passes (batch 28): passes, points, invoices, withdrawals.

Rows of handoff/review-1222/native-behaviour-ui3b-1224.md. One test per repaired row;
each fails when that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


L12 = "CheinUI/Sources/L12Passes/"
L14 = "CheinUI/Sources/L14Wallet/"


class Row02WithdrawSupportIsOneSheet(unittest.TestCase):
    """2: 提现详情 › 对提现有疑问 closes the detail before 联系客服 opens (no sheet on a sheet)."""

    def test_question_button_replaces_the_detail(self):
        sheets = read(L14 + "L14Sheets.swift")
        withdrawal = between(sheets, "private func withdrawal(", "private func supportRow(")
        self.assertIn("session.replaceSheets(with: .support)", withdrawal)
        self.assertNotIn("session.present(.support)", withdrawal)

    def test_replace_closes_before_presenting(self):
        model = read(L14 + "L14Model.swift")
        body = between(model, "func replaceSheets(with next: L14Sheet) {", "func closeSheet(")
        self.assertLess(body.index("dismissSheets()"), body.index("self.present(next)"))
        self.assertIn("self.sheet == nil, self.sheetBehind.isEmpty", body)
        self.assertNotIn("sheetBehind.append", body)


if __name__ == "__main__":
    unittest.main()
