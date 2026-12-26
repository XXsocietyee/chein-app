"""ui-3 all-in, tenth group, themes (12-26): topic-detail to the start of play.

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


class SoldOutSessionsKeepFreeSelfPlay(unittest.TestCase):
    """topic-detail: sold-out session tickets do not turn a free self-play topic into 已售罄. The server counts
    self-play against `selfPlayQuota` (createSelfPlayPassInternal), not against the session tickets."""

    def test_sold_out_state_skips_free_self_play(self):
        body = between(read(L17 + "L17TopicsData.swift"),
                       "static func remember(_ live: L17LiveTopic, detail: Bool = false) -> L17Topic {",
                       "static func offersFreeSelfPlay(")
        self.assertIn('else if live.soldOut && live.selfPlayPrice != 0 { L17LiveCache.topicStates[mapped.id] = "sold-out" }', body)
        # A ticket held still wins, and an ended topic still ends.
        self.assertLess(body.index('if live.signedUp'), body.index('live.soldOut'))
        self.assertIn('else if live.ended { L17LiveCache.topicStates[mapped.id] = "ended" }', body)

    def test_swift_test_covers_it(self):
        tests = read("CheinUI/Tests/L17TopicsTests/AllIn1226Tests.swift")
        self.assertIn("func soldOutSessionsLeaveFreeSelfPlayOpen()", tests)


class TemplateShareWaitsForItsMenu(unittest.TestCase):
    """template-detail ⋯ / 管理 › 分享玩法: the share sheet opens after the menu has closed (QA-575), as on topic-detail."""

    def test_share_row_waits_for_the_popup_gate(self):
        body = between(read(L17 + "Templates.swift"),
                       ".onChange(of: session.menuTick) { _, _ in",
                       ".onChange(of: session.dialogTick)")
        self.assertIn('guard session.menuPick == "tpl-share" else { return handleMenu() }', body)
        self.assertLess(body.index("await CheinSystemPopupGate.closed()"), body.rindex("handleMenu()"))


if __name__ == "__main__":
    unittest.main()
