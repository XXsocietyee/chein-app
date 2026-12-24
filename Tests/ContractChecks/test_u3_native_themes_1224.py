"""ui-3 native behaviour, themes (batch 28): L17 themes, templates and guide pages.

Rows refer to handoff/review-1222/native-behaviour-ui3b-1224.md. One test per repaired row; each fails when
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


class PushedPageHasNoOwnEdgeStrip(unittest.TestCase):
    """1: a pushed L17 page leaves the left edge to the system back."""

    def test_strip_is_off_on_a_pushed_page(self):
        host = between(read(L17 + "Chrome.swift"), "struct L17Host<Content: View>: View {", "private func edgeSwipe(")
        self.assertIn("@Environment(\\.cheinPushedPage) private var pushed", host)
        strip = host.index(".gesture(edgeSwipe(")
        guard = host.rindex("if !pushed && (", 0, strip)
        self.assertLess(guard, strip)


if __name__ == "__main__":
    unittest.main()
