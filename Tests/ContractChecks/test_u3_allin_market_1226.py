"""ui-3 all-in 12-26, area market (L12Passes and the four L01Frame pages).

One class per repair; each fails when that fault comes back.
"""
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
L12 = "CheinUI/Sources/L12Passes/"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as handle:
        return handle.read()


def between(text, start, end):
    i = text.index(start)
    j = text.index(end, i + len(start))
    return text[i:j]


class R1RefusalReasonRule(unittest.TestCase):
    """A server refusal keeps its sentence only on the Chinese page and only when it is a short Chinese one."""

    def test_rule_checks_chinese_length_and_technical_words(self):
        body = between(read(L12 + "L12PassesData.swift"), "static func isChineseSentence(", "\n    }\n")
        self.assertIn("text.count <= 80", body)
        self.assertIn('"exception"', body)
        self.assertIn('"error"', body)
        self.assertIn("0x4E00...0x9FFF", body)

    def test_english_never_reads_the_server_sentence(self):
        body = between(read(L12 + "L12PassesData.swift"), "static func reason(", "static func isChineseSentence(")
        self.assertIn("CheinCopy(zh: trimmed, en: fallback.en)", body)

    def test_pages_no_longer_show_a_raw_server_sentence(self):
        for name in ("GiftScreen.swift", "PassScreen.swift", "OrderScreen.swift"):
            text = read(L12 + name)
            self.assertNotRegex(text, r"L12Live\.copy\(reason\)", name)
            self.assertNotIn("rejectReason.map(L12Live.copy)", text, name)
        self.assertIn("L12Live.reason(reason, fallback:", read(L12 + "GiftScreen.swift"))
        self.assertIn("L12Live.reason(feed.rejectReason, fallback: L12Copy.refundDeclinedLine)", read(L12 + "OrderScreen.swift"))


class R2RedeemNoAnswerIsNotClosed(unittest.TestCase):
    """market-gift (code): a redeem-status read without an answer never shows 兑换暂不可用."""

    def setUp(self):
        self.live = read("App/CheinDataL12PassesLive.swift")

    def test_only_a_gate_refusal_or_the_answer_is_closed(self):
        body = between(self.live, "static func redeemOpen(", "\n    }\n")
        self.assertIn("catch is ChannelRedeemRefusal", body)
        self.assertRegex(body, r"\} catch \{\s*return nil")

    def test_redeem_enabled_and_redeem_use_the_three_way_answer(self):
        enabled = between(self.live, "func redeemEnabled()", "static func redeemOpen(")
        self.assertIn("redeemOpen(source, token: token) != false", enabled)
        self.assertNotIn("(try? await source.status(token: token)) == true", self.live)
        redeem = between(self.live, "func redeemCode(", "// MARK: Participation")
        self.assertIn("case .none: return .unknown", redeem)


if __name__ == "__main__":
    unittest.main()
