"""ui-3 all-in, themes (12-26): faults found behind taps and states on the L17 pages.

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


class ShelfKeepsServerOnlyGames(unittest.TestCase):
    """template-shelf 玩法: a game the server lists but the curated shelf does not name is still shown."""

    def test_server_only_games_follow_curated_ones(self):
        body = between(read(L17 + "L17TopicsData.swift"),
                       "static func shelf(_ live: [L17LiveGame], samples: [L17Game]) -> [L17Game] {",
                       "static func themes(")
        self.assertIn("used.insert(match.id)", body)
        self.assertIn("for match in live where !used.contains(match.id)", body)
        self.assertIn("rows.append(game(match, samples: []))", body)
        # The curated loop still comes first, so the shelf order stays as approved.
        self.assertLess(body.index("for sample in samples"), body.index("for match in live"))


class RefusedTemplateIsNoRetry(unittest.TestCase):
    """template-detail / topic-template-detail: a template the server calls taken down, deleted or missing opens the
    page's 链接已失效 state (`.empty`), not 加载失败 with a 重试 that fails again. Under review and unknown stay `.failed`."""

    LIVE = "App/CheinDataL17TopicsLive.swift"
    CATCH = "catch let refusal as DiscoveryTemplateUnavailable where !refusal.retryable {"

    def check(self, start, end):
        body = between(read(self.LIVE), start, end)
        self.assertIn(self.CATCH, body)
        refusal = body.index(self.CATCH)
        self.assertLess(refusal, body.index("} catch {", refusal))
        self.assertIn("return .empty", body[refusal:body.index("} catch {", refusal)])

    def test_library_template_read(self):
        self.check("let read: DiscoveryPlayTemplateRead", "func l17Theme(")

    def test_theme_read(self):
        self.check("func l17Theme(id: Int)", "static func register(")

    def test_library_empty_is_the_dead_link_state(self):
        body = between(read(L17 + "Templates.swift"), "nonisolated static func failedPhase(", "nonisolated static func readsLive(")
        self.assertIn('if refused { return "missing-param" }', body)
        theme = between(read(L17 + "L17TopicsData.swift"), "static func readTheme(_ key: String)", "static func month(")
        self.assertIn('case .empty:\n            return ("missing-param", true)', theme)


if __name__ == "__main__":
    unittest.main()
