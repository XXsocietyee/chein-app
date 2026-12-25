import unittest
from pathlib import Path

L06 = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L06Messages"


class WholePillOpensTheKeyboard(unittest.TestCase):
    """QA-509: only the 20 pt line of text took a tap, not the 44 pt pill around it."""

    def test_the_tap_lies_behind_the_field(self):
        source = (L06 / "Components.swift").read_text(encoding="utf-8")
        body = source.split("func l06FieldTap(")[1].split("\n}\n")[0]
        self.assertLess(body.index("background {"), body.index(".onTapGesture { focused.wrappedValue = true }"))
        self.assertIn(".contentShape(Rectangle())", body)

    def test_every_message_and_reply_bar_uses_it(self):
        for name, focus in {"ChatView": "fieldFocused", "PostViews": "writing", "People": "searching",
                            "U3SendToChatSheet": "noteFocused"}.items():
            source = (L06 / f"{name}.swift").read_text(encoding="utf-8")
            self.assertIn(f".l06FieldTap(${focus})", source, name)
            self.assertIn(f".focused(${focus})", source, name)


if __name__ == "__main__":
    unittest.main()
