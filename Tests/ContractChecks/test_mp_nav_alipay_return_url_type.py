"""mp-nav r3 (27): Alipay jumps back to the app on its own URL scheme (`<scheme>://safepay/...`).
Source contract only; does not compile Swift."""
import plistlib
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class AlipayReturnURLType(unittest.TestCase):
    def read(self, path):
        return (ROOT / path).read_text()

    def test_return_scheme_is_a_registered_url_type(self):
        info = plistlib.loads((ROOT / "Config/Info.plist").read_bytes())
        types = {t["CFBundleURLName"]: t["CFBundleURLSchemes"] for t in info["CFBundleURLTypes"]}
        self.assertEqual(types["alipay-return"], ["$(QUESTIFY_ALIPAY_RETURN_URL_SCHEME)"])
        # The adapter reads the same owner value, so the registered scheme and the one handed to Alipay agree.
        self.assertEqual(info["QuestifyAlipayAppScheme"], "$(QUESTIFY_ALIPAY_APP_SCHEME)")
        self.assertIn("alipays", info["LSApplicationQueriesSchemes"])

    def test_unset_owner_value_keeps_a_valid_placeholder_and_alipay_off(self):
        base = self.read("Config/Base.xcconfig")
        self.assertIn("\nQUESTIFY_ALIPAY_APP_SCHEME =\n", base)
        self.assertIn("\nQUESTIFY_ALIPAY_RETURN_URL_SCHEME = $(QUESTIFY_ALIPAY_APP_SCHEME:default=chein-alipay-unset)\n", base)
        placeholder = "chein-alipay-unset"
        self.assertRegex(placeholder, r"^[A-Za-z][A-Za-z0-9.+-]*$")
        self.assertNotEqual(placeholder, "chein")

    def test_open_url_reaches_the_alipay_return(self):
        session = self.read("App/AppSession.swift")
        line = next(l for l in session.splitlines() if "handleAlipayReturn(url)" in l)
        self.assertIn("receiveCheinURL(url)", line)
        self.assertTrue(re.search(r'url\.host\?\.lowercased\(\) == "safepay"', self.read("Core/AlipaySDKPaymentAdapter.swift")))


if __name__ == "__main__":
    unittest.main()
