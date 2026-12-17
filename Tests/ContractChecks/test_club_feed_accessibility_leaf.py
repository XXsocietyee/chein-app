from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class ClubFeedAccessibilityLeaf(unittest.TestCase):
    def test_post_anchor_does_not_override_time_source_or_gallery_controls(self):
        s=(ROOT/'App/ClubGovernanceFeedPostView.swift').read_text()
        self.assertEqual(s.count('.accessibilityIdentifier("club.feed.post.\\(post.id)")'),1)
        self.assertNotIn('.fixedSize(horizontal: false, vertical: true)\n        .accessibilityIdentifier',s)
        for token in ['.accessibilityIdentifier("club.feed.time.\\(post.id)")', '.accessibilityIdentifier("club.feed.source.\\(post.id)")', '.id(mediaScope)', 'Button(action: openClub)']:
            self.assertIn(token,s)
