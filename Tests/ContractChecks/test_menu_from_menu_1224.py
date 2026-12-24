"""QA-386: a menu row that opens another menu (举报, then the reasons) really opens it."""
from pathlib import Path
import unittest

HOST = Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinDesign/CheinPopupHost.swift"


class MenuFromMenu(unittest.TestCase):
    def setUp(self):
        self.host = HOST.read_text(encoding="utf-8")

    def test_a_second_closed_does_not_clear_the_new_menu(self):
        setter = self.host.split("let binding = Binding(get: { presented }, set: { value in", 1)[1].split("\n        })", 1)[0]
        self.assertIn("guard value != presented else { return }", setter)
        self.assertLess(setter.index("guard value != presented"), setter.index("presented = value"))
        self.assertLess(setter.index("guard value != presented"), setter.index("onClose()"))

    def test_the_gate_is_busy_right_after_a_row(self):
        row = self.host.split("let wrapped = actions.map { item in", 1)[1].split("\n        }\n", 1)[0]
        self.assertLess(row.index("CheinSystemPopupGate.rowChosen()"), row.index("item.action()"))
        busy = self.host.split("public static var isBusy: Bool {", 1)[1].split("#if", 1)[0]
        self.assertIn("< afterRow { return true }", busy)


if __name__ == "__main__":
    unittest.main()
