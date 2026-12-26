"""Profile functions with live data (ui-1, all-in 2 / 05, 12-26).

Each test pins one repaired fault or one function that the live page left out; every one fails on b009814ca.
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


class FollowListLoadMore(unittest.TestCase):
    def test_a_page_asked_before_a_new_list_is_dropped(self) -> None:
        # 关注 → 粉丝 → 关注 during the read: the tab is the same again, but its list was read anew. The old answer said
        # 加载失败, and until it came 加载更多 did nothing in either tab.
        text = read(L15 / "FollowListScreen.swift")
        load = func_body(text, "@MainActor private func liveLoad(")
        self.assertIn("listRead += 1\n        liveLoadingMore = false", load)
        self.assertLess(load.index("listRead += 1"), load.index("await data.followPage("))
        more = text[text.index("private var moreButton"):text.index("private var search")]
        self.assertIn("let read = listRead", more)
        self.assertLess(more.index("guard read == listRead else { return }"), more.index("liveLoadingMore = false"))


class RefusalInEnglish(unittest.TestCase):
    def test_a_chinese_reason_has_an_english_line_of_our_own(self) -> None:
        text = read(L15 / "L15AccountProfileData.swift")
        copy = func_body(text, "static func copy(_ result: L15AWriteResult)")
        self.assertNotIn("C(message, message)", copy)
        self.assertEqual(copy.count("serverCopy(message, or:"), 2)
        self.assertIn("return C(message, chinese ? own.en : message)", func_body(text, "static func serverCopy("))


if __name__ == "__main__":
    unittest.main()
