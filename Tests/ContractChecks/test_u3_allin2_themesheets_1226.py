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


if __name__ == "__main__":
    unittest.main()
