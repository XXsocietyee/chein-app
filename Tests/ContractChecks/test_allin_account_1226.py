"""Profile, crop, follow list and participants with live data (ui-1, all-in 10, 12-26).

Each test pins one repaired fault; every one of them fails on 915faa21f.
"""
from __future__ import annotations

import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI" / "Sources" / "L15Account"
LIVE = ROOT / "App" / "CheinDataL15AccountProfileLive.swift"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def func_body(text: str, header: str) -> str:
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class FollowList(unittest.TestCase):
    def test_a_failed_page_can_be_read_again(self) -> None:
        # Core: `more()` returns nil while `error` is set, so 加载更多 failed for ever after one lost page.
        flow = read(ROOT / "Core" / "ProfileFollowListFlow.swift")
        self.assertIn("guard error == nil, hasLoaded, let nextCursor else { return nil }", flow)
        body = func_body(read(LIVE), "func followPage(")
        self.assertIn("flow.canRetry ? flow.retry() : flow.more()", body)


class Showcase(unittest.TestCase):
    def test_pictures_are_split_as_the_server_joins_them(self) -> None:
        self.assertIn('casePics.split(separator: ";"', read(ROOT / "Core" / "ProfileCasePortfolio.swift"))
        live = read(LIVE)
        self.assertIn("ProfileCasePortfolio(casePics: snapshot.casePics).images", live)
        self.assertNotIn('casePics.split(separator: ",")', live)


if __name__ == "__main__":
    unittest.main()
