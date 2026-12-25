"""QA-497: the badge wall shows words for the server's category codes. QA-498: 重新发送 has room above the number pad."""
import re
import unittest
from pathlib import Path

SOURCES = Path(__file__).resolve().parents[2] / "CheinUI/Sources"


class BadgeCategoryWords(unittest.TestCase):
    def test_codes_have_words(self):
        page = (SOURCES / "L16Growth/L16LiveMap.swift").read_text(encoding="utf-8")
        body = page[page.index("static func groupTitle("):page.index("static func badge(")]
        for code, word in (("EXPLORE", "探索"), ("CREATE", "创造"), ("ORGANIZE", "组织"), ("CONNECT", "连接"), ("CO_CREATE", "共创")):
            self.assertRegex(body, re.compile('case "%s".*zh: "%s"' % (code, word)))
        self.assertNotIn("default: return same(raw)", body)

    def test_resend_room(self):
        page = (SOURCES / "L15Account/MyDataCopyScreen.swift").read_text(encoding="utf-8")
        self.assertIn(".padding(.bottom, method == .sms ? CheinHit.minimum : CheinSpace.side)", page)


if __name__ == "__main__":
    unittest.main()
