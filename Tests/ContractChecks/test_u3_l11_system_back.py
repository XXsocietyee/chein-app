"""Rule R1 (ui-1, 12-24): back is always the system's in L11Checkout.

`l11Nav` is a ViewModifier that reads `cheinPushedPage`: a pushed page keeps the system back and the edge swipe, and
only the first page of a stack draws our chevron. No `navigationBarBackButtonHidden(true)` without the pushed condition.
"""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L11 = ROOT / 'CheinUI/Sources/L11Checkout'


class L11SystemBackTests(unittest.TestCase):
    def test_no_unconditional_hidden_back(self):
        for path in sorted(L11.glob('*.swift')):
            src = path.read_text(encoding='utf-8')
            self.assertNotIn('navigationBarBackButtonHidden(true)', src, path.name)
            for match in re.finditer(r'navigationBarBackButtonHidden\(([^)\n]*(?:\)[^)\n]*)?)\)', src):
                self.assertIn('pushed', match.group(1), f'{path.name}: {match.group(0)}')

    def test_nav_reads_pushed_and_draws_own_back_only_at_the_root(self):
        chrome = (L11 / 'Chrome.swift').read_text(encoding='utf-8')
        nav = chrome.split('struct L11Nav<Trailing: View>: ViewModifier {', 1)[1].split('\n}\n', 1)[0]
        self.assertIn('@Environment(\\.cheinPushedPage) private var pushed', nav)
        self.assertIn('private var drawsOwnBack: Bool { showsBack && !pushed }', nav)
        self.assertIn('if drawsOwnBack {', nav)
        self.assertIn('.navigationBarBackButtonHidden(!(showsBack && pushed))', nav)
        self.assertIn('modifier(L11Nav(', chrome)


if __name__ == '__main__':
    unittest.main()
