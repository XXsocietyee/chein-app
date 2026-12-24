"""Wallet, invoices and passes look like the approved HTML (batch 29, ui-3 look-wallet brief 12-24).

One test per point of the brief. Each fails when its fault comes back.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WALLET = ROOT / "CheinUI/Sources/L14Wallet"
PASSES = ROOT / "CheinUI/Sources/L12Passes"


def read(path):
    return path.read_text(encoding="utf-8")


def struct_body(text, name):
    start = text.index(f"struct {name}")
    depth = 0
    for index in range(text.index("{", start), len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start:index + 1]
    raise AssertionError(f"{name} has no closing brace")


class LookWallet1224(unittest.TestCase):
    def test_1_invoice_apply_disabled_button_fades_once(self):
        # `.r2-btn[disabled]{opacity:.4}`: one fade of the finished button, not 35 % on the capsule and again on the word.
        body = struct_body(read(WALLET / "L14Chrome.swift"), "L14PrimaryButton")
        fades = re.findall(r"\.opacity\(([^\n]*)\)", body)
        disabled = [f for f in fades if "enabled" in f]
        self.assertEqual(disabled, ["enabled || busy ? 1 : 0.4"], "one disabled fade of 0.4")
        self.assertRegex(body, r"\.compositingGroup\(\)\s*\n\s*\.opacity\(enabled \|\| busy \? 1 : 0\.4\)")
        self.assertNotIn("0.35", body)


if __name__ == "__main__":
    unittest.main()
