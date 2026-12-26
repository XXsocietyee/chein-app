"""Account pages (ui-1, all-in 10, part 06, 12-26): words, times, the camera for a new avatar, server refusals.

Each test pins one repaired fault or one proven rule of the server contract.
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


class Words(unittest.TestCase):
    def test_a_phone_number_has_one_name(self):
        for path in L15.glob("*.swift"):
            self.assertNotRegex(read(path), r'"[^"\n]*mobile number', path.name)
        self.assertIn('C("请输入 11 位手机号", "Enter an 11-digit phone number")', read(L15 / "ParticipantPhone.swift"))

class WithdrawIsOneWord(unittest.TestCase):
    def test_the_roam_question_and_its_button_say_withdraw(self):
        page = read(L15 / "PrivacyScreen.swift")
        self.assertIn('C("撤回漫游定位授权？", "Withdraw Roam location access?")', page)
        for chinese, english in re.findall(r'C\("([^"]*撤回[^"]*)", "([^"]*)"\)', page):
            self.assertNotRegex(english, r"(?i)revok", chinese)

if __name__ == "__main__":
    unittest.main()
