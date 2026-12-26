import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def body_between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


class TemplateCopyDraftSender(unittest.TestCase):
    """GATE E2: 复制为新模板 sent `POST api/template/draft` over the general transport, which refuses it in Release."""

    def setUp(self):
        self.src = read("App/CheinDataL17TopicsLive.swift")
        self.copy = body_between(self.src, "func l17CopyTemplate(id: Int)", "func l17Theme(id: Int)")

    def test_the_draft_goes_through_the_template_write_sender(self):
        self.assertIn("templateAuthoringOriginalSubmitApproval(context)", self.copy)
        self.assertIn("makeL18TemplateWriteSend(context: context, approval: approval,", self.copy)
        self.assertIn("path: TemplateAdoptionService.templateDraftPath", self.copy)
        self.assertNotIn("session.playerCapabilityClient()", self.copy)

    def test_without_the_sender_nothing_is_sent(self):
        guard = body_between(self.copy, "guard let session", "let transport")
        self.assertIn("else { return .sourceUnavailable }", guard)

    def test_only_the_draft_path_reaches_the_sender(self):
        transport = body_between(self.src, "struct L17TemplateCopyTransport: HTTPTransport {", "enum L17TemplateCopy {")
        self.assertIn('if path.hasSuffix("/" + draftPath) {', transport)
        self.assertIn("return try await draftSend(request)", transport)
        self.assertIn("return try await reads.send(request)", transport)


class OwnTemplateOneWriteAtATime(unittest.TestCase):
    """LATE L17-3: while 下架 / 删除 / a copy of my own template runs, ⋯ and 重新上架 opened again and their confirm did nothing."""

    def setUp(self):
        self.src = read("CheinUI/Sources/L17Topics/Templates.swift")

    def test_busy_covers_writes_and_copies(self):
        self.assertIn("private var ownBusy: Bool { ownWriting || copying }", self.src)
        copy = body_between(self.src, "private func copyOwn() {", "nonisolated static func copyFailure")
        self.assertIn("guard !ownBusy,", copy)
        write = body_between(self.src, "private func ownWrite(", "private var effectiveSize")
        self.assertIn("guard !ownBusy,", write)
        self.assertIn("defer { ownWriting = false }", write)

    def test_the_menu_and_the_relist_link_wait(self):
        nav = body_between(self.src, "private var navRight: some View {", "} else {")
        self.assertIn(".cheinMenuSource()", nav)
        self.assertIn(".disabled(ownBusy)", nav)
        status = body_between(self.src, "private var statusLine: some View {", 'session.pageState == "rejected"')
        self.assertIn(".disabled(ownBusy)", status)


class GiftRefusalNamesNoCause(unittest.TestCase):
    """#1354: every refused code read 兑换码无效或已使用 and every refused gift 礼品领取码已过期, whatever the server said."""

    def setUp(self):
        self.gift = read("CheinUI/Sources/L12Passes/GiftScreen.swift")
        self.copy = read("CheinUI/Sources/L12Passes/Copy.swift")

    def test_the_neutral_lines_exist(self):
        self.assertIn('static let codeRefused = CheinCopy(zh: "兑换未成功", en: "Couldn\'t redeem this code")', self.copy)
        self.assertIn('static let giftRefused = CheinCopy(zh: "礼品当前不可领取", en: "This gift can\'t be claimed right now")', self.copy)

    def test_a_refusal_uses_them_with_or_without_a_sentence(self):
        failed = body_between(self.gift, "case .failed(let reason):", "case .unknown:")
        self.assertIn("L12Live.reason(reason, fallback: codeMode ? L12Copy.codeRefused : L12Copy.giftRefused)", failed)
        self.assertIn("liveHeadline = refusal", failed)
        self.assertIn("session.report(refusal, lang: lang, haptic: .error)", failed)
        self.assertNotIn("codeBad", failed)
        self.assertNotIn("giftExpired", failed)
        self.assertNotIn("if let reason", failed)


class PollVoteWithoutAnyAnswerStaysNotConfirmed(unittest.TestCase):
    """#1343: a vote or end without an answer whose read-back failed too was called 投票没有成功，请重试."""

    def setUp(self):
        self.src = read("App/CheinDataL06MessagesLive.swift")

    def test_vote_and_end_remember_an_unanswered_write_before_the_read(self):
        for start, end in (("func vote(optionID: Int, messageID: Int, conversationID id: Int)", "func closePoll(messageID: Int"),
                           ("func closePoll(messageID: Int, conversationID id: Int)", "func createPoll(question:")):
            fn = body_between(self.src, start, end)
            self.assertLess(fn.index("let unanswered: Bool = owner.visiblePhase == .unknown"), fn.index("await owner.refresh("))
            self.assertLess(fn.index("await owner.refresh("),
                            fn.index("notePollRead(owner, unanswered: unanswered, messageID: messageID, conversationID: id)"))

    def test_only_a_failed_read_keeps_it_and_an_answered_read_ends_it(self):
        note = body_between(self.src, "private func notePollRead(", "func vote(optionID:")
        self.assertIn("case .failed, .loading:", note)
        self.assertIn("if unanswered { unansweredPolls.insert(pollKey) }", note)
        self.assertIn("unansweredPolls.remove(pollKey)", note)
        read_fn = body_between(self.src, "func poll(messageID: Int, conversationID id: Int) async", "private func notePollRead(")
        self.assertIn("notePollRead(owner, unanswered: false,", read_fn)

    def test_the_page_hears_not_confirmed_and_an_account_change_forgets_it(self):
        ask = body_between(self.src, "func pollNotConfirmed(messageID: Int, conversationID id: Int) -> Bool {", "func pollRefusal(")
        self.assertIn('owner.visiblePhase == .unknown || unansweredPolls.contains("\\(id):\\(messageID)")', ask)
        sync = body_between(self.src, "private func sync() {", "private func still(")
        self.assertIn("unansweredPolls = []", sync)


