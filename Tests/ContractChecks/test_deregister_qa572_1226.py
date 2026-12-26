"""QA-572, account deletion: the reasons start at the heading; an offline check does not speak of an action."""
import json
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
        # One inset inside the card (18 pt, as the HTML renders it) and one around it.
        self.assertEqual(rest.count(".padding(.horizontal, DeregisterMetrics.cardSide)"), 1)
        self.assertEqual(rest.count(".padding(.horizontal, CheinSpace.side)"), 1)

    def test_a_broken_off_read_shows_the_connection_line(self):
        load = part("fileprivate func loadLive() async", "/// `compliance.failed`")
        self.assertLess(load.index("apply(stage)"), load.index("Self.brokenOff.contains(message) { liveError = nil }"))
        self.assertIn('?? C("网络异常，注销条件没有核验成功"', PAGE)
        # A request that was sent keeps its line.
        self.assertEqual(PAGE.count("brokenOff.contains"), 1)
        self.assertEqual(PAGE.count('or: C("操作未完成，请先查看状态再重试"'), 2)

    def test_only_apps_general_line_counts_as_broken_off(self):
        listed = part("private static let brokenOff", "    ]\n")
        texts = {}
        for path in (ROOT / "Resources").rglob("*.xcstrings"):
            strings = json.loads(path.read_text(encoding="utf-8"))["strings"]
            for key in ("compliance.failed", "compliance.unknown", "compliance.status.unconfirmed"):
                for unit in strings.get(key, {}).get("localizations", {}).values():
                    texts.setdefault(key, set()).add(unit["stringUnit"]["value"])
        self.assertEqual(len(texts["compliance.failed"]), 2)
        for line in texts["compliance.failed"]:
            self.assertIn(f'"{line}"', listed)
        for key in ("compliance.unknown", "compliance.status.unconfirmed"):
            for line in texts[key]:
                self.assertNotIn(line, listed)


if __name__ == "__main__":
    unittest.main()
