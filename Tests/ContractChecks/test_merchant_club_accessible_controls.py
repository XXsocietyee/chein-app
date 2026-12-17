from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class MerchantClubAccessibleControls(unittest.TestCase):
    def test_unavailable_title_does_not_override_retry_identifier(self):
        s=(ROOT/'App/ClubHomeView.swift').read_text()
        # native-r2 club round 2: ContentUnavailableView keeps the message (title leaf) and the retry button
        # under separate identifiers; neither identifier is applied to the container.
        self.assertIn('Label { Text("club.locality.unavailable").accessibilityIdentifier("club.home.locality.unavailable") } icon: { Image(systemName: "wifi.slash") }',s)
        self.assertIn('Button("action.retry") { Task { await loadLocality() } }\n                        .buttonStyle(.bordered)\n                        .accessibilityIdentifier("club.home.locality.retry")',s)
        self.assertNotIn('}.accessibilityIdentifier("club.home.locality.unavailable")',s)
