"""QA-1226 regression guards, group 4: the rest (crashes, pages that open the wrong thing, hidden content).

Swift comments are removed before each check. The undo used to prove each guard is in
docs/qa/qa_1226_guard_proofs.py.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def code(name):
    text = (ROOT / name).read_text(encoding="utf-8")
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"(?m)(^|[^:\"])//.*$", r"\1", text)


def block(text, start):
    at = text.index(start)
    open_at = text.index("{", at)
    depth = 0
    for i in range(open_at, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[at:i + 1]
    raise AssertionError(f"unclosed block after {start!r}")


def app_swift():
    for path in sorted((ROOT / "App").rglob("*.swift")):
        yield path.relative_to(ROOT).as_posix(), code(path.relative_to(ROOT).as_posix())


class NoCrashOnAPushedPage(unittest.TestCase):
    def test_qa_200_pushed_stamp_camera_and_poster_get_the_session(self):
        """SessionRoamStampCameraView / SessionRoamPosterView read @EnvironmentObject AppSession; built inside a
        destination closure they are outside the shell's environment and crash without it."""
        found = 0
        for name, text in app_swift():
            # Every place that builds one, with any arguments, in an AnyView or not.
            for match in re.finditer(r"\b(SessionRoam(?:StampCamera|Poster)View\([^()]*\))", text):
                found += 1
                after = text[match.end():match.end() + 40]
                self.assertTrue(after.startswith(".environmentObject(session)"),
                                f"QA-200: {name} builds {match.group(1)} without the session (crash)")
        self.assertGreaterEqual(found, 6)


class LinksOpenTheRightThing(unittest.TestCase):
    def test_qa_084_an_order_id_from_another_lane_reaches_the_order_page(self):
        root = code("CheinUI/Sources/CheinApp/CheinAppRoot.swift")
        self.assertIn("params: L13RootParams.filter(id, params)", root,
                      "QA-084: the root router drops the order id (sample order o1, 订单暂不可查看)")
        rule = block(root, "enum L13RootParams")
        self.assertRegex(rule, r'guard \["ticket-detail", "order-detail", "refund"\]\.contains\(id\) else \{ return \[:\] \}')
        self.assertIn('entry.key == "id"', rule)

    def test_qa_063_a_history_row_opens_its_own_run(self):
        app = code("App/QuestifyApp.swift")
        route = app.split('case let record where record.hasPrefix("roam-record/"):')[1].split("case ")[0]
        self.assertIn('id.hasPrefix("server:")', route)
        self.assertIn("RoamPassportRecordView(reader: session.roamPassportHistoryReader, sessionID:", route)
        self.assertIn("RoamHistoryDetailView(reader: session.roamExperienceReader, timestamp: ts)", route)
        self.assertIn('static func recordPath(_ id: String) -> String { "roam-record/" + id }',
                      code("CheinUI/Sources/L04Passport/L04Chrome.swift"))

    def test_qa_151_closing_the_post_composer_closes_one_level(self):
        close = block(code("CheinUI/Sources/L06Messages/PostComposeSheet.swift"), "private func closeComposer()")
        branches = re.search(r"if session\.stack\.count > 1 \{\s*session\.back\(\)\s*\} else if isPresented \{\s*dismiss\(\)\s*\} else \{\s*session\.back\(\)\s*\}", close)
        self.assertIsNotNone(branches, "QA-151: 取消 pops the club page under the composer too")
        self.assertNotRegex(close, r"dismiss\(\)\s*\n\s*session\.back\(\)")

    def test_qa_181_leaving_a_chat_brings_the_dock_back(self):
        for name in ("App/ClubChatEntryView.swift", "App/MessagingHistoryView.swift"):
            text = code(name)
            self.assertIn(".cheinHidesDockWhileVisible()", text)
            self.assertNotIn("CheinHidesDock.self, value: true", text, f"QA-181: {name} hides the dock for good")
        rule = block(code("CheinUI/Sources/CheinRoute/CheinDockVisibility.swift"), "public func cheinHidesDockWhileVisible() -> some View")
        self.assertTrue(rule.strip())

    def test_qa_217_video_bounty_stays_closed_in_v1(self):
        entry = code("App/MPParityDeepLinkEntry.swift")
        hidden = block(entry, "var hiddenInV1: Bool")
        self.assertIn("if case .videoBounty = self { return true }", hidden)
        self.assertIn("if let route = MPParityRoute(link: link), !route.hiddenInV1 {", entry,
                      "QA-217: a link opens the hidden video bounty")
        self.assertIn("!MPParityRoute.videoBounty(campaignKey: nil, topicID: nil).hiddenInV1", code("App/MPParityAccountLinks.swift"))


