"""posts (all-in 13, 12-26): post-detail picture viewer zoom, keyboard, English."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
KIT = "CheinUI/Sources/L06Messages/PostKit.swift"


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


class ViewerZoomTests(unittest.TestCase):
    """A double tap zooms on the tapped point; a drag on a zoomed photo moves on from where it rests."""

    def setUp(self):
        self.src = read(KIT)
        self.viewer = self.src[self.src.index("struct L06PostViewer: View {"):]

    def test_double_tap_reads_the_tapped_point(self):
        self.assertIn("onTapGesture(count: 2, coordinateSpace: .named(L06ViewerZoom.space)) { location in", self.viewer)
        self.assertIn("L06ViewerZoom.pan(toward: toward, zoom: next, stage: stageSize(width))", self.viewer)
        self.assertNotIn("zoom = zoom > 1 ? 1 : 2", self.viewer)
        self.assertIn(".coordinateSpace(.named(L06ViewerZoom.space))", self.viewer)

    def test_pan_accumulates_and_is_held_in_the_photo(self):
        self.assertNotIn("pan = value.translation\n", self.viewer)
        self.assertIn("panBase.width + value.translation.width", self.viewer)
        self.assertIn("panBase = pan", self.viewer)
        clamp = body(self.src, "static func clamp(")
        self.assertIn("guard zoom > 1 else { return .zero }", clamp)
        self.assertIn("photo.width * zoom - stage.width", clamp)
        self.assertIn("photo.height * zoom - stage.height", clamp)

    def test_single_tap_still_closes_after_the_double_tap(self):
        double = self.viewer.index("onTapGesture(count: 2")
        single = self.viewer.index(".onTapGesture { dismiss() }")
        self.assertLess(double, single)


class LiveTopicTests(unittest.TestCase):
    """A live post without a club or theme names none: no invented 城市漫游 row or caption."""

    def setUp(self):
        self.src = read("CheinUI/Sources/L06Messages/PostViews.swift")

    def test_fallback_only_for_the_sample_post(self):
        shown = body(self.src, "private var shownTopic: CheinCopy? {")
        self.assertIn("if !post.topic.zh.isEmpty { return post.topic }", shown)
        self.assertIn('return livePost == nil ? CheinCopy(zh: "城市漫游", en: "City Roam") : nil', shown)

    def test_row_and_caption_follow_the_shown_topic(self):
        self.assertIn("if let topic = shownTopic { topicRow(topic) }", self.src)
        self.assertIn("private func topicRow(_ topic: CheinCopy) -> some View {", self.src)
        self.assertNotIn('item.topic.zh.isEmpty ? CheinCopy(zh: "城市漫游"', self.src)
        self.assertNotIn('post.topic.zh.isEmpty ? CheinCopy(zh: "城市漫游"', self.src)


class RereadKeepsThePostTests(unittest.TestCase):
    """After a sent comment, or a retry of the replies alone, a failed re-read never swaps the post for the error page."""

    def setUp(self):
        self.src = read("CheinUI/Sources/L06Messages/PostViews.swift")

    def test_comment_reread_keeps_the_post(self):
        text = body(self.src, "private func commentLive(")
        self.assertIn("await loadLive(id, keepShown: true)", text)
        self.assertNotIn("await loadLive(id)\n", text)

    def test_reply_retry_keeps_the_post(self):
        text = body(self.src, "private func retryReplies(")
        self.assertIn("await loadLive(liveID, keepShown: true)", text)


if __name__ == "__main__":
    unittest.main()
