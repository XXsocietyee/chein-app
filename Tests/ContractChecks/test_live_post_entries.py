import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
POST = ROOT / "CheinUI/Sources/L06Messages/PostViews.swift"


class LivePostEntryChecks(unittest.TestCase):
    def test_unwired_live_actions_are_hidden(self):
        """QA-128: repost, follow, comment like and comment reply are not shown on a live post."""
        text = POST.read_text(encoding="utf-8")
        self.assertIn("private var interactive: Bool { livePost == nil }", text)
        self.assertIn("if !item.mine && interactive {\n                        Button { toggleFollow() }", text)
        self.assertIn("if interactive {\n                Button { repost() }", text)
        self.assertIn("if interactive {\n                    HStack(spacing: 0) {\n                        Button { likeReply(reply.id) }", text)
        self.assertIn('if interactive { items.insert(L06MenuItem("回复", "Reply") { target(reply) }, at: 0) }', text)


if __name__ == "__main__":
    unittest.main()
