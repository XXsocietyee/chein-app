"""QA-564: at the accessibility text sizes the kit's action list is a sheet over the whole width."""
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinDesign/CheinPresentation.swift"


class LargeTextActions(unittest.TestCase):
    def setUp(self):
        self.src = KIT.read_text(encoding="utf-8")
        self.part = self.src[self.src.index("private struct CheinLargeTextActions"):]
        self.part = self.part[:self.part.index("// MARK: - C")]

    def test_only_one_of_the_two_forms_opens(self):
        self.assertIn("get: { isPresented && !typeSize.isAccessibilitySize }", self.src)
        self.assertIn("onChange(of: isPresented && typeSize.isAccessibilitySize, initial: true)", self.part)

    def test_a_choice_runs_once_and_after_the_sheet_has_closed(self):
        self.assertIn("guard chosen == nil else { return }", self.part)
        self.assertNotIn("item.action()", self.part)
        finish = self.part[self.part.index("private func finish()"):]
        self.assertLess(finish.index("action?()"), finish.index("isPresented = false"))

    def test_title_message_and_cancel_stay(self):
        for piece in ("Text(title)", "Text(message)", "Text(cancel)", "cheinPresentation(.medium)"):
            self.assertIn(piece, self.part)


if __name__ == "__main__":
    unittest.main()
