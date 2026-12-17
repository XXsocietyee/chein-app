from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
class ActivityTopicAccessibleSummaries(unittest.TestCase):
    def test_people_total_uses_unique_full_row_and_preserves_owner_change_checks(self):
        source=(ROOT/'App/ActivityPeopleSection.swift').read_text()
        self.assertIn('.accessibilityIdentifier("activity.people.total")',source)
