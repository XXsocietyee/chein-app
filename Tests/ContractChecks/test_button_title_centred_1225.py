"""CheinButton: a title that needs two lines at the large text sizes stood at the left of the capsule."""
import unittest
from pathlib import Path

KIT = Path(__file__).resolve().parents[2] / "CheinUI/Sources/CheinDesign/CheinComponents.swift"


class ButtonTitleTests(unittest.TestCase):
    def test_both_titles_are_centred(self):
        button = KIT.read_text(encoding="utf-8").split("public struct CheinButton: View")[1].split("CheinButtonPressStyle(kind: kind))\n    }\n}")[0]
        self.assertEqual(button.count("Text(title)"), button.count(".multilineTextAlignment(.center)"))


if __name__ == "__main__":
    unittest.main()
