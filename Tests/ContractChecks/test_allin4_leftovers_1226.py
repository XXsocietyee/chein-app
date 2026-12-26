"""allin4-02 (12-26): leftovers of the roam tools, journey, settings and the frame's largest text, read from the source."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L04 = "CheinUI/Sources/L04Passport/"


def source(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def between(text: str, start: str, end: str) -> str:
    return text.split(start, 1)[1].split(end, 1)[0]


class GoalForm(unittest.TestCase):
    """The open 创建目标 form outlives an expired sign-in, for the same person only."""

    def setUp(self) -> None:
        self.page = between(source(L04 + "ToolsPages.swift"), "struct GoalsPage: View {", "struct AnniversaryPage")

    def test_every_way_to_the_signed_out_page_holds_the_form(self) -> None:
        lines = [line.strip() for line in self.page.splitlines()]
        ways = [index for index, line in enumerate(lines) if line == 'mode = "signed-out"']
        self.assertEqual(len(ways), 2)
        for index in ways:
            self.assertEqual(lines[index - 1], "holdForm()")
        changed = between(self.page, "private func accountChanged() {", "\n    }\n")
        self.assertLess(changed.index("holdForm()"), changed.index('mode = "loading"'))

    def test_an_account_that_replaced_another_drops_it(self) -> None:
        changed = between(self.page, "private func accountChanged() {", "\n    }\n")
        self.assertIn('else if mode == "creating" || !L04GoalForm.sameOwner(formOwner, me?.nickname) {', changed)

    def test_it_opens_again_only_after_the_goals_were_read(self) -> None:
        load = between(self.page, "private func loadLive(", "private func liveWrite(")
        self.assertLess(load.index("epoch != accountEpoch { return }"), load.index("reopenForm()"))
        again = between(self.page, "private func reopenForm() {", "\n    }\n")
        self.assertIn('guard mode != "pending", L04GoalForm.sameOwner(', again)
        self.assertLess(again.index("sameOwner("), again.index('mode = "creating"'))

    def test_the_frame_closes_the_page_for_somebody_else(self) -> None:
        frame = between(source("CheinUI/Sources/L01Frame/Session.swift"), "func accountChanged(from old:", "\n    }\n")
        self.assertIn("guard let first = owner, first != after.id else { return }", frame)
        self.assertGreaterEqual(frame.count("signedOut()"), 2)


if __name__ == "__main__":
    unittest.main()
