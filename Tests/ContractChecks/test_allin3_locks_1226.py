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


class StampRefusal(unittest.TestCase):
    def test_the_sentence_is_passed_on(self) -> None:
        service = source("Core/RoamMediaMutationService.swift")
        self.assertNotIn("rejected(envelope.code, nil)", service)
        self.assertIn("rejected(envelope.code, sentence)", service)
        for name in ("CheinDataL04PassportLive", "CheinDataL05JourneyLive"):
            with self.subTest(name):
                text = source(f"App/{name}.swift")
                self.assertIn("refusal.keep(session.makeRoamStampCaptureCoordinator())", text)
                self.assertIn("message ?? refusal.sentence", text)

    def test_the_english_page_has_its_own_line(self) -> None:
        line = between(source("CheinUI/Sources/L05Journey/AlbumStamps.swift"), "static func refusalLine(", "\n    }\n")
        self.assertIn('en: "Not accepted. Your photo is kept.")', line)
        self.assertNotIn("en: sentence", line)
        self.assertIn("cheinLiveIsChinese ? (message ?? refusal.sentence) : nil", source("App/CheinDataL04PassportLive.swift"))


if __name__ == "__main__":
    unittest.main()
