"""ui-3 all-in 10, posts (12-26): faults found behind taps and states on post-detail and post-compose.

One test class per repair; each fails when that fault comes back.
"""
import os
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L06 = "CheinUI/Sources/L06Messages/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class SheetsFromMenuRowsWaitForTheMenu(unittest.TestCase):
    """post-detail ⋯ / hold menu: 分享, 编辑 and 引用 present a system sheet; presented while the action sheet is still
    closing, UIKit drops it and the tap does nothing (QA-575). Both wait for `CheinSystemPopupGate.closed()`."""

    def test_share_waits_for_a_closing_menu(self):
        body = between(read(L06 + "PostViews.swift"), "private func stageShare() {", "private func presentShare() {")
        self.assertIn("if CheinSystemPopupGate.isBusy {", body)
        self.assertIn("await CheinSystemPopupGate.closed()", body)
        self.assertLess(body.index("await CheinSystemPopupGate.closed()"), body.index("presentShare()"))
        present = between(read(L06 + "PostViews.swift"), "private func presentShare() {", "session.bump(.light)")
        self.assertIn("liveSharing = true", present)
        self.assertIn("showShare = true", present)

    def test_editor_waits_for_a_closing_menu(self):
        body = between(read(L06 + "PostViews.swift"), "private func open(_ id: String, context: [String: String]? = nil) {",
                       "session.go(CheinLink.to(id), context: context)")
        self.assertIn("if CheinSystemPopupGate.isBusy {", body)
        waits = body.index("await CheinSystemPopupGate.closed()")
        self.assertLess(waits, body.index("editor = L06EditorRequest(params: context ?? [:])"))

    def test_menu_rows_still_use_these_paths(self):
        source = read(L06 + "PostViews.swift")
        self.assertIn('L06MenuItem("编辑", "Edit") { open("post-compose", context: ["edit": postID]) }', source)
        self.assertIn('L06MenuItem("分享", "Share", action: { stageShare() })', source)


if __name__ == "__main__":
    unittest.main()
