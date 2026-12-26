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


class RepliesAfterTheFirstPage(unittest.TestCase):
    """post-detail read only page 1 of the comments and drew no way to the rest; MP square/detail reads the next page
    on reaching the bottom (`onReachBottom` → `getList(page_no + 1)`) and offers 重试 when it fails."""

    def test_the_page_reads_the_next_page_at_the_end(self):
        source = read(L06 + "PostViews.swift")
        footer = between(source, "private var replyPageFooter: some View {", "private func loadMoreReplies() {")
        self.assertIn(".onAppear { loadMoreReplies() }", footer)
        self.assertIn('CheinCopy(zh: "重试", en: "Retry"), action: { loadMoreReplies() }', footer)
        self.assertIn("ProgressView()", footer)
        self.assertIn("replyPageFooter", between(source, "private var replyList: some View {", "private var replyPageFooter"))

    def test_one_read_at_a_time_and_none_for_an_old_list(self):
        body = between(read(L06 + "PostViews.swift"), "private func loadMoreReplies() {", "static func nextReplies(")
        self.assertIn("!replyPageLoading", body)
        self.assertIn("guard liveID == id, token == replyPageToken else { return }", body)
        # A failed page keeps the rows.
        failed = between(body, "guard let read else {", "}")
        self.assertIn("replyPageFailed = true", failed)
        self.assertNotIn("replies =", failed)
        self.assertIn("replies.append(contentsOf: rows)", body)

    def test_a_new_read_starts_the_paging_again(self):
        body = between(read(L06 + "PostViews.swift"), "private func loadLive(_ id: Int, keepShown: Bool = false) async {",
                       "private static func makeLivePost(")
        self.assertIn("replyPageToken += 1", body)
        self.assertIn("replyNextPage = Self.firstNextPage(total: detail.post.comments, firstPage: detail.comments.count)", body)

    def test_the_host_reads_with_the_first_pages_rules(self):
        source = read("App/CheinDataCommunityLive.swift")
        body = between(source, "extension CheinCommunityLive: L06PostReplyPaging {", "private static func commentReader(")
        self.assertIn("reader.squareComments(route: route, pageNumber: page)", body)
        self.assertIn('guard comment.lifecycle != "DELETED" else { continue }', body)
        self.assertIn('guard comment.approvalState == "VISIBLE" || comment.memberID == viewer else { continue }', body)
        self.assertIn("hasMore: read.hasMore", body)
        self.assertIn("session.makeProfileFavoriteDetailReader(selection)", source)

    def test_deleting_an_own_comment_finds_it_on_a_later_page(self):
        source = read("App/CheinDataCommunityLive.swift")
        delete = between(source, "func deleteComment(postID: Int, commentID: Int, legacy: Bool)", "func delete(postID: Int)")
        self.assertIn("Self.findComment(commentID, route: route, reader: session.squareReader)", delete)
        self.assertNotIn("pageNumber: 1)", delete)
        find = between(source, "private static func findComment(", "private func send(")
        self.assertIn("guard page.hasMore else { return nil }", find)


class NoDeleteForAnOwnOldSquarePost(unittest.TestCase):
    """post-detail ⋯ on one's own old-square post (`generation=legacy`, from the Square feed) offered 删除, but
    `CheinCommunityLive.delete` reads and deletes the versioned community post, so it could only fail. The old square's
    `api/creativesquare/delete` is not in `ReleaseReviewedRouteAdmission`, so the entry is not drawn there."""

    def test_the_entry_follows_the_generation(self):
        source = read(L06 + "PostViews.swift")
        rule = between(source, "private var offersPostDelete: Bool {", "}")
        self.assertIn('livePost == nil || context["generation"] != "legacy"', rule)
        menu = between(source, "private func navMore() {", "if livePost != nil {\n            stageMenu(nil, items: [")
        self.assertIn("offersPostDelete ? deleteItem : nil", menu)
        self.assertIn("deleteLive(liveID)", menu)

    def test_the_host_still_deletes_only_versioned_posts(self):
        delete = between(read("App/CheinDataCommunityLive.swift"), "func delete(postID: Int) async -> CheinSafetyResult {",
                         "private func settleUnknownDelete(")
        self.assertIn("generation: .communityV1", delete)
        self.assertNotIn("api/creativesquare/delete", read("Core/ReleaseReviewedRouteAdmission.swift"))


if __name__ == "__main__":
    unittest.main()
