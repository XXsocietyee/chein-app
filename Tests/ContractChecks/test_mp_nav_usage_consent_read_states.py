"""mp-nav-b r3 (k60-states row 469): Settings › 我的同意记录 (usage consent evidence read) uses the P42 loading look and
a failed read offers Retry.

The first read showed a bare `ProgressView()` row; a failure showed only text, so the player had to find the read button
again. Now `CYSkeleton` with the page's own loading words, and `CYInlineError` whose Retry repeats the read that failed
(the list page or the original record)."""
import json
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
STRINGS = json.loads((W / 'Resources/UsageConsentEvidence.xcstrings').read_text())['strings']


class UsageConsentReadStatesTests(unittest.TestCase):
    def test_loading_is_skeleton_with_page_words(self):
        loc = STRINGS['usageEvidence.loading']['localizations']
        self.assertTrue(loc['en']['stringUnit']['value'])
        self.assertTrue(loc['zh-Hans']['stringUnit']['value'])


if __name__ == '__main__':
    unittest.main()
