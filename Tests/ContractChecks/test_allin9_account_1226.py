"""Account pages (ui-1, all-in 9, part 04, 12-26): member link tab, English, largest text and mini-program parity.

Each test pins one repaired fault; every one of them fails on 2eec969e2.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI" / "Sources" / "L15Account"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def body(text: str, header: str) -> str:
    """The source of one declaration, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class MemberLinkTab(unittest.TestCase):
    def test_the_profile_opens_on_the_tab_of_its_link(self) -> None:
        page = read(L15 / "UserProfileScreen.swift")
        self.assertIn("_tab = State(initialValue: L15AMember.tab(params: params))", page)
        route = read(L15 / "Catalog.swift")
        route = route[route.index('case "user-profile":\n            if let scripted'):route.index('case "follow-list":\n            if L15ALive')]
        self.assertIn('route.params.filter { $0.key == "tab" }', route)
        self.assertEqual(route.count("tab.merging("), 2)


if __name__ == "__main__":
    unittest.main()
