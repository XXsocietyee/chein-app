import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L06 = "CheinUI/Sources/L06Messages/"


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def between(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


class ImNewSignedOut(unittest.TestCase):
    """im-new signed out read the list, got a failure and offered 重试, which failed the same way forever."""

    def test_signed_out_asks_to_sign_in_before_reading(self):
        source = read(L06 + "People.swift")
        load = between(source, "private func loadLive(pulled: Bool = false) async {", "\n    }\n")
        self.assertLess(load.index("guard data.isSignedIn else {"), load.index("await data.conversations()"))
        self.assertIn("liveSignedOut = true", load)
        body = between(source, "var body: some View {", "private func loadLive(")
        self.assertLess(body.index("if live && liveSignedOut {"), body.index("} else if live && liveFailed {"))
        self.assertIn('session.go(CheinLink.to("login"))', body)


class ImListSwipeWithoutActions(unittest.TestCase):
    """A live 消息 row has no swipe actions: a swipe marked it open and the next tap only closed it."""

    def test_a_row_without_actions_ignores_the_swipe(self):
        source = read(L06 + "IMListRow.swift")
        move = between(source, "private func moveRow(_ translation: CGSize) {", "\n    }\n")
        self.assertTrue(move.strip().splitlines()[1].strip().startswith("guard !actions.isEmpty else { return }"))


if __name__ == "__main__":
    unittest.main()
