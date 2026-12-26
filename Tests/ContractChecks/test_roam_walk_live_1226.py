"""漫游 with live data (12-26): faults a player met that no picture of sample data shows."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class WalkRecorder(unittest.TestCase):
    def setUp(self):
        self.walk = read("App/CheinDataL03RoamWalkLive.swift")

    def test_the_next_account_gets_its_own_recorder(self):
        # AppSession drops its recorder on every change of account, token or role; the dropped one never works again.
        session = read("App/AppSession.swift")
        self.assertIn("retainedRoamLiveSession?.invalidate(); retainedRoamLiveSession = nil", session)
        recorder = part(self.walk, "private func recorder()", "private func forgetWalk()")
        self.assertNotIn("if let controller { return controller }", recorder)
        self.assertLess(recorder.index("session.makeRoamLiveSessionController()"), recorder.index("current !== controller"))
        self.assertIn("forgetWalk()", recorder)

    def test_the_track_stays_while_the_recorder_is_busy(self):
        # `currentRouteTrack` answers nil whenever a sample or a write runs.
        self.assertNotIn("owner.currentRouteTrack", self.walk)
        self.assertIn("record == nil ? (owner.finishedRouteTrack ?? []) : owner.track", self.walk)


if __name__ == "__main__":
    unittest.main()
