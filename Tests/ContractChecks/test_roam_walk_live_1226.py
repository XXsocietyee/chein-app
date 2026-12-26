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

    def test_a_walk_whose_end_was_confirmed_offers_only_the_end(self):
        # `resume` returns at once for such a record, so 继续漫游 was a button without an effect.
        core = read("Core/RoamLiveSessionController.swift")
        self.assertIn("guard phase == .paused, record?.finishRequested == false else { return }", core)
        self.assertIn("endRequested: record?.finishRequested == true", self.walk)
        page = read("CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift")
        card = part(page, "private var pausedCard", "private func waitCard")
        self.assertLess(card.index("if !snap.endRequested {"), card.index("L03Text.resume"))


if __name__ == "__main__":
    unittest.main()
