"""Settings, privacy, copy of my data, devices, consent record and account deletion against the approved HTML (ui-1 all-in 5,
12-26). Each test pins one repaired difference or fault."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(name):
    return (L15 / name).read_text(encoding="utf-8")


def func_body(text, header):
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class PrivacyFailedChanges(unittest.TestCase):
    def setUp(self):
        self.page = read("PrivacyScreen.swift")

    def test_each_failed_change_says_which_one(self):
        self.assertIn('phase = "home-city-error"', func_body(self.page, "fileprivate func saveHomeCity("))
        self.assertIn('phase = "presence-error"', func_body(self.page, "fileprivate func saveNearbyOff()"))
        self.assertIn('phase = "roam-error"', func_body(self.page, "private func withdrawRoam("))
        self.assertNotIn('phase = "error"', self.page)

    def test_retry_sends_the_change_again(self):
        banner = self.page[self.page.index("if let locationError {"):self.page.index("// proto privacy `.group-foot`.")]
        self.assertLess(banner.index("withdrawRoam(data)"), banner.index('afterSettle("loc")'))
        self.assertLess(banner.index("retryHomeCity()"), banner.index('afterSettle("loc")'))
        retry = func_body(self.page, "private func retryHomeCity()")
        self.assertIn("await saveHomeCity(wanted)", retry)
        self.assertLess(retry.index("guard done else {"), retry.index("hub.say("))


if __name__ == "__main__":
    unittest.main()
