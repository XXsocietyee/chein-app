"""mp-nav r3: MP `wx.makePhoneCall` edges dial numbers as typed. Raw `URL(string: "tel:" + phone)` is nil for
"021-6123 4567", so the call button did nothing; these sites go through `PhoneDialLink.url`. Source guards only."""
from pathlib import Path
import unittest
R = Path(__file__).resolve().parents[2]
SITES = ('App/PlayAreaPopupCloseSurfaces.swift', 'App/ClubRosterBucketContent.swift', 'App/ClubOpsEventInlineRoster.swift')


class PhoneDialLinkTests(unittest.TestCase):
    def test_helper_keeps_ascii_digits_and_leading_plus(self):
        s = (R / 'Core/PhoneDialLink.swift').read_text()
        self.assertIn('public enum PhoneDialLink', s)
        self.assertIn('$0.isASCII && CharacterSet.decimalDigits.contains($0)', s)
        self.assertIn('text.hasPrefix("+")', s)

    def test_raw_phone_sites_use_the_helper(self):
        for path in SITES:
            s = (R / path).read_text()
            self.assertIn('PhoneDialLink.url(', s, path)
            self.assertNotIn('URL(string: "tel:\\(rawPhone)")', s, path)
            self.assertNotIn('URL(string: "tel:\\(phone)")', s, path)
            self.assertNotIn('URL(string: "tel:" + phone)', s, path)


if __name__ == '__main__':
    unittest.main()
