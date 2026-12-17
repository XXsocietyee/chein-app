"""Source regression only; actual Apple geometry/lifetime execution remains required."""
from pathlib import Path
import unittest
ROOT = Path(__file__).resolve().parents[2]
class Run92UIBoundaryChecks(unittest.TestCase):
    def test_fixture_issuer_is_retained_with_session_and_wire(self):
        source = (ROOT / "App/OwnedOrderFixtureHost.swift").read_text()
        self.assertIn("@State private var grants: OwnedOrderFixtureGrants", source)
        self.assertIn("_grants=State(initialValue:grants)", source)
        self.assertIn("wire.issuer = grants", source)
        self.assertIn("ownedOrderReadApproval:{grants.approval($0)}", source)
        self.assertEqual(source.count("issuer === grants"), 2)
        host = source.split("private struct OwnedOrderFixtureGrantControls", 1)[0]
        self.assertNotIn("@ObservedObject", host)
        self.assertNotIn("actionEvidence", host)
        self.assertNotIn("@Published private(set) var retained", source)
        self.assertIn("@ObservedObject var grants", source)
        self.assertIn("retained?.revoke()", source)
        self.assertIn("approval.expireIfNeeded(now: approval.expiresAt)", source)
    def test_issuer_diagnostics_refresh_only_after_new_approval(self):
        source = (ROOT / "App/OwnedOrderFixtureHost.swift").read_text()
        issuance = source.split("func approval(_ context:", 1)[1].split("@MainActor private final class OwnedOrderFixtureVault", 1)[0]
        self.assertEqual(source.count("objectWillChange.send()"), 1)
        self.assertIn("if retained == nil || !ContentDraftContextFence.matches", issuance)
        self.assertIn("Task { @MainActor [weak self, weak issued] in", issuance)
        self.assertIn("guard !Task.isCancelled, let self, let issued", issuance)
        self.assertIn("self.retained === issued, !issued.isRevoked else { return }", issuance)
        host = source.split("private struct OwnedOrderFixtureGrantControls", 1)[0]
        self.assertNotIn(".onReceive", host)
        self.assertNotIn("@StateObject private var grants", host)
        self.assertNotIn("objectWillChange", host)

