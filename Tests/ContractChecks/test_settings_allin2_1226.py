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


class UsageSwitch(unittest.TestCase):
    def setUp(self):
        self.group = read(L15 / "PrivacyYourData.swift")
        self.live = read(ROOT / "App/CheinDataPrivacyYourDataLive.swift")

    def test_the_switch_shows_only_what_the_server_confirmed(self):
        change = func_body(self.group, "private func set(_ next: Bool)")
        self.assertNotIn("usageOn", change)
        self.assertLess(change.index("guard !model.saving else { return }"), change.index("model.begin(next)"))
        self.assertLess(change.index("model.begin(next)"), change.index("Task { @MainActor in"))
        begin = func_body(self.group, "func begin(_ next: Bool)")
        self.assertIn("if case .onPhone = usage { usageOn = next }", begin)
        self.assertEqual(begin.count("usageOn"), 1)
        # While the change runs a spinner stands in place of the switch, so there is nothing to tap.
        row = func_body(self.group, "private var usageRow: some View")
        waiting = row[row.index("if model.waiting {"):row.index("} else {")]
        self.assertIn("AccountSpinner(", waiting)
        self.assertNotIn("Toggle(", waiting)
        self.assertIn(".disabled(model.saving)", row[row.index("} else {"):])

    def test_a_read_that_began_during_a_change_puts_nothing_back(self):
        self.assertIn("changes += 1", func_body(self.group, "func begin(_ next: Bool)"))
        self.assertIn("changes += 1", func_body(self.group, "func finish(_ result: PrivacyUsageWrite, wanted: Bool)"))
        usage = func_body(self.live, "func privacyUsage() async")
        self.assertLess(usage.index("await Self.usageWrite?.value"), usage.index("privacyAnalyticsState()"))
        again = usage.index("guard Self.usageWrites == writes else { return await privacyUsage() }")
        self.assertLess(usage.index("privacyAnalyticsState()"), again)
        self.assertLess(again, usage.index("gate.recordServer("))
        sync = func_body(self.live, "func syncUsageChoice() async")
        self.assertLess(sync.index("Self.usageWrites == writes, "), sync.index("gate.recordServer("))

    def test_off_stops_before_the_answer_and_a_lost_answer_is_read(self):
        change = func_body(self.live, "func privacyUsageSet(_ on: Bool) async")
        self.assertLess(change.index("Self.dropQueue(account)"), change.index("Self.usageWrites += 1"))
        send = func_body(self.live, "private func sendUsage(")
        lost = send[send.index("case .tryAgain:"):send.index("case .notOffered:")]
        self.assertLess(lost.index("privacyAnalyticsState()"), lost.index("gate.setFailed("))
        self.assertIn("(held.source == .member && held.enabled) == on", lost)


if __name__ == "__main__":
    unittest.main()