class LockedContentStaysLocked(unittest.TestCase):
    def test_qa_207_a_viewer_without_a_ticket_reads_only_unlocked_chapters(self):
        rule = block(code("Core/TopicContracts.swift"), "func chapterReadable(at index: Int) -> Bool")
        lines = [line.strip() for line in rule.splitlines()[1:-1] if line.strip()]
        self.assertEqual(lines, [
            "guard chapters.indices.contains(index) else { return false }",
            "if isSignUp { return true }",
            "if chapters[index].locked { return false }",
            "return !storyLocked || index < max(0, unlockedChapterCount ?? chapters.count)",
        ], "QA-207: the readable-chapter rule changed")
        whole = code("App/CheinDataL17TopicsLive.swift")
        at = whole.index("let chapters: [L17LiveChapter] = detail.chapters.enumerated().map { index, chapter in")
        live = whole[at:at + 1600]  # the topic detail's chapters (the public theme template has no ticket gate)
        self.assertIn("let readable: Bool = detail.chapterReadable(at: index)", live)
        self.assertIn('story: readable ? trimmed(chapter.description) : "",', live,
                      "QA-207: a locked chapter's story is shown without a ticket")
        self.assertIn("locked: !readable", live)
        self.assertNotRegex(live, r"story: trimmed\(chapter\.description\)")
        detail = code("App/TopicDetailView.swift")
        self.assertIn('if !trimmed.isEmpty, trimmed != "null", topic.chapterReadable(at: index - 1) {', detail)
        sections = code("App/TopicXcxSections.swift")
        self.assertEqual(sections.count("chapterReadable("), 2)
        self.assertNotRegex(sections, r"description: card\.description,")
        self.assertNotRegex(sections, r"description: chapter\.description\?\.trimmingCharacters\(in: \.whitespacesAndNewlines\),")

    def test_qa_475_a_menu_over_the_club_page_hides_the_join_button(self):
        club = code("CheinUI/Sources/L08Clubs/ClubDetail.swift")
        shown = block(club, "private var menuShown: Bool")
        self.assertIn("case .postMenu, .eventMenu, .holdPost, .holdEvent: return true", shown)
        self.assertIn(".opacity(menuShown ? 0 : 1)", club, "QA-475: the white join button shows through a glass menu")


class InboxReadIsAdmitted(unittest.TestCase):
    def test_qa_112_the_chat_mark_read_passes_the_production_guard(self):
        routes = code("App/ReviewedProductionRoutes.swift")
        read = block(routes, "static func acceptsInboxRead(_ request: URLRequest, baseURL: URL, token: String?) -> Bool")
        self.assertIn('appendingPathComponent("api/im/read")', read)
        self.assertIn('text.hasPrefix("conversation_id=")', read)
        self.assertIn("return String(id) == raw", read)
        form = block(routes, "enum ReviewedProductionFormMutationRoute")
        accepts = block(form, "static func accepts(_ request: URLRequest, baseURL: URL, token: String?) -> Bool")
        first = accepts.split("{", 1)[1].strip().splitlines()[0]
        self.assertEqual(first, "if acceptsInboxRead(request, baseURL: baseURL, token: token) { return true }",
                      "QA-112: mark-read is refused, unread badges never clear")


if __name__ == "__main__":
    unittest.main()
