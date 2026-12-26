"""QA-1226 regression guards, group 1: lost data or text.

Each test names the QA fault it guards. The checks look at the code path that caused the fault (the function,
the branch, the order of calls), with Swift comments removed, so a comment that still names the repair does not
keep a test green once the repair is gone. The undo used to prove each guard is listed in
docs/qa/qa-1226-regression-guards.md.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def code(name):
    """The Swift file without // and /* */ comments (a URL's "://" is kept)."""
    text = (ROOT / name).read_text(encoding="utf-8")
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"(?m)(^|[^:\"])//.*$", r"\1", text)


def block(text, start):
    """From the first `start` to the brace that closes the block opened after it."""
    at = text.index(start)
    open_at = text.index("{", at + len(start) - 1 if start.endswith("{") else at)
    depth = 0
    for i in range(open_at, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[at:i + 1]
    raise AssertionError(f"unclosed block after {start!r}")


EDITOR = "CheinUI/Sources/L18Publish/TopicEditorScreen.swift"
SEND = "App/CheinDataL18TopicSendLive.swift"
PUBLISH = "CheinUI/Sources/L18Publish/PublishActivityScreen.swift"


class ThemeDraftsKeepTheirText(unittest.TestCase):
    def test_qa_479_an_own_draft_in_edit_mode_is_saved_not_sent_to_review(self):
        page = code(EDITOR)
        rule = re.search(r"private var editsSentTheme: Bool \{([^}]*)\}", page)
        self.assertIsNotNone(rule, "QA-479: the edit/draft rule is gone")
        self.assertIn("mode == .edit", rule.group(1))
        self.assertIn("!liveCloudDraft", rule.group(1), "QA-479: a cloud draft counts as a sent theme again")
        done = block(page, "private func finishEditing()")
        # Done on an own draft saves the draft; only a sent theme asks to submit for review.
        self.assertRegex(done, r"if editsSentTheme \{ askSave\(\) \} else \{ saveDraft\(thenLeave: true\) \}")
        self.assertNotIn("mode == .edit", done)

    def test_qa_485_discard_drops_the_device_copy_of_an_own_theme(self):
        page = code(EDITOR)
        case = page.split("case .discard:")[1].split("case .")[0]
        self.assertIn("liveDropCopy()", case, "QA-485: 放弃 leaves the failed change on the device")
        self.assertLess(case.index("liveDropCopy()"), case.index("leave()"))
        drop = block(page, "private func liveDropCopy()")
        self.assertIn("l18DiscardSavedTopicDraft(topicID: topicID)", drop)
        # A draft saved to this device in this visit stays.
        self.assertIn("livePlace != .device", drop)

    def test_qa_485_reopening_reads_the_server_copy_again(self):
        seed = block(code(SEND), "func l18TopicEditSeed(topicID: Int) async")
        self.assertIn("readBefore", seed)
        self.assertRegex(seed, r"else if readBefore \{\s*await target\.load\(\)",
                         "QA-485: the page opens on the copy read earlier in this run")
        self.assertLess(seed.index("checkOutcome()"), seed.index("await target.load()"))

    def test_qa_491_the_copy_of_a_cloud_save_reopens_as_saved(self):
        send = code(SEND)
        self.assertRegex(send, r"static func l18PageSaved\(_ wire: ProjectEditDraft\) -> Bool \{ wire\.preserved\[l18PageSavedKey\]\?\.text == \"1\" \}")
        seed = block(send, "func l18TopicEditSeed(topicID: Int) async")
        self.assertIn("seed.pageSaved = Self.l18PageSaved(envelope.draft)", seed)
        restore = code(EDITOR).split("if let restored = L18TopicForm.restore(seed.page) {")[1][:600]
        saved_branch = restore.split("if seed.pageSaved {")[1].split("} else {")[0]
        self.assertIn("baseline = restored", saved_branch, "QA-491: a saved copy opens as an unsaved change")
        self.assertNotIn("liveRestoredCopy = true", saved_branch)

    def test_qa_514_515_the_row_map_travels_with_every_local_copy(self):
        send = code(SEND)
        # Every local copy of a stored theme (one with a topic id) keeps the page-row → stored-row map with the form.
        save = block(send, "func l18SaveTopicDraft(_ draft: L18TopicDraft, page: Data, topicID: Int?")
        stored = save.split("if let topicID {")[1].split("let editor: ProjectEditCoordinator")[0]
        keep = block(send, "func l18KeepPage(_ draft: L18TopicDraft, page: Data, onCloudDraft topicID: Int")
        change = send.split("if !justCreated {")[1][:900]
        for name, scope in (("save", stored), ("keep page", keep), ("publish change", change)):
            self.assertIn("wire.preserved[Self.l18PageKey] = ", scope, name)
            # Each local write of this copy has the row map set since the wire was last changed.
            last = 0
            for write in re.finditer(r"l18SaveLocal\(wire, on: target\)", scope):
                since = scope[last:write.start()]
                last = write.end()
                if "wire.preserved[" in since or "wire.baseRevision" in since:
                    self.assertIn("l18KeepRows(&wire, topicID: topicID, session: session)", since,
                                  f"QA-515: a {name} copy is written without its row ids")
        seed = block(send, "func l18TopicEditSeed(topicID: Int) async")
        self.assertLess(seed.index("l18RecallRows(envelope.draft"), seed.index("seed.page = Self.l18Page(envelope.draft)"))


class SessionAndAnswersAreKept(unittest.TestCase):
    def test_qa_174_offline_cold_start_signs_in_with_the_cached_account(self):
        session = code("App/AppSession.swift")
        failure = session.split("let restored=try await accountSessionService.currentAccount(token:saved")[1]
        failure = failure.split("} catch {")[1].split("func login(username:")[0]
        keep = failure[failure.index("keepsSignedIn(error)"):]
        self.assertIn("vault.read()", keep)
        self.assertIn("cachedSessionAccount?.account(for:", keep)
        self.assertIn("commitAuthenticatedSession(token: saved, account: cached)", keep,
                      "QA-174: an offline cold start no longer keeps the session")
        self.assertIn("markRestoredOffline()", keep)
        # The vault is cleared only on a refused sign-in, before the offline branch.
        unauthorized = failure.split("if error as? APIError == .unauthorized {")[1].split("}")[0]
        self.assertIn("try? vault.clear()", unauthorized)
        self.assertNotIn("vault.clear()", keep)
        # The committed account is recorded for the next offline start, and read again in the foreground.
        self.assertRegex(session, r"storedRoles\?\.record\(account\); cachedSessionAccount\?\.record\(account\)")
        self.assertRegex(code("App/QuestifyApp.swift"),
                         r"if next == \.active, session\.accountRestoredOffline \{ Task \{ await session\.refreshOwnAccount\(\) \} \}")

    def test_qa_208_an_age_gate_decline_is_kept_on_the_device(self):
        login = code("CheinUI/Sources/L01Frame/L01Login.swift")
        self.assertRegex(login, r"@AppStorage\(\"questify\.ageGate\.declined\.v1\"\) private var ageDeclined = false",
                         "QA-208: the decline lives in @State again and is forgotten")
        self.assertNotRegex(login, r"@State private var ageDeclined")
        self.assertIn("step(confirmed: adultConfirmed, declined: ageDeclined)", login)

    def test_qa_330_each_preference_question_has_its_own_answers(self):
        kit = block(code("CheinUI/Sources/L20Play/Kits.swift"), "struct PrefKit: View")
        titles = re.search(r"private let titles = \[(.*?)\]", kit, flags=re.S).group(1)
        options = re.search(r"private let options = \[\n(.*?)\n\s*\]\n", kit, flags=re.S).group(1)
        sets = re.findall(r"\[([^\[\]]*)\]", options)
        self.assertEqual(len(sets), titles.count('"') // 2, "QA-330: not one answer set per question")
        self.assertEqual(len(set(sets)), len(sets), "QA-330: two questions share one answer set")
        self.assertRegex(kit, r"ForEach\(options\[[^\]]*step[^\]]*\]", "QA-330: the answers do not follow the question")

    def test_qa_317_the_typed_answer_kit_submits_and_ends_editing(self):
        kit = block(code("CheinUI/Sources/L20Play/Kits.swift"), "struct TypeKit: View")
        self.assertIn("@FocusState private var focused: Bool", kit)
        self.assertRegex(kit, r"CheinTextField\([^\n]*focus: \$focused, onSubmit: submit\)")
        submit = block(kit, "private func submit()")
        self.assertLess(submit.index("guard !trimmed.isEmpty"), submit.index("focused = false"))

    def test_qa_052_message_times_with_fractional_seconds_are_read(self):
        reader = block(code("App/CheinDataL06MessagesLive.swift"), "enum L06MessagesLiveTime")
        parse = block(reader, "static func date(_ raw: String?) -> Date?")
        self.assertIn(".withFractionalSeconds", parse, "QA-052: 2026-12-19T10:00:00.123Z reads as no date (1月1日)")
        first = parse.index("iso.date(from: raw)")
        self.assertLess(first, parse.index(".withFractionalSeconds"))
        self.assertGreater(parse.count("iso.date(from: raw)"), 1)


class PublishFormKeepsWhatWasMade(unittest.TestCase):
    def test_qa_447_the_template_sheet_reads_the_list_again_and_keeps_rows_on_failure(self):
        page = code(PUBLISH)
        self.assertIn(".task { await reloadTemplates() }", page, "QA-447: a new template only shows after leaving the form")
        reload = block(page, "private func reloadTemplates() async")
        self.assertIn(".templates(keyword: \"\")", reload)
        self.assertLess(reload.index("!Self.failed(read)"), reload.index("liveGames = Self.rows(read)"),
                        "QA-447: a failed read empties the list already shown")

    def test_qa_465_the_stored_cover_is_drawn_from_its_address(self):
        cover = block(code(PUBLISH), "private struct L18PACoverPicture: View")
        self.assertGreaterEqual(cover.count("L18LivePicture(path: path)"), 2)
        self.assertNotIn("CheinPicture(path)", cover, "QA-465: the stored cover is looked up as a bundled picture")


if __name__ == "__main__":
    unittest.main()