class ThemeUseCode500IsARefusal(unittest.TestCase):
    """#1361: `use` kept envelope code 500 as unknown, but the server refuses with AjaxResult.error (code 500, HTTP 200)."""

    def setUp(self):
        self.src = read("Core/TopicTemplateAdoption.swift")

    def test_only_an_unproven_fault_stays_unknown(self):
        use = body_between(self.src, "public func use(_ request: TopicTemplateUseRequest)", "public func status(topicId:")
        self.assertIn("if response.code >= 500, !Self.isClearUseRefusal(status: response.status, data: response.data) { return .unknown }", use)
        self.assertIn('return .failed(message: response.msg ?? "")', use)

    def test_the_refusal_test_reads_the_exception_handler_marks(self):
        check = body_between(self.src, "static func isClearUseRefusal(status: Int, data: Data) -> Bool {", "\n    }\n")
        self.assertIn("guard (200..<300).contains(status),", check)
        self.assertIn('object["retryable"] as? Bool, retryable { return false }', check)
        self.assertIn('["INTERNAL_ERROR", "UPSTREAM_UNAVAILABLE"].contains(errorCode) { return false }', check)

    def test_core_tests_pin_both_sides(self):
        tests = read("Tests/CoreTests/K60TemplateAuthoringContractTests.swift")
        self.assertIn("func testTopicTemplateUseCode500RefusalIsFailedWithItsSentence()", tests)
        self.assertIn("func testTopicTemplateUseFaultsWithoutAProvenRefusalStayUnknown()", tests)


class ThemeUseForgetsADeletedDraft(unittest.TestCase):
    """#1361: 用这个模板 kept the made copy per account and theme, so after 删除 of that draft it opened a draft that is gone."""

    def setUp(self):
        self.src = read("App/CheinDataL17TopicsLive.swift")

    def test_a_deleted_topic_draft_drops_its_kept_copy(self):
        action = body_between(self.src, "func l17ProjectAction(_ action: L17LiveProjectAction)", "// MARK: topics")
        done = body_between(action, "case .done:", "case .failed(let message):")
        self.assertIn("if case .delete(let kind, let id) = action, kind == MyProjectBiz.topic.rawValue { forgetThemeUses(ofDraft: id) }", done)
        forget = body_between(self.src, "private func forgetThemeUses(ofDraft topicID: Int) {", "func l17UseTheme(id: Int)")
        self.assertIn("where model.copiedReceipt?.topicId == topicID", forget)
        self.assertIn("themeUses[key] = nil", forget)


class ThemeHistoryReadsPassTheAppGate(unittest.TestCase):
    """GATE E1: GET api/play/theme/history and api/play/theme/card were refused by guardedSend, so 游玩记录 never showed."""

    def setUp(self):
        self.root = read("App/AppCompositionRoot.swift")
        self.route = body_between(read("App/CheinDataL17TopicsLive.swift"), "enum ReviewedThemeHistoryReadRoute {", "/// 复制为新模板: the draft write")

    def test_the_route_is_exact(self):
        self.assertIn('static let historyPath = "api/play/theme/history"', self.route)
        self.assertIn('static let cardPath = "api/play/theme/card"', self.route)
        self.assertIn('request.httpMethod == "GET", request.httpBody == nil, request.httpBodyStream == nil', self.route)
        self.assertIn('request.value(forHTTPHeaderField: "Authorization")?.utf8.elementsEqual(token.utf8) == true', self.route)
        self.assertIn('return names == ["topicId", "limit"] || names == ["topicId", "limit", "beforeSessionId"]', self.route)
        self.assertIn('return names == ["sessionId"]', self.route)
        self.assertNotIn("hasPrefix(", self.route)

    def test_both_gates_of_guarded_send_admit_it_signed_in(self):
        self.assertIn('rewardPledgeOperation != nil || ReviewedThemeHistoryReadRoute.accepts(request, baseURL: api.baseURL, token: request.value(forHTTPHeaderField: "Authorization")) || url.query == nil ||', self.root)
        branch = body_between(self.root, "} else if ReviewedThemeHistoryReadRoute.accepts(request, baseURL: api.baseURL, token: captured.token) {",
                              "} else if let orientOfficial")
        self.assertIn("deployment.productionGatesEnabled, deployment.playerWritesEnabled, deployment.regional.market == .china", branch)
        self.assertIn("captured.isSignedInContentViewer else { throw APIError.notConfigured }", branch)

    def test_core_admits_both_reads(self):
        core = read("Core/ChinaReviewedRouteCapability.swift")
        self.assertIn('"/api/play/theme/card": .liveInProduction,', core)
        self.assertIn('"/api/play/theme/history": .liveInProduction,', core)

    def test_the_root_stays_under_its_line_ceiling(self):
        self.assertLessEqual(len(self.root.splitlines()), 4184)


if __name__ == "__main__":
    unittest.main()
