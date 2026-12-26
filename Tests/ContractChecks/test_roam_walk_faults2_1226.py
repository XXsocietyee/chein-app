"""漫游 with live data, second part (12-26): faults of the recorder, its page and the locks beside it."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CORE = "Core/RoamLiveSessionController.swift"
WALK = "App/CheinDataL03RoamWalkLive.swift"
PAGE = "CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift"


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin)]


class Recorder(unittest.TestCase):
    def test_one_failed_upload_does_not_end_the_walk(self):
        core = read(CORE)
        pulse = part(core, "public func pulse() async", "public func pause()")
        self.assertIn("revealWhileWalking(token)", pulse)
        self.assertNotIn("flushReveal(token)", pulse)
        again = part(core, "private func revealWhileWalking(", "private static func isUploadRetryable(")
        self.assertLess(again.index("try check(token)"), again.index("draft.pendingWrite = nil"))
        self.assertIn("uploadOffline: Self.issue(owner.uploadError) == .offline", read(WALK))

    def test_a_walk_the_server_cannot_go_on_with_can_be_ended(self):
        core = read(CORE)
        away = part(core, "public func putAwayClosedWalk()", "/// A NOT_FOUND reply is authority")
        self.assertLess(away.index("guard canPutAwayClosedWalk"), away.index("journal.clear("))
        self.assertEqual(core.count("journal.clear("), 2)
        page = read(PAGE)
        card = part(page, "private var recoverCard", "private var cardActions")
        self.assertLess(card.index("if snap.canEndClosed {"), card.index("confirmingEndClosed = true"))
        self.assertEqual(page.count("data.endClosed()"), 1)  # only behind the question

    def test_a_failed_consent_save_on_a_paused_walk_is_shown(self):
        # `currentIssue` says nothing while `pausedWithoutFault` is set.
        agree = part(read(WALK), "func agreeAndResume(", "func recover()")
        self.assertLess(agree.index("pausedWithoutFault = false"), agree.index("owner.locationConsent?()"))
        core = read(CORE)
        resume = part(core, "public func resume(purposeAccepted", "public func recover()")
        self.assertIn("guard purposeAccepted else { error = RoamLiveFailure.consentRequired; changed(); return }", resume)


class Places(unittest.TestCase):
    def test_a_place_row_opens_its_own_page(self):
        walk = part(read(WALK), "private func places(_ owner", "private func result(_ owner")
        registered = part(walk, "owner.registeredShops.map", "return registered + rows.map")
        self.assertNotIn("detailID", registered)  # a shop's registration row is not a place id
        self.assertIn("detailID: String(place.id)", walk)
        self.assertIn('chrome.go(CheinLink.to("poi-detail"), params: ["id": id])', read(PAGE))

    def test_visitor_counts_are_read_once_per_shop(self):
        walk = part(read(WALK), "private func readVisitors(", "private func keep(")
        self.assertLess(walk.index("visitorsAsked.formUnion(batch)"), walk.index("visitors(for: batch)"))
        self.assertIn("self.controller === owner", walk)
        self.assertIn('"api/roam/shop/visitors"', read("App/ReviewedPlayerWriteLeases.swift"))

    def test_the_first_discovery_is_shown_once(self):
        page = read(PAGE)
        self.assertIn(".sheet(item: $discovery, onDismiss: { data.discoverySeen() })", page)
        self.assertLess(page.index("if found.hasCoupon {"), page.index('CheinLink.to("coupon-wallet")'))
        self.assertIn("controller?.consumeFirstShopDiscovery()", read(WALK))


class SignInOverThePage(unittest.TestCase):
    def test_start_reads_once_when_the_account_arrives(self):
        page = read("CheinUI/Sources/L03RoamLive/RoamStartView.swift")
        self.assertIn(".task { await readOnce() }", page)
        self.assertIn(".cheinResumesAfterSignIn($signInResume) { _ in Task { await readOnce() } }", page)
        once = part(page, "private func readOnce()", "/// Sign-in, the open local walk")
        self.assertLess(once.index("!liveStarted else { return }"), once.index("liveStarted = true"))
        self.assertLess(once.index("liveStarted = true"), once.index("await loadLive()"))
        guest = part(page, "guard data.isSignedIn else {", 'mode = "signed-out"')
        self.assertIn("signInResume = ", guest)

    def test_the_walk_binds_the_recorder_when_the_account_arrives(self):
        page = part(read(PAGE), ".onChange(of: me != nil)", ".onChange(of: scenePhase)")
        self.assertIn("model.snap.phase == .signedOut { model.bind(data", page)


if __name__ == "__main__":
    unittest.main()
