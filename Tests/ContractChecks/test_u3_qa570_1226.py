"""QA-570: 发给朋友 at the largest text, one English name for it, no Chinese event type on the English page."""
import unittest
from pathlib import Path

UI = Path(__file__).resolve().parents[2] / "CheinUI/Sources"
SHEET = (UI / "L06Messages/U3SendToChatSheet.swift").read_text(encoding="utf-8")


class PickerAtLargestText(unittest.TestCase):
    def test_only_the_button_stays_fixed(self):
        footer = SHEET[SHEET.index("private var footer: some View"):SHEET.index("private var note: some View")]
        self.assertIn("if !typeSize.isAccessibilitySize {\n                status\n                note\n            }", footer)
        self.assertIn("CheinCapsuleButton(sendTitle", footer)
        content = SHEET[SHEET.index("private var content: some View"):SHEET.index("private var shareText")]
        self.assertIn("if model.peopleShown, typeSize.isAccessibilitySize {", content)

    def test_low_card_and_full_rows(self):
        self.assertIn("U3SendToChatCard(item: model.item, minHeight: 0)", SHEET)
        self.assertIn("typeSize.isAccessibilitySize ? 1 : 4", SHEET)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 2)", SHEET)


class EnglishWords(unittest.TestCase):
    def test_button_and_page_say_the_same(self):
        self.assertIn('en: "Send to friends")', SHEET)
        self.assertIn('en: "Send to friends")', (UI / "CheinRoute/CheinSendToChat.swift").read_text(encoding="utf-8"))

    def test_event_type_goes_through_the_language(self):
        live = (UI / "L11Checkout/L11LiveDetail.swift").read_text(encoding="utf-8")
        for name in ("activity", "event"):
            self.assertIn("L11LiveCategory.text(%s.category, lang)" % name, live)


if __name__ == "__main__":
    unittest.main()
