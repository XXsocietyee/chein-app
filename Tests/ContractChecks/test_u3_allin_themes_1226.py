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


if __name__ == "__main__":
    unittest.main()
