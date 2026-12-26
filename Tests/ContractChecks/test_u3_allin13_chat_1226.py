"""u3-allin13 chat: a long chat keeps its place while older messages load; status and system words in one English term."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
L06 = ROOT / "CheinUI/Sources/L06Messages"


def read(name):
    return (L06 / name).read_text(encoding="utf-8")


class LongChatHoldsItsPlace(unittest.TestCase):
    def test_only_rows_in_front_use_up_the_held_row(self):
        src = read("ChatView.swift")
        change = src.split(".onChange(of: model.messages.count) { old, new in")[1].split(".onChange(of: model.typing)")[0]
        self.assertIn(
            "if let anchor = model.keepTop, L06ChatView.olderRowsArrived(first: model.messages.first?.id, held: anchor) {",
            change,
        )
        self.assertNotIn("if let anchor = model.keepTop {", change)

    def test_a_hold_without_older_rows_is_cleared(self):
        src = read("ChatLive.swift")
        load = src.split("func loadLiveEarlier() {")[1].split("// MARK:")[0]
        self.assertIn("let held: String? = model.messages.first?.id", load)
        self.assertIn(
            "if !L06ChatView.olderRowsArrived(first: model.messages.first?.id, held: held) { model.keepTop = nil }", load
        )
        rule = src.split("static func olderRowsArrived(first: String?, held: String?) -> Bool {")[1].split("}")[0]
        self.assertIn("return first != held", src.split("static func olderRowsArrived")[1].split("/// Older")[0])
        self.assertIn("guard let held else { return first != nil }", rule + "}")


class OneEnglishTermForWithdraw(unittest.TestCase):
    def test_a_withdrawn_live_message_uses_the_menu_term(self):
        src = read("U3ChatLive.swift")
        self.assertIn('CheinCopy(zh: "一条消息已撤回", en: "A message was withdrawn")', src)
        self.assertNotIn("was unsent", src)
        self.assertIn('CheinCopy(zh: "撤回", en: "Withdraw")', read("ChatView.swift"))


class ChannelReplyLineAtTheLargestText(unittest.TestCase):
    def test_name_and_quote_stack_and_wrap(self):
        src = read("ChatDiscord.swift")
        reply = src.split("func dcReply(_ id: String) -> some View {")[1].split("func dcStatus")[0]
        big = reply.split("if typeSize.isAccessibilitySize {")[1].split("} else {")[0]
        self.assertIn("VStack(alignment: .leading, spacing: 0)", big)
        self.assertNotIn(".fixedSize()", big)
        self.assertEqual(big.count(".lineLimit(2)"), 2)


if __name__ == "__main__":
    unittest.main()
