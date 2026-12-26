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
        card = part(page, "case .recoveryRequired:", "case .active:")
        self.assertLess(card.index("if snap.canEndClosed {"), card.index("confirmingEndClosed = true"))
        self.assertEqual(page.count("data.endClosed()"), 1)  # only behind the question


if __name__ == "__main__":
    unittest.main()
