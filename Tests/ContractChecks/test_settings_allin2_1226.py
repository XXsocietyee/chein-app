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
            self.assertIn("finish()", body)
            self.assertNotIn("hub.back()", body)

    def test_one_save_is_sent_when_the_page_comes_back_on_screen(self):
        live = func_body(self.edit, "@MainActor private func liveSave() async")
        self.assertIn("let data = L15ALive.data, !sending else { return }", live)
        self.assertLess(live.index("sending = true"), live.index("await data.saveParticipant"))
        self.assertLess(live.index("await data.saveParticipant"), live.index("sending = false"))

    def test_a_finished_create_is_never_sent_again(self):
        # Answered under another page, the filled form stayed open and the next tap added the participant twice.
        finish = func_body(self.edit, "private func finish()")
        self.assertLess(finish.index("finished = true"), finish.index("close()"))
        for name in ("private func save()", "private func remove()"):
            self.assertIn("!finished else { return }", func_body(self.edit, name))
        self.assertEqual(self.edit.count("finished = "), 2)  # never set back
        back = func_body(self.edit, "        .task {\n            guard finished else { return }")
        self.assertLess(back.index("guard !Task.isCancelled"), back.index("close()"))


class USNumbers(unittest.TestCase):
    def test_the_password_page_takes_the_dial_code_from_the_number(self):
        form = read(L15 / "LoginPassword.swift")
        self.assertNotIn('"+86 "', form)
        self.assertIn("ParticipantPhone.shown(masked: masked, market: market)", form)

    def test_a_us_participant_reaches_the_request(self):
        """QA-543. The form stores +1 and ten digits, the draft and the route accept it, and the form body is multipart,
        so the plus sign is sent as it is."""
        draft = read(ROOT / "Core/ParticipantForm.swift")
        self.assertIn("if PhoneCountryCode.isValidUnitedStatesWire(phone) { return nil }", draft)
        self.assertIn("draft.validation == nil", read(ROOT / "Core/ProfileParticipantTransport.swift"))
        self.assertIn("multipart/form-data", read(ROOT / "Core/ProfileParticipantTransport.swift"))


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


class LargestTextAndVoiceOver(unittest.TestCase):
    def setUp(self):
        self.privacy = read(L15 / "PrivacyScreen.swift")
        self.settings = read(L15 / "SettingsScreen.swift")

    def test_a_symbol_in_a_tile_of_fixed_size_stops_growing(self):
        your_data = read(L15 / "PrivacyYourData.swift")
        for text in (self.privacy, your_data):
            for part in text.split("Image(systemName: ")[1:]:
                head = part[:part.find("Image(systemName: ")] if "Image(systemName: " in part else part
                tile = head.find(".frame(width: AccountMetrics.tile")
                if 0 <= tile < 400:
                    self.assertIn(".cheinBarText()", head[:tile])

    def test_rows_stack_at_accessibility_sizes(self):
        self.assertIn("AccountRowLayout.line(typeSize", func_body(read(L15 / "PrivacyYourData.swift"), "private var usageRow: some View"))
        media = func_body(self.privacy, "private func mediaRow(")
        self.assertLess(media.index("AccountRowLayout.line(typeSize, spacing: 4)"), media.index("Text(hub.text(item.line))"))
        person = func_body(read(L15 / "AddressScreens.swift"), "private func row(_ person: AccountAddress)")
        self.assertLess(person.index("AccountRowLayout.line(typeSize, spacing: 14)"), person.index("rowActions(person)"))
        self.assertIn("AccountRowLayout.line(typeSize", func_body(self.settings, "private func record(_ row: GovRecord)"))
        form = func_body(self.settings, "private func appealForm(")
        self.assertIn("AccountRowLayout.line(typeSize", form)
        self.assertNotIn("HStack(", form)

    def test_voiceover_names_each_row(self):
        small = func_body(self.privacy, "private func small(")
        self.assertIn('C("\\(title.zh)，\\(item.line.zh)", "\\(title.en), \\(item.line.en)")', small)
        self.assertIn(".accessibilityLabel(Text(hub.text(spoken)))", small)
        cell = func_body(self.privacy, "struct AccountDetailCell: View")
        chevron = cell[cell.index('Image(systemName: "chevron.right")'):]
        self.assertIn(".accessibilityHidden(true)", chevron)
        # The agreement is one box for VoiceOver, with its state; the two documents stay links of their own.
        consent = func_body(self.privacy, "private var agreementRow: some View")
        words = consent[consent.index("Button(action: toggleAgreement)"):consent.index('["type": "service"]')]
        self.assertIn(".accessibilityHidden(true)", words)
        self.assertIn(".accessibilityAddTraits(agreed ? .isSelected : [])", consent)
        self.assertEqual(func_body(self.settings, "private struct PrivacyLocationSheet: View").count(".accessibilityAddTraits(.isHeader)"), 3)


class OwnMediaRows(unittest.TestCase):
    def test_live_rows_use_the_words_of_the_approved_page(self):
        page = read(L15 / "PrivacyScreen.swift")
        live = func_body(page, "init(live row: L15SettingsMedia)")
        for words in ('C("图片", "Image")', 'C("音频", "Audio")', 'C("3D 模型", "3D model")', 'C("待审核", "Pending review")',
                      'C("未通过", "Didn\'t pass")', 'C("已通过", "Approved")'):
            self.assertIn(words, live)
        # A review that is not available is no refusal: grey, as in the HTML.
        self.assertIn('case .unavailable: status = C("审核暂不可用", "Review unavailable"); tone = .muted', live)

    def test_no_live_button_without_its_grant(self):
        """The Release grant for own media is the list only: retry, preview and link stay off the live rows until it is
        widened (App/ReleasePlayerReadLeases.swift). Change both together."""
        lease = func_body(read(ROOT / "App/ReleasePlayerReadLeases.swift"), "func ownMediaList(")
        self.assertIn("allowsStatus: false", lease)
        row = func_body(read(L15 / "PrivacyScreen.swift"), "private func mediaRow(")
        self.assertIn("if !item.live {\n                    small(C(\"本人预览\"", row)
        self.assertIn("item.canResubmit) && !item.live {", row)
        self.assertIn("item.tone == .success && !item.live", row)


if __name__ == "__main__":
    unittest.main()
