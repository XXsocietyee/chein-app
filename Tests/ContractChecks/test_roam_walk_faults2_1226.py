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


if __name__ == "__main__":
    unittest.main()
