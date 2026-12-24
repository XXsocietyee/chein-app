"""Release condition (ui-3, 12-24): the checkout consent 把姓名和手机号提供给主办方核验 starts unticked.

Both the first value and the reset in `applyCheckout` are off; no state turns it on by itself; paying without it keeps
the existing reminder.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
STORE = ROOT / 'CheinUI/Sources/L11Checkout/Store.swift'


class CheckoutConsentUntickedTests(unittest.TestCase):
    def test_consent_starts_off(self):
        src = STORE.read_text(encoding='utf-8')
        self.assertIn('    var consent = false\n', src)
        self.assertNotRegex(src, r'\bconsent = true\b')
        apply = src.split('func applyCheckout(_ state: String) {', 1)[1].split('\n    func ', 1)[0]
        self.assertIn('consent = false', apply)
        self.assertIn('if consent == false {', src)
        self.assertIn('请先勾选信息共享同意', src)


if __name__ == '__main__':
    unittest.main()
