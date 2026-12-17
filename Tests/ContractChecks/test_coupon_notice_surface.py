"""Source-only locator/lifecycle assertions; not Apple UI execution."""
from pathlib import Path
import re
import unittest
ROOT = Path(__file__).resolve().parents[2]
class CouponNoticeSurfaceChecks(unittest.TestCase):
    def read(self, path): return (ROOT/path).read_text()
    def test_each_mounted_notice_has_an_explicit_distinct_surface(self):
        s=self.read('App/CouponManagementView.swift')
        for surface in ['list','detail','editor']:
            self.assertEqual(s.count('CouponManagementNotice(model: model, surface: .'+surface+')'),1)
        self.assertIn('case list, detail, editor',s)
        for kind in ['issue','readback','serverMessage']:
            self.assertIn('couponManagement.notice.\\(surface.rawValue).'+kind,s)
            self.assertNotIn('.accessibilityIdentifier("couponManagement.'+kind+'")',s)
