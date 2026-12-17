from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class PublicReviewFilterControls(unittest.TestCase):
    def test_thumbnail_hit_shape_is_explicit_while_media_stays_disabled_by_default(self):
        s=(ROOT/'App/RetainedPublicReviewImages.swift').read_text()
        for text in ['Button { selected = raw }', '.frame(maxWidth: .infinity, minHeight: 88)', '.contentShape(Rectangle())', '.buttonStyle(.plain)',
                     '.accessibilityIdentifier("image.retained.reviewPhoto.\\(index)")','guard reader.enabled, let url = URL(string: raw) else { return }',
                     '.onDisappear { selected = nil }']:
            self.assertIn(text,s)
        self.assertNotIn('URLSession',s)
        self.assertNotIn('enabled: true',s)
