"""The play pages resolve `L19GamesUsage`, a wrapper. A member it leaves out answers with the protocol's empty default."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
MEMBER = re.compile(r"^\s*(?:func|var) (l19\w+)", re.M)


def body(text, head):
    start = text.index("{", text.index(head))
    depth = 0
    for index in range(start, len(text)):
        depth += (text[index] == "{") - (text[index] == "}")
        if depth == 0:
            return text[start:index]
    raise AssertionError(head)


class GamesWrapperTests(unittest.TestCase):
    def test_the_wrapper_answers_every_member(self):
        protocol = (ROOT / "CheinUI/Sources/L19Games/L19GamesData.swift").read_text(encoding="utf-8")
        wanted = set(MEMBER.findall(body(protocol, "public protocol L19GamesData")))
        self.assertGreater(len(wanted), 10)
        answered = set()
        for path in (ROOT / "App").glob("*.swift"):
            text = path.read_text(encoding="utf-8")
            for head in ("final class L19GamesUsage", "extension L19GamesUsage"):
                if head in text:
                    answered |= set(MEMBER.findall(body(text, head)))
        self.assertEqual(set(), wanted - answered)


if __name__ == "__main__":
    unittest.main()
