"""my-data-copy, 身份验证 sheet (pictures of 30): the sheet is as tall as its content, and the line 验证码已发到尾号 and
重新发送 came after it was measured, together with the keyboard, which then covered them. Both keep their room from the
first drawing."""
import unittest
from pathlib import Path

SCREEN = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L15Account/MyDataCopyScreen.swift"


class CodeSheetHeightTests(unittest.TestCase):
    def test_the_line_and_resend_have_their_room_from_the_start(self):
        text = SCREEN.read_text(encoding="utf-8")
        sheet = text.split("if method == .sms {\n")[1].split("} else if let note {")[0]
        self.assertIn(".hidden()", sheet)
        self.assertIn("if let note { noteLine(note) }", sheet)
        self.assertIn("resendButton(resendAt ?? .now)", sheet)
        self.assertIn(".accessibilityHidden(resendAt == nil)", sheet)
        self.assertNotIn("let resendAt { resendButton", text)


if __name__ == "__main__":
    unittest.main()
