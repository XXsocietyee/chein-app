"""Settings, privacy and participant pages with live data (ui-1 all-in 2 / 09, 12-26): each test pins one repaired fault."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L15 = ROOT / "CheinUI/Sources/L15Account"


def read(path):
    return path.read_text(encoding="utf-8")


def func_body(text, header):
    """The source of one function, by brace counting from `header`."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if text[index] == "}" and depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class AddressEditClosesOnce(unittest.TestCase):
    def setUp(self):
        self.page = read(L15 / "AddressScreens.swift")
        self.edit = self.page[self.page.index("struct AddressEditScreen: View"):]

    def test_an_answer_during_the_system_back_does_not_close_the_list_too(self):
        close = func_body(self.edit, "private func close()")
        self.assertIn("guard !closed, Self.closesItself(onScreen: presence.onScreen, opened: openedOn, now: hub.stack)", close)
        self.assertLess(close.index("closed = true"), close.index("hub.back()"))
        # The stack is read at the tap, before anything can leave the page.
        save = func_body(self.edit, "private func save()")
        self.assertLess(save.index("openedOn = hub.stack"), save.index("saving = true"))
        remove = func_body(self.edit, "private func remove()")
        self.assertLess(remove.index("openedOn = hub.stack"), remove.index("data.deleteParticipant"))
        for name in ("@MainActor private func liveSave() async", "private func commitSave()"):
            body = func_body(self.edit, name)
            self.assertIn("close()", body)
            self.assertNotIn("hub.back()", body)

    def test_one_save_is_sent_when_the_page_comes_back_on_screen(self):
        live = func_body(self.edit, "@MainActor private func liveSave() async")
        self.assertIn("let data = L15ALive.data, !sending else { return }", live)
        self.assertLess(live.index("sending = true"), live.index("await data.saveParticipant"))
        self.assertLess(live.index("await data.saveParticipant"), live.index("sending = false"))
        self.assertIn("!closed else { return }", func_body(self.edit, "private func save()"))


if __name__ == "__main__":
    unittest.main()
