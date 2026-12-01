"""mp-club r3 pass 116: the members-only event gate opens a club page the player can join (MP baoming goGateClub)."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
VIEW = ROOT / "App/ActivityDetailView.swift"


class ActivityRequiredClubJoinableTests(unittest.TestCase):
    def setUp(self):
        source = VIEW.read_text(encoding="utf-8")
        start = source.index("requiredClubDestination: { clubID, selectionCurrent in")
        self.destination = source[start:source.index("hostCancelAccess:", start)]
        self.source = source

    def test_gate_opens_full_club_page_with_join(self):
        self.assertNotIn("CoopRelationClubProfileHost", self.destination)
        self.assertIn("ClubDetailView(id: clubID, reader: session", self.destination)
        self.assertIn("actionCoordinator: session.clubActionCoordinator", self.destination)
        self.assertIn("community: session.clubCommunityContext", self.destination)

    def test_destination_keeps_identity_fence(self):
        self.assertIn("selectionCurrent(), session.account != nil", self.destination)
        self.assertIn("session.clubIdentity == clubIdentity", self.destination)
        self.assertIn('"activity.requiredClub.changed"', self.destination)

    def test_gate_rereads_after_return(self):
        self.assertIn(".onChange(of: requiredClubSelection == nil) { wasNil, isNil in", self.source)
        self.assertIn("if !wasNil, isNil { loads.start { await load() } }", self.source)


if __name__ == "__main__":
    unittest.main()
