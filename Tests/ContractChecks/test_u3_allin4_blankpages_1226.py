import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def body_between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


class TopicTeamsCardFirstRead(unittest.TestCase):
    """QA-1226 F21: the 组队 card's .task sat on an empty Group, so the nearby-teams read never ran."""

    def setUp(self):
        self.src = read("App/TopicTeamsCard.swift")
        self.body = body_between(self.src, "var body: some View {", "private var card: some View")

    def test_the_group_draws_a_line_until_the_first_read_ends(self):
        self.assertIn("} else if waiting {", self.body)
        self.assertIn("Color.clear", self.body)
        self.assertIn(".accessibilityHidden(true)", self.body)
        self.assertIn(".task(id: topic.id) { await load() }", self.body)
        self.assertIn("private var waiting: Bool { source != nil && readTopic != topic.id }", self.src)

    def test_every_end_of_the_read_marks_the_topic_read(self):
        load = body_between(self.src, "private func load() async {", "\n    }\n}")
        # no source, no stop coordinates, and after an answer (teams or a failed read): the line goes away
        self.assertEqual(load.count("readTopic = captured"), 3)
        # a read cancelled or answered for another topic changes nothing
        self.assertIn("guard !Task.isCancelled, captured == topic.id else { return }", load)
        # a failed read (nil) still shows no card, as before
        self.assertRegex(load, re.compile(r"if let result \{\s*teams = result\.filter \{ \$0\.topicID == captured \}\s*loadedTopic = captured\s*\}"))


class SquareRouteMapFirstRead(unittest.TestCase):
    """QA-1226 F32: in .idle without a snapshot the route map card was empty, so its .task never loaded the map."""

    def setUp(self):
        self.src = read("App/DesignSystem/CYSquareRouteMapCard.swift")
        self.body = body_between(self.src, "var body: some View {", "private var snapshot: URL?")

    def test_idle_without_a_snapshot_still_draws_a_view(self):
        idle = body_between(self.body, "case .idle:", "case .empty:")
        self.assertIn("snapshotCard(url)", idle)
        self.assertIn("} else {", idle)
        self.assertIn("Color.clear", idle)
        self.assertIn(".accessibilityHidden(true)", idle)
        self.assertIn(".task(id: topicID) { await load() }", self.body)

    def test_empty_keeps_only_the_snapshot(self):
        empty = body_between(self.body, "case .empty:", ".task(id: topicID)")
        self.assertIn("if let url = snapshot { snapshotCard(url) }", empty)
        self.assertNotIn("Color.clear", empty)

    def test_load_still_ends_in_ready_or_empty(self):
        load = body_between(self.src, "private func load() async {", "\n    }\n}")
        self.assertIn("guard let provider, topicID > 0 else { phase = .empty; return }", load)
        self.assertIn("phase = route.isRoad ? .ready(route) : .empty", load)


if __name__ == "__main__":
    unittest.main()
