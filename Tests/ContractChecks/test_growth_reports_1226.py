"""Reports and invitation of the growth lane (ui-1, 12-26, wave 7)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"
CORE = ROOT / "Core/UGCContentSafetyService.swift"
SAFETY = ROOT / "CheinUI/Sources/CheinRoute/CheinSafety.swift"
LIVE = ROOT / "App/CheinDataL16GrowthLive.swift"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def block(text: str, header: str) -> str:
    """From `header` to the brace that closes its body."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class OneTrueLimit(unittest.TestCase):
    """A report's text is sent whole or not at all, up to the server's 2000."""

    def setUp(self) -> None:
        self.core = read(CORE)
        self.page = read(L16 / "ReportPages.swift")

    def test_page_and_service_name_the_same_number(self) -> None:
        self.assertIn("public static let reportTextLimit = 2000", self.core)
        self.assertIn("public static let reportNoteLimit = 2000", read(SAFETY))

    def test_nothing_is_cut(self) -> None:
        self.assertNotIn(".prefix(", block(self.core, "private func makeCommunityReportRequest("))
        self.assertNotIn(".prefix(", block(self.core, "public static func reportText("))
        self.assertEqual(self.core.count("details: try Self.reportText("), 3)

    def test_the_page_says_it_and_does_not_send(self) -> None:
        form = block(self.page, "private var form: some View")
        self.assertIn("limit: CheinSafety.reportNoteLimit", form)
        self.assertIn("cuts: false", form)
        self.assertNotIn("300", form)
        self.assertIn("if noteTooLong { return false }", block(self.page, "private var formReady: Bool"))
        self.assertIn("说明最多", block(self.page, "private var formHint: (String, Bool)"))


if __name__ == "__main__":
    unittest.main()
