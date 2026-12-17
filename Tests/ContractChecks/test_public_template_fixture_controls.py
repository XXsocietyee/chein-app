"""Keep fixed harness controls separate from real scrolling template content."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class PublicTemplateFixtureControlChecks(unittest.TestCase):
    def test_only_debug_probes_have_bounded_dynamic_type(self):
        source = (ROOT / 'App/PublicPlayTemplateFixtureHost.swift').read_text()
        self.assertTrue(source.startswith('#if DEBUG'))
        self.assertEqual(source.count('.dynamicTypeSize(.large)'), 1)
        before, browser = source.split('            NavigationStack {')
        self.assertIn('.font(.caption).dynamicTypeSize(.large)', before)
        self.assertNotIn('.dynamicTypeSize', browser)
        for token in ['String(images.readCount)', 'String(reader.detailReads)',
                      'images.onRead = { reader.revision += 1 }']:
            self.assertIn(token, before)



if __name__ == '__main__': unittest.main()
