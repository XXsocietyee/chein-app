"""allin3-02 (12-26): locks and keys of stamps, nearby teams, capsules, goals and exports, read from the source."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def source(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def between(text: str, start: str, end: str) -> str:
    return text.split(start, 1)[1].split(end, 1)[0]


class StampKey(unittest.TestCase):
    CORE = "Core/RoamStampCaptureCoordinator.swift"

    def test_a_refused_resend_clears_the_key_only_on_proof(self) -> None:
        text = source(self.CORE)
        create = between(text, "public func create() async {", "public func cancel()")
        self.assertIn("!sentBefore || Self.provesNotCreated.contains(code)", create)
        self.assertNotIn("if case .rejected = error {", create)
        self.assertLess(create.index("let sentBefore = maybeSent"), create.index("maybeSent = true"))
        self.assertLess(create.index("maybeSent = true"), create.index("executor.execute("))
        self.assertIn("provesNotCreated: Set<Int> = [400]", text)

    def test_a_create_read_from_storage_counts_as_sent(self) -> None:
        start = between(source(self.CORE), "do { pending = try storage.load(scope: scope)", "catch")
        self.assertIn("maybeSent = true", start)


if __name__ == "__main__":
    unittest.main()
