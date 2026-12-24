"""Dead ends of the account and growth pages in Release (ui-1, batch 28, agent A).

Rule E: no success message before the server answered, no button without an action. Each test pins one row of
`handoff/review-1222/dead-ends-ui1-1224.md`; every one of them fails on 3abe46617.
"""
from __future__ import annotations

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "CheinUI" / "Sources"
L15 = SOURCES / "L15Account"
L16 = SOURCES / "L16Growth"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def type_body(text: str, header: str) -> str:
    """The source of one top-level type, from `header` to the next top-level declaration."""
    start = text.index(header)
    following = re.search(r"\n(?:private |fileprivate |public |@MainActor )*(?:struct|final class|class|enum|extension) ",
                          text[start + len(header):])
    end = start + len(header) + following.start() if following else len(text)
    return text[start:end]


def func_body(text: str, header: str) -> str:
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    open_at = text.index("{", start)
    depth = 0
    for index in range(open_at, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class PrivacyLocationSheetWrites(unittest.TestCase):
    """L15-1 / L15-2: settings › 隐私与定位 says 已关闭 / 已撤回 only after the live write confirmed."""

    def setUp(self) -> None:
        self.sheet = type_body(read(L15 / "SettingsScreen.swift"), "private struct PrivacyLocationSheet")

    def test_l15_2_withdraw_roam_calls_the_server(self) -> None:
        body = func_body(self.sheet, "private func withdrawRoam()")
        self.assertIn("privacyWithdrawRoam()", body)
        self.assertRegex(body, r"if done \{\s*hub\.say\(C\(\"已撤回漫游定位同意\"")
        self.assertEqual(self.sheet.count('hub.say(C("已撤回漫游定位同意"'), 1)

    def test_l15_1_disable_nearby_calls_the_server(self) -> None:
        body = func_body(self.sheet, "private func closePresence()")
        self.assertIn("privacyDisableNearby()", body)
        self.assertRegex(body, r"if done \{\s*hub\.say\(C\(\"已关闭附近的人位置分享\"")
        self.assertEqual(self.sheet.count('hub.say(C("已关闭附近的人位置分享"'), 1)

    def test_the_sample_timer_is_only_the_fallback_without_live_data(self) -> None:
        body = func_body(self.sheet, "private func run(")
        self.assertIn("L15SettingsSource.data", body)
        self.assertRegex(body, r"if let live \{\s*confirmed = await write\(live\)\s*\} else \{\s*try\? await Task\.sleep")


if __name__ == "__main__":
    unittest.main()
