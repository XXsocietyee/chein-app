"""All-in 2 12-26, area inbox: the first three open points of the market PR.

1. channel: mark read, mute and delete without an answer are read back, never undone as failed.
2. redeem status: an HTTP 5xx or an unreadable body is no answer, not "closed".
3. passes: sample flows that show success without a server are Debug only.
"""

import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L01 = ROOT / "CheinUI/Sources/L01Frame"
L12 = ROOT / "CheinUI/Sources/L12Passes"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


def body(source: str, signature: str) -> str:
    start = source.index(signature)
    end = source.index("\n    }\n", start)
    return source[start:end]


class ChannelWritesWithoutAnAnswer(unittest.TestCase):
    def setUp(self) -> None:
        self.data = read(L01 / "U3ChannelLiveData.swift")
        self.page = read(L01 / "U3ChannelLivePage.swift")

    def test_the_store_has_three_results(self) -> None:
        for case in ("case done", "case refused", "case unconfirmed", "case gone"):
            self.assertIn(case, self.data)

    def test_a_false_reads_the_list_back_before_it_undoes(self) -> None:
        write = body(self.data, "private func write(_ id: Int")
        read_back = write.index("await data.chats()")
        self.assertLess(read_back, write.index("undo()"))
        self.assertIn("return .unconfirmed", write)
        self.assertIn("readAt = nil", write)

    def test_the_page_says_not_confirmed_and_not_failed(self) -> None:
        run = body(self.page, "private func run(_ done: CheinCopy")
        self.assertIn("case .unconfirmed: session.toast(Self.unconfirmed)", run)
        self.assertIn("尚未确认", self.page)
        for action in ("markReadOutcome", "setMutedOutcome", "removeOutcome"):
            self.assertIn("store." + action, self.page)


class RedeemStatusAfterAServerError(unittest.TestCase):
    def test_a_5xx_or_unreadable_body_throws(self) -> None:
        status = body(read(ROOT / "Core/ChannelRedeemSource.swift"), "public func status(token: String?)")
        self.assertIn("(500...599).contains(status)", status)
        self.assertIn("throw URLError(.badServerResponse)", status)
        self.assertIn("throw URLError(.cannotParseResponse)", status)


class SampleSuccessIsDebugOnly(unittest.TestCase):
    FLOWS = {
        "OrderScreen.swift": ("private func continuePay()", "private func submitRefund()"),
        "PassScreen.swift": ("private func retryQuote()", "private func buy(points: Bool)"),
        "ParticipationDetailScreen.swift": ("private func simulateScan()", "private func saveEdits()"),
    }

    def test_each_sample_flow_is_inside_debug(self) -> None:
        for name, signatures in self.FLOWS.items():
            source = read(L12 / name)
            for signature in signatures:
                text = body(source, signature)
                self.assertRegex(text, r"\{\n(\s*//[^\n]*\n)?\s*#if DEBUG\n", f"{name} {signature}")
                self.assertTrue(text.rstrip().endswith("#endif"), f"{name} {signature}")

    def test_revoke_says_nothing_in_release(self) -> None:
        source = read(L12 / "MarketScreen.swift")
        match = re.search(r"#if DEBUG\n\s*session\.report\(L12Copy\.revoked", source)
        self.assertIsNotNone(match)


if __name__ == "__main__":
    unittest.main()
