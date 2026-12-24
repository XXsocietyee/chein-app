"""ui-3 look, themes (batch 29): L17 themes, templates and guide pages against the approved HTML.

Rows refer to handoff/review-1222/native-briefs-1224/look-themes.md. One test per repaired point; each fails when
that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L17 = "CheinUI/Sources/L17Topics/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class SignedOutStatusWord(unittest.TestCase):
    """1: template-detail@signed-out says only 未登录 (proto r2a-status R.dot(C.idle, '未登录'))."""

    def test_status_word_is_signed_out_only(self):
        line = between(read(L17 + "Templates.swift"), "} else if signedOut {", "session.go(\"login\")")
        self.assertIn('word: L17Copy("未登录", "Signed out")', line)
        self.assertNotIn("登录后", line)


if __name__ == "__main__":
    unittest.main()
