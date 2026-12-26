"""allin2-08 (12-26): faults a real player met on 首页 and 我的, held at the source."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
FRAME = ROOT / "CheinUI/Sources/L01Frame"


def frame(name):
    return (FRAME / name).read_text(encoding="utf-8")


def part(text, start, end):
    return text[text.index(start):text.index(end, text.index(start))]


class AllinHomeSecondPass(unittest.TestCase):
    def test_own_posts_stay_when_the_read_after_the_composer_fails(self):
        load = part(frame("L01MeLive.swift"), "private func loadPosts() async {", "private func loadMorePosts()")
        keep = load.index("if L01PullKeep.keepsShown(ownPosts, after: result) {")
        self.assertIn("session.toast(L01PullKeep.refreshFailed)\n            return", load[keep:])
        self.assertLess(keep, load.index("ownPosts = result"))
        # A failed read is not the read of this revision: the next visit of the tab asks again.
        self.assertLess(load.index("isFailed(result) else { return }"), load.index("ownPostsRevision = revision"))

    def test_a_pull_says_when_the_own_posts_failed(self):
        pull = part(frame("L01MeLive.swift"), "private func refresh() async -> Bool {", "private func loadPosts()")
        self.assertIn("case .failed: return false", pull)

    def test_a_tab_never_spins_without_a_read(self):
        feed = part(frame("L01HomeA1.swift"), "private func refreshFeed(", "func retryFeed(")
        self.assertIn("if !feedRead[tab] { feedFailed[tab] = true }\n            return", feed)
        self.assertNotIn("generation", feed)


if __name__ == "__main__":
    unittest.main()
