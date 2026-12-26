"""QA-572, account deletion: the reasons start at the heading; an offline check does not speak of an action."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PAGE = (ROOT / "CheinUI/Sources/L15Account/DeregisterScreen.swift").read_text(encoding="utf-8")


def part(start, end):
    text = PAGE[PAGE.index(start):]
    return text[:text.index(end)]


class Deregister(unittest.TestCase):
    def test_the_reasons_start_at_the_edge_of_the_heading(self):
        card = part("private var blocked: some View", "private func blockedRow(")
        rows, rest = card.split("rechecking = true\n            } label:", 1)
        self.assertNotIn(".padding(.horizontal", rows)
        self.assertEqual(rest.count(".padding(.horizontal, CheinSpace.side)"), 2)


if __name__ == "__main__":
    unittest.main()
