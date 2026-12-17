"""Supplementary test-source guards; no claim of Swift or simulator execution."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class Run80UIBoundaryChecks(unittest.TestCase):
    def text(self, path):
        return (ROOT / path).read_text()

    def test_account_marker_observes_existing_fixture_action_only(self):
        source = self.text('App/ClubManagementFixtureSupport.swift')
        self.assertTrue(source.startswith('#if DEBUG'))
        self.assertIn('@StateObject private var store', source)
        self.assertIn('Button("club.management.switch_account") { store.switchAccount() }', source)
        self.assertIn('account=\\(store.identity?.accountID ?? 0);epoch=\\(store.identity?.epoch ?? 0)', source)
        self.assertIn('}.id(store.identity)', source)
        self.assertIn('coordinator.synchronizeSession()', source)

    def test_creator_fixture_grants_reads_without_creator_application(self):
        # The PublisherLifecycle XCUITest journey was retired with the legacy App screens (b5040145e).
        self.assertIn('grants: .init(reads: grant)', self.text('App/PublisherLifecycleFixtureSupport.swift'))
        self.assertNotIn('creatorApplication: grant', self.text('App/PublisherLifecycleFixtureSupport.swift'))

    def test_failure_capture_and_regressions_stay_enabled(self):
        self.assertIn('testCancelledReviewCannotDispatchAfterAccountReplacementOrReturn', self.text('Tests/CoreTests/ClubManagementTests.swift'))
        self.assertIn('testCreatorExactReviewWithDormantDispatchNeverWrites', self.text('Tests/CoreTests/PublisherLifecycleTests.swift'))


if __name__ == '__main__':
    unittest.main()
