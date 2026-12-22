"""The legal texts name the current operator, with nothing left to fill in. Not a Swift or Xcode run."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = [
    "Core/SettingsSourceLegalCatalog.swift",
    "CheinUI/Sources/L15Account/LegalCopy.swift",
    "CheinUI/Sources/L15Account/AboutScreen.swift",
]


class LegalOperatorNameTests(unittest.TestCase):
    def test_no_text_names_the_former_operator(self):
        for path in SOURCES:
            source = (ROOT / path).read_text(encoding="utf-8")
            for former in ["吾令", "锦业路", "Wuling", "Jinye"]:
                self.assertNotIn(former, source, path)

    def test_operator_name_and_address_are_filled_in(self):
        """Fails on purpose until the owner gives the registered name and address."""
        for path in SOURCES:
            source = (ROOT / path).read_text(encoding="utf-8")
            for blank in ["【待填", "[TO FILL"]:
                self.assertNotIn(blank, source, path)


if __name__ == "__main__":
    unittest.main()
