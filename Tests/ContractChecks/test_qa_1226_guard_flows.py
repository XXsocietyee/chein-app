"""QA-1226 regression guards, group 2: flows that could not be finished (sign-in, publish, play, chat, report).

Swift comments are removed before each check, so a comment that still names a repair cannot keep a guard green.
The undo used to prove each guard is in docs/qa/qa_1226_guard_proofs.py.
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


def swift_strings(array_body):
    return re.findall(r'"((?:[^"\\]|\\.)*)"', array_body)


def string_array(text, name):
    """The string literals of `static let <name>: [String] = [ ... ]` or `Set<String> = [ ... ]`."""
    match = re.search(rf"static let {name}: (?:\[String\]|Set<String>) = \[(.*?)\n\s*\]", text, flags=re.S)
    if match is None:
        raise AssertionError(f"{name} is gone")
    return swift_strings(match.group(1))


PUBLISH = "CheinUI/Sources/L18Publish/PublishActivityScreen.swift"
PLAY = "App/PlayExperienceView.swift"


class SignInAndRestore(unittest.TestCase):
    def test_qa_197_the_home_waits_for_the_session_instead_of_failing(self):
        live = code("App/CheinDataL01FrameLive.swift")
        for name in ("func l01HomeSection(_ section: L01HomeSection, city: String?) async", "func l01HomeFeed(activities: Bool, page: Int) async"):
            body = block(live, name)
            self.assertIn("if session?.restorationFinished == false { return .loading }", body, f"QA-197: {name}")
            self.assertLess(body.index("restorationFinished == false"), body.index("homeFeedReader"),
                            f"QA-197: {name} reads before the session has restored")
            self.assertIn("homeLoadIsCancelled(error) ? .loading : .failed", body)
        cancelled = block(live, "static func homeLoadIsCancelled(_ error: Error) -> Bool")
        self.assertIn("error is CancellationError", cancelled)
        self.assertIn(".cancelled", cancelled)

    def test_qa_205_only_a_locked_keychain_keeps_the_restore_alert(self):
        policy = block(code("App/SessionRestorationRetrySection.swift"), "enum SessionRestorationRetryPolicy")
        unreadable = block(policy, "static func isUnreadableKeychainAtLaunch(_ error: Error) -> Bool")
        self.assertIn("return status != errSecInteractionNotAllowed", unreadable)
        permits = block(policy, "static func permits(_ error: Error) -> Bool")
        self.assertIn("return status == errSecInteractionNotAllowed", permits,
                      "QA-205: every keychain status offers 重试 again, also -34018 with no session")
        restore = code("App/AppSession.swift").split("let restored=try await accountSessionService.currentAccount(token:saved")[1]
        failure = restore.split("} catch {")[1]
        self.assertLess(failure.index("isUnreadableKeychainAtLaunch(error) { return }"),
                        failure.index("if error as? APIError == .unauthorized"))

    def test_qa_230_a_guest_reader_is_signed_out_not_unconfigured(self):
        session = code("App/AppSession.swift")
        self.assertRegex(session, r"return MessagingSessionReader\(service: account == nil \? messagingService : nil, currentSession: \{ nil \}\)",
                         "QA-230: a guest sees 消息暂不可用 instead of 登录后查看消息")

    def test_qa_212_213_214_a_guest_is_asked_to_sign_in(self):
        club = code("App/ClubHomeView.swift")
        self.assertRegex(club, r"ClubReadScreen\(reader: reader, accessibilityPrefix: \"club\.home\", requiresSignIn: true",
                         "QA-212: 我的俱乐部 shows 俱乐部列表加载失败 to a guest")
        square = code("App/SquareBrowserView.swift")
        closed = re.search(r"private var communityClosed: Bool \{(.*?)\n\s*\}", square, flags=re.S)
        self.assertIsNotNone(closed)
        self.assertIn("(communityGate != nil || reader.isSignedIn)", closed.group(1),
                      "QA-213: an unread gate reads as 社区暂未开放 for a guest")
        page = code("App/MPReviewedPageScreen.swift")
        pages = set(string_array(page, "guestSignInPages"))
        for editor in ("pages/publish/fabu/index", "pages/publish/activity/index", "pages/club/create/index", "pages/club/edit/index"):
            self.assertIn(editor, pages, f"QA-214: a guest opens {editor}")
        self.assertIn("!signedIn && guestSignInPages.contains(page)", page)
        self.assertIn("Self.showsGuestGate(page: page, signedIn: session.account != nil)", page)


class PublishAnEvent(unittest.TestCase):
    def test_qa_486_editing_an_event_skips_the_new_event_precheck(self):
        page = code(PUBLISH)
        start = page.index('live = "checking"')
        load = page[start:page.index("applyAccess(.allowed)", start) + len("applyAccess(.allowed)")]
        gate = re.search(r"if !isEdit \{\s*let access = await data\.l18ActivityAccess\(\)\s*guard access == \.allowed else \{ return applyAccess\(access\) \}\s*\}", load)
        self.assertIsNotNone(gate, "QA-486: a host at the event limit can no longer edit an event")
        self.assertEqual(load.count("l18ActivityAccess()"), 1)
        self.assertTrue(load.rstrip().endswith("applyAccess(.allowed)"))
        limit = block(page, "private static func eventLimit(_ reason: String?) -> String?")
        self.assertIn('reason.contains("数量上限")', limit)
        refusal = page.split("if let limit = Self.eventLimit(denyReason) {")[1].split("} else {")[0]
        self.assertIn('pushPage("my-projects")', refusal, "QA-486: the event limit sends the host to 申请成为主理人")

    def test_qa_466_the_ticket_step_has_done_and_no_publish_over_the_keyboard(self):
        page = code(PUBLISH)
        self.assertIn("if !(index == 2 && pad.wrappedValue != nil) { stepDock(index, pad) }", page,
                      "QA-466: 发布 rides up over the ticket form")
        keyboard = page.split("ToolbarItemGroup(placement: .keyboard) {")[1][:400]
        self.assertIn("pad.wrappedValue = nil", keyboard)
        self.assertIn("resignFirstResponder", keyboard)
        dock = block(page, "private func stepDock(_ index: Int, _ pad: FocusState<Field?>.Binding)")
        button = dock.split("CheinButton(")[1][:400]
        self.assertLess(button.index("pad.wrappedValue = nil"), button.index("submit()"))

    def test_qa_474_a_publish_page_from_a_link_has_one_way_out(self):
        landing = code("App/NativeEntryLandingView.swift")
        self.assertIn(".onPreferenceChange(NativeEntryPageLeaves.self) { pageLeaves = $0 }", landing)
        toolbar = landing.split(".onPreferenceChange(NativeEntryPageLeaves.self)")[1][:300]
        self.assertRegex(toolbar, r"if !pageLeaves \{ ToolbarItem\(placement: \.cancellationAction\)",
                         "QA-474: the linked publish page shows ✕ beside its own 取消")
        chrome = code("App/SessionPublishingModesView.swift")
        self.assertRegex(chrome, r"CheinRoutedPage\(id: CheinSessionPage\.activityPublishShown \? \"publish-activity\" : \"publish-topic\"\)[^\n]*\n\s*\.preference\(key: NativeEntryPageLeaves\.self, value: true\)")


class PlayARun(unittest.TestCase):
    def test_qa_455_story_routes_never_wait_for_a_title_card(self):
        card = block(code(PLAY), "private func presentTitleCardIfNeeded(_ topicID: Int?)")
        guard = card.split("else { return }")[0]
        self.assertIn("!NativeR2Flags.storyFlow", guard, "QA-455: on a story route the run panel stays hidden all run")

    def test_qa_457_the_result_follows_the_last_stop_opened_from_the_map(self):
        play = code(PLAY)
        finish = play.split("finishShownFor = model.identity")[1][:500]
        self.assertIn("guard showRouteMap else { finishScreen = true; return }", finish)
        self.assertLess(finish.index("showRouteMap = false"), finish.index("Task.sleep"))
        self.assertIn("if model.identity == finished { finishScreen = true }", finish,
                      "QA-457: the result cover is raised under the route map")

    def test_qa_450_a_wrong_answer_stands_beside_submit_without_the_recovery_row(self):
        play = code(PLAY)
        wrong = block(play, "private var wrongAnswer: PlayCommandRefusal?")
        self.assertIn("refusal.answerWrong", wrong)
        self.assertIn("failedID == nodeID", wrong)
        self.assertRegex(play, r"if wrongAnswer == nil,[^\n]*let state = model\.submitRecovery, state\.nodeID == nodeID",
                         "QA-450: a wrong answer shows the send-failed recovery row")
        self.assertRegex(play, r"let rejectionText = rejectionText \?\? wrongAnswer\.map")
        self.assertRegex(play, r"if wrongAnswer != nil[^\n]*, !unsynced, outcomeState != \.submitting \{ return false \}")


class ClubChatAndReports(unittest.TestCase):
    def test_qa_057_191_open_channel_goes_to_the_live_group_chat_for_members(self):
        club = code("CheinUI/Sources/L08Clubs/ClubDetail.swift")
        channel = block(club, "private func openChannel()")
        sample, live = channel.split("guard role.joined else", 1)
        self.assertIn("guard let live else", sample)
        self.assertNotIn('go("channel"', live, "QA-057: a live club opens the sample channel")
        self.assertIn("加入后可进入频道", live)
        self.assertIn("clubConversationID(clubID: clubID)", live)
        # The sample channel lane is reached only from the sample branch of openChannel(), never from a button directly.
        self.assertEqual(club.count('go("channel"'), sample.count('go("channel"'),
                         "QA-057: a 进入频道 control skips openChannel() and opens the sample channel")
        self.assertGreaterEqual(club.count("openChannel()") - 1, 3)
        admitted = string_array(code("Core/ReleaseReviewedRouteAdmission.swift"), "signedInRawRoutes")
        self.assertIn("POST /api/club/chat", admitted, "QA-191: the group chat route is refused")

    def test_qa_165_no_report_reason_is_chosen_for_the_reporter(self):
        sheet = block(code("App/UGCSafetyComponents.swift"), "struct UGCReportSheet: View")
        self.assertNotRegex(sheet, r"selectedReason = [^\n]*reasons\.first", "QA-165: the first reason is preselected")
        self.assertRegex(sheet, r"if let picked = selectedReason, !loaded\.reasons\.contains\(picked\) \{\s*selectedReason = nil")
        self.assertIn(".disabled(submitting || selectedReason == nil)", sheet)
        admitted = string_array(code("Core/ReleaseReviewedRouteAdmission.swift"), "signedInRawRoutes")
        self.assertIn("POST /api/community-trust/reports/submit", admitted, "QA-165: 提交举报 is refused")


if __name__ == "__main__":
    unittest.main()
