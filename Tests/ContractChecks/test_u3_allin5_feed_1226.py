"""feed-1226 (all-in 5): the 帖文 feed as the mini-program has it (pages/talent/list)."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
PAGE = "CheinUI/Sources/L01Frame/L01PostFeed.swift"
LIVE = "App/CheinDataL01FrameLive.swift"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class NextPagesTests(unittest.TestCase):
    """(1) next pages: the cursor goes out, a row never shows twice, a failed page keeps the rows and offers 重试."""

    def test_the_adapter_sends_the_community_cursor(self):
        src = read(LIVE)
        self.assertIn("final class L01FrameLive: L01FrameData, L01PostFeedData", src)
        lane = body(src, "private func readCommunityLane(")
        self.assertIn("cursor: feedCommunityCursor", lane)
        self.assertIn("feedCommunityCursor = page.nextCursor", lane)
        page = body(src, "func l01FeedPage(more: Bool)")
        self.assertIn("guard generation == feedGeneration", page)
        self.assertIn("rounds < 4", page)
        self.assertIn("feedLanes.take(L01FeedLanes.pageSize - taken.count)", page)

    def test_the_page_reads_more_and_keeps_rows_on_failure(self):
        src = read(PAGE)
        more = body(src, "private func loadMore() async {")
        self.assertIn("guard hasMore, !loadingMore, !reloading", more)
        self.assertIn("guard ticket == generation else { return }", more)
        self.assertIn("feedRows = Self.appending(page.rows, to: feedRows)", more)
        self.assertIn("moreFailed = true", more)
        self.assertNotIn("feedRows = []", more)
        footer = body(src, "private var moreFooter: some View {")
        self.assertIn('CheinCopy(zh: "重试", en: "Retry")', footer)
        self.assertIn(".task(id: feedRows.count) { await loadMore() }", footer)

    def test_lanes_never_give_a_row_twice(self):
        src = read(PAGE)
        fill = body(src, "public mutating func fill(")
        self.assertIn("seen.insert(row.id).inserted", fill)
        self.assertIn("hasMore && !rows.isEmpty", fill)
        row = body(src, "public var id: String {")
        self.assertIn('"club-r\\(repostID)"', row)
        self.assertIn('"club-" + post.id', row)


if __name__ == "__main__":
    unittest.main()
