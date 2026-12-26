"""Fifteenth group, wallet (ui-3, 12-26): live wallet text claims only what the server said."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WALLET = ROOT / "CheinUI" / "Sources" / "L14Wallet"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


def body(text: str, start: str) -> str:
    return text.split(start, 1)[1].split("\n    }\n", 1)[0]


class WalletFifteenthGroupTests(unittest.TestCase):
    def test_live_withdrawal_stages_follow_the_server_status(self) -> None:
        model = read(WALLET / "L14Model.swift")
        stages = body(model, "func withdrawStages(_ status: Int) -> [(CheinCopy, Bool)] {")
        self.assertIn("if live != nil { return Self.liveWithdrawStages(status) }", stages)
        live = body(model, "static func liveWithdrawStages(_ status: Int) -> [(CheinCopy, Bool)] {")
        self.assertIn("(L14Copy.stageReview, paid || refused)", live)
        self.assertIn("(L14Copy.stepOffline, paid)", live)
        self.assertNotIn("(L14Copy.stageReview, true)", live)


if __name__ == "__main__":
    unittest.main()
