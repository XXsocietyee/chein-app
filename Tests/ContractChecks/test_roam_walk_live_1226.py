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
        self.assertIn("record == nil ? finishedTrack(owner) : owner.track", self.walk)
        settled = part(self.walk, "private func finishedTrack(", "/// The shop the recorder marks")
        self.assertLess(settled.index("guard owner.phase == .finished"), settled.index("owner.finishedRouteTrack"))

    def test_a_walk_whose_end_was_confirmed_offers_only_the_end(self):
        # `resume` returns at once for such a record, so 继续漫游 was a button without an effect.
        core = read("Core/RoamLiveSessionController.swift")
        self.assertIn("guard phase == .paused, record?.finishRequested == false else { return }", core)
        self.assertIn("endRequested: record?.finishRequested == true", self.walk)
        page = read("CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift")
        card = part(page, "private var pausedCard", "private func waitCard")
        self.assertLess(card.index("if !snap.endRequested {"), card.index("L03Text.resume"))

    def test_a_restored_walk_can_be_agreed_to_again(self):
        # Only GO stored the answer, and GO is not offered for a walk that is already open.
        agree = part(self.walk, "func agreeAndResume(", "func recover()")
        self.assertLess(agree.index("owner.locationConsent?()"), agree.index("forKey: Self.purposeKey"))
        self.assertIn("await owner.resume(purposeAccepted: false)", agree)
        page = read("CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift")
        self.assertIn("data.agreeAndResume(", part(page, "private var pausedCard", "private func waitCard"))

    def test_a_refused_location_is_named(self):
        issue = part(self.walk, "private func currentIssue(_ owner", "private static func issue(_ error")
        self.assertIn("if access == .denied || access == .restricted { return .locationOff }", issue)
        self.assertIn("if owner.phase == .paused, pausedWithoutFault { return .none }", issue)
        page = read("CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift")
        self.assertIn("openLocationSettings()", part(page, "private var deniedCard", "private var consentCard"))
        self.assertIn("notice == .locationOff", part(page, "private var banners", "// MARK: phase panel"))

    def test_no_nearby_visibility_while_its_gate_is_closed(self):
        gate = part(read("App/AppCompositionRoot.swift"), "static func acceptsLiveRoam(", "default: return false")
        self.assertNotIn("presence", gate)
        self.assertIn("private static let nearbyPresenceOffered = false", self.walk)
        for line in ("presenceAvailable: Self.nearbyPresenceOffered && owner.presenceAvailable",
                     "presenceOn: Self.nearbyPresenceOffered && owner.presenceEnabled",
                     "presenceError: Self.nearbyPresenceOffered && owner.presenceError",
                     "guard !visible || Self.nearbyPresenceOffered else { return nil }"):
            self.assertIn(line, self.walk)
        # The recorder posts a position only for a walk started or resumed with presence.
        self.assertEqual(self.walk.count("presenceAccepted:"), 2)
        self.assertEqual(self.walk.count("presenceAccepted: Self.nearbyPresenceOffered &&"), 2)
        # Every switch and the banner of the page need the snapshot's word.
        page = read("CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift")
        self.assertIn("if snap.presenceAvailable {\n                presenceRow", page)
        self.assertIn("if snap.presenceAvailable {\n                Toggle(", page)
        self.assertEqual(page.count("L03WalkText.presence.text(lang)"), 2)
        self.assertIn("if snap.presenceOn && snap.presenceError {", page)

    def test_team_sharing_is_still_there(self):
        # Own teammates only: approved, and not the same thing as being visible to people nearby.
        self.assertIn("TeamTrailSection(activityID: activityID", read("App/PlayExperienceView.swift"))
        section = read("App/PlayerGapViews.swift")
        self.assertIn("struct TeamTrailSection: View", section)
        self.assertIn("Toggle(", part(section, "private func consentSheet(_ model: TeamTrailModel)", "\n    }\n"))

    def test_the_card_scrolls_at_the_largest_text(self):
        page = read("CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift")
        walk = part(page, "private var walkMap", "private var largePanel")
        self.assertLess(walk.index("if typeSize.isAccessibilitySize {"), walk.index("ScrollView { largePanel }"))


class StartAndMap(unittest.TestCase):
    def test_the_permission_is_read_again_after_settings(self):
        for name in ("RoamStartView.swift", "RoamMapView.swift"):
            page = read("CheinUI/Sources/L03RoamLive/" + name)
            self.assertIn(".onChange(of: scenePhase)", page, name)
            self.assertIn("if located || data.locationAllowed { mode = \"normal\" }", page, name)

    def test_start_page_reads_again_after_sign_in(self):
        page = read("CheinUI/Sources/L03RoamLive/RoamStartView.swift")
        guest = part(page, "guard data.isSignedIn else {", 'mode = "signed-out"')
        self.assertIn("liveStarted = false", guest)

    def test_failed_reads_are_not_empty_lists(self):
        page = read("CheinUI/Sources/L03RoamLive/RoamMapView.swift")
        load = part(page, "private func loadLive()", "private var navBar")
        self.assertLess(load.index("guard !Task.isCancelled, seq == liveSeq else { return }"), load.index("routesFailed ="))
        # Its line promises saved content; the live page keeps none.
        self.assertNotIn('mode = "offline"', load)
        self.assertEqual(page.count("liveFailedRow(L03"), 2)
        self.assertIn("if routesFailed {", read("CheinUI/Sources/L03RoamLive/RoamStartView.swift"))


class RoamTab(unittest.TestCase):
    def test_retry_and_passport_show_the_read(self):
        page = read("CheinUI/Sources/L01Frame/L01Roam.swift")
        error = part(page, "private var peekError", "private func peekNote")
        self.assertLess(error.index("live = .loading"), error.index("reloads += 1"))
        self.assertIn('shown == "passport-loading" || (live != nil && shown == "loading")', page)


if __name__ == "__main__":
    unittest.main()
