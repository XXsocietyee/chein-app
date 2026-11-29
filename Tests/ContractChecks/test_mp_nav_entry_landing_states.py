"""mp-nav r3 (k60-states row 458): the entry landing (deep link / poster door code) keeps one way out and the P42 loading look.

`SessionDoorInviterView` showed a bare ContentUnavailableView("door.disabled") with no action (a dead end after a link);
the door resolve was a full-page spinner. Now the shared RouteUnavailableState (返回 / Back when presented) and CYSkeleton."""
import unittest
from pathlib import Path
W = Path(__file__).resolve().parents[2]
VIEW = (W / 'App/NativeEntryLandingView.swift').read_text()


class EntryLandingStatesTests(unittest.TestCase):
    def test_disabled_inviter_has_back(self):
        self.assertIn('RouteUnavailableState(identifier: "door.disabled", title: Text("door.disabled"))', VIEW)
        self.assertNotIn('ContentUnavailableView("door.disabled"', VIEW)

    def test_door_resolving_is_skeleton(self):
        self.assertIn('CYSkeleton(variant: .detail, label: "door.resolving")', VIEW)
        self.assertNotIn('ProgressView("door.resolving")', VIEW)


if __name__ == '__main__':
    unittest.main()
