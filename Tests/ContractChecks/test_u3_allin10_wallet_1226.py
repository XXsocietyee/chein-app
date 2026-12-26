"""Tenth group, wallet (ui-3, 12-26): invoice and withdrawal pages, repairs pinned by source."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WALLET = ROOT / "CheinUI" / "Sources" / "L14Wallet"


def read(name: str) -> str:
    return (WALLET / name).read_text(encoding="utf-8")


class WalletTenthGroupTests(unittest.TestCase):
    def test_reject_reason_never_reaches_the_english_page(self) -> None:
        live = read("L14Live.swift")
        self.assertNotIn("reason: value.reason.map { CheinCopy(zh: $0, en: $0) }", live)
        self.assertIn("reason: value.reason.map { Self.l14RejectReason($0) }", live)
        body = live.split("static func l14RejectReason(_ raw: String) -> CheinCopy {", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("CheinSafety.serverSentence(raw)", body)
        self.assertRegex(body, r"en: own\.en\)")
        self.assertNotRegex(body, r"en: (raw|sentence)")


if __name__ == "__main__":
    unittest.main()
