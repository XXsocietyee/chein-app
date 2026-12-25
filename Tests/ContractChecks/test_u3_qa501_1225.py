import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "CheinUI/Sources"
LANE = (ROOT / "CheinRoute/CheinLaneStack.swift").read_text(encoding="utf-8")
SESSION = (ROOT / "L06Messages/Session.swift").read_text(encoding="utf-8")


class KeyboardClosesBeforeAPush(unittest.TestCase):
    """QA-501: back from a page opened with the keyboard up, the chat's input row lay behind the keyboard."""

    def test_only_a_push_closes_it(self):
        body = LANE.split("public enum CheinPushKeyboard {")[1].split("\n}\n")[0]
        self.assertLess(body.index("guard new > old else { return }"),
                        body.index("#selector(UIResponder.resignFirstResponder)"))

    def test_owned_and_hosted_stacks_and_the_chat(self):
        host = LANE.split("public final class CheinStackHost")[1].split("private var pages")[0]
        self.assertIn("CheinPushKeyboard.close(from: oldValue.count, to: path.count)", host)
        hosted = LANE.split("private struct CheinHostedLane<")[1].split("private var rootPop")[0]
        self.assertIn(".onChange(of: path.count) { old, new in CheinPushKeyboard.close(from: old, to: new) }", hosted)
        stack = SESSION.split("@Published var stack: [L06Route]")[1][:300]
        self.assertIn("CheinPushKeyboard.close(from: oldValue.count, to: stack.count)", stack)


if __name__ == "__main__":
    unittest.main()
