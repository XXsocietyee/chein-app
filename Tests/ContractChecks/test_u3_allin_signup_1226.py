import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


class WaitlistRefusalIsAnAnswer(unittest.TestCase):
    """U3 all-in 1226: a waitlist join or cancel the server refused (code != 200) was kept as "unknown"."""

    def mutate(self):
        flow = read("Core/RegistrationUIFlow.swift")
        return flow.split("private func mutateWaitlist(join: Bool)")[1].split("public func reviewWaitlistOffer()")[0]

    def test_a_refusal_is_caught_before_the_unknown_branch(self):
        body = self.mutate()
        refused = body.index("catch let failure as RegistrationResponseFailure")
        unknown = body.index("waitlistOutcomeUnknown = true")
        self.assertLess(refused, unknown)
        branch = body[refused:unknown]
        self.assertIn("waitlistOutcomeUnknown = false", branch)
        self.assertIn("waitlistRefusal = Self.waitlistRefusalSentence(failure.message)", branch)
        # The place is read again; the refusal alone never decides what the player can do next.
        self.assertIn("isMutatingWaitlist = false", branch)
        self.assertIn("await loadWaitlist()", branch)
        self.assertNotIn("waitlistService.join", branch)
        self.assertNotIn("waitlistService.cancel", branch)

    def test_no_answer_still_stays_unknown(self):
        body = self.mutate()
        last = body.split("} catch {")[-1]
        self.assertIn("waitlistOutcomeUnknown = true", last)

    def test_only_a_short_chinese_sentence_is_kept(self):
        body = self.mutate()
        rule = body.split("static func waitlistRefusalSentence")[1]
        self.assertIn("text.count <= 80", rule)
        self.assertIn('"exception"', rule)
        self.assertIn('"error"', rule)
        self.assertIn("0x4E00...0x9FFF", rule)

    def test_the_sentence_is_cleared_with_the_next_write_and_a_new_ticket(self):
        flow = read("Core/RegistrationUIFlow.swift")
        self.assertIn("isMutatingWaitlist = true; waitlistRefusal = nil", flow)
        reset = flow.split("private func resetWaitlist()")[1].split("private var expectedSelection")[0]
        self.assertIn("waitlistRefusal = nil", reset)


class HostCancelIsSentOnce(unittest.TestCase):
    """U3 all-in 1226: the session makes a new cancel access per page, so a page's own busy flag let a second refund
    cancel go out after leaving and reopening the page while the first was unanswered."""

    def test_one_cancel_per_event_is_on_its_way(self):
        host = read("Core/ActivityHostCancel.swift")
        self.assertIn("private static var cancelsInFlight: Set<Int> = []", host)
        cancel = host.split("public func cancel(activityID: Int, reason: String)")[1]
        guard = cancel.index("guard !Self.cancelsInFlight.contains(activityID) else { throw ActivityHostCancelFailure.busy }")
        self.assertLess(cancel.index("ReleaseMoneyWriteSwitch.isEnabled(.hostCancelRefund)"), guard)
        self.assertLess(guard, cancel.index('post("api/activity/cancel"'))
        self.assertIn("defer { Self.cancelsInFlight.remove(activityID) }", cancel)

    def test_the_preview_stays_a_free_read(self):
        host = read("Core/ActivityHostCancel.swift")
        preview = host.split("public func preview(activityID: Int)")[1].split("public func cancel(")[0]
        self.assertNotIn("cancelsInFlight", preview)


if __name__ == "__main__":
    unittest.main()
