"""ui-3 all-in 2, themesheets (12-26): topic-detail sheets and topic-preview, behind taps and states.

One test class per repair; each fails when that fault comes back.
"""
import os
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L17 = "CheinUI/Sources/L17Topics/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class TopicReportKeepsTheRule(unittest.TestCase):
    """topic-detail 举报: the server's sentence only on the Chinese page, our line for no answer, no 暂时还不能 line."""

    def setUp(self):
        self.src = read(L17 + "Topics.swift")

    def test_no_not_available_line(self):
        self.assertNotIn("这里暂时还不能举报", self.src)
        self.assertNotIn("Reporting isn't available here yet", self.src)

    def test_report_is_drawn_only_where_it_sends(self):
        self.assertIn("private var reportOpen: Bool { !liveMode || (L17Live.serverID(topicID) != nil && CheinSafety.data != nil) }", self.src)
        self.assertIn('if reportOpen { items.append(L17MenuItem(id: "tdt-report"', self.src)
        self.assertIn("if reportOpen {\n                Button(action: { session.present(.menu(reportMenu(page: true))) })", self.src)

    def test_result_text(self):
        body = between(self.src, "private func reportTopic(_ reason: String) {", "private func reportMenu(")
        self.assertNotIn("failureText", body)
        self.assertIn("session.report(L17TdReportText.of(result))", body)
        self.assertIn('if result == .signedOut { return session.go(CheinLink.to("login")) }', body)
        text = between(self.src, "enum L17TdReportText {", "fileprivate func l17TdYuan(")
        self.assertIn("case .unconfirmed: return unconfirmed", text)
        self.assertIn("L17Reason.words(message, else: refused)", text)
        self.assertIn("return CheinCopy(zh: words.zh, en: refused.en)", text)


class ThemeUseCopiesOnTheServer(unittest.TestCase):
    """topic-preview / topic-template-detail 用这个模板: live, `api/template/topic-template/use` makes the draft and
    publish-topic opens it by `topicId`; before, `fromTemplate` went to a publish form that never reads it."""

    def test_pages_send_the_copy_first(self):
        for name in ("TemplatesFidPreview.swift", "Templates.swift"):
            src = read(L17 + name)
            body = between(src, "private func useTemplate() {", "\n    }\n")
            self.assertIn("await provider.l17UseTheme(id: id)", body, name)
            self.assertIn("guard !copying else { return }", body, name)
            self.assertIn("guard onScreen else { return }", body, name)
            self.assertIn('case .open(let params): session.go("publish-topic", params: params)', body, name)
            self.assertTrue("if L17ThemeUse.shows(live: liveMode) {" in src or "hasDock: L17ThemeUse.shows(live: liveMode)" in src, name)
            self.assertIn(".disabled(copying)", src, name)

    def test_step_rules(self):
        kit = between(read(L17 + "TemplatesFidKit.swift"), "enum L17ThemeUse {", "\n}\n")
        self.assertIn('case .copied(let topicID): return .open(["topicId": String(topicID)])', kit)
        self.assertIn("case .unconfirmed: return .say(unconfirmed)", kit)
        self.assertIn("return .say(CheinCopy(zh: words.zh, en: refused.en))", kit)

    def test_app_reuses_the_one_copy_model(self):
        app = read("App/CheinDataL17TopicsLive.swift")
        body = between(app, "func l17UseTheme(id: Int) async -> L17ThemeUseResult {", "enum L17ThemeUseMapping {")
        self.assertIn("guard let session, let account = session.account, l17SignedIn else { return .signIn }", body)
        self.assertIn("themeUses[key] ?? TopicTemplateUseModel(writer: TopicTemplateUseFactory.makeUser(), readOnly: false)", body)
        self.assertIn("guard model.state != .using else { return .busy }", body)
        self.assertIn('routes: ["/api/template/topic-template/use"]', body)
        mapping = between(app, "enum L17ThemeUseMapping {", "@MainActor enum L17TopicsLiveRegistration")
        self.assertIn("case .unknown, .idle: return .unconfirmed", mapping)
        self.assertIn("case .copied(let receipt): return .copied(topicID: receipt.topicId)", mapping)


class PrepSheetScrollsAtLargestText(unittest.TestCase):
    """topic-detail 开局前准备 (a live bought ticket's prep row): at AX5 the three checks pushed 开始游玩 off the sheet."""

    def test_sheet_scrolls_and_hours_stack(self):
        sheet = between(read(L17 + "Topics.swift"), "struct L17PrepSheet: View {", "    private func start() {")
        self.assertIn("        ScrollView {\n            VStack(alignment: .leading, spacing: 0) {", sheet)
        self.assertIn(".scrollBounceBehavior(.basedOnSize)", sheet)
        self.assertIn("typeSize.isAccessibilitySize\n            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))", sheet)
        self.assertIn("hoursLayout {", sheet)
        # The start button is still in the scrolled content, after the checks.
        self.assertLess(sheet.index("ForEach(items.indices"), sheet.index('CheinCapsuleButton(L17Copy("开始游玩"'))


if __name__ == "__main__":
    unittest.main()
