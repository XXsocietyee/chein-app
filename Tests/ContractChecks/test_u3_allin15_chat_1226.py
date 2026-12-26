"""allin15-chat (12-26): system card buttons, long notices, send answers on im-chat / channel-chat."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


ADAPTER = "App/CheinDataL06MessagesLive.swift"
STORE = "CheinUI/Sources/L06Messages/U3ChatLive.swift"
VIEW = "CheinUI/Sources/L06Messages/ChatView.swift"
LIVE = "CheinUI/Sources/L06Messages/ChatLive.swift"


class CardButtonTests(unittest.TestCase):
    """Parity "Messages" rank 6: MP `genericButtons`, each with a page the app opens."""

    def test_adapter_reads_each_button_through_the_core_action(self):
        src = body(read(ADAPTER), "static func buttons(_ message: MessagingMessage)")
        self.assertIn("message.senderID == 0, message.type == 3", src)
        self.assertIn("buttonIndex: index", src)
        self.assertIn("IMSystemCardTarget.genericAction(", src)
        self.assertIn("let open = action.open else { continue }", src)
        self.assertIn('object["cardType"] = "generic"', src)
        self.assertIn("case .couponWallet: target = .couponWallet", src)
        self.assertIn("buttons: buttons(message))", read(ADAPTER))

    def test_store_carries_the_buttons_to_the_row(self):
        src = read(STORE)
        self.assertIn("public struct U3ChatLiveButton: Sendable, Equatable", src)
        self.assertIn("public let buttons: [U3ChatLiveButton]", src)
        self.assertIn("bubble.buttons = card.buttons", src)

    def test_row_draws_only_buttons_that_open_and_counts_the_click(self):
        view = body(read(VIEW), "func cardRow(_ bubble: L06Bubble)")
        self.assertIn("Self.openableButtons(bubble.buttons)", view)
        self.assertIn("} else if !live.isOn || bubble.topicID != nil || bubble.opens != nil {", view)
        live = read(LIVE)
        self.assertIn("canOpen(page(button.target))", body(live, "static func openableButtons("))
        opener = body(live, "func openButton(")
        self.assertIn("live.noticeOpened(broadcast)", opener)
        self.assertIn("openTarget(button.target)", opener)
        self.assertIn('session.go("coupon-wallet", zoom: true)', body(live, "func openTarget("))


class NoticeOpenTests(unittest.TestCase):
    """MP `onNoticeToggle`: a long notice opened in full stays open across the 8 s re-read."""

    def test_push_keeps_opened_rows(self):
        src = read(STORE)
        self.assertIn("box.messages = Self.keepingOpened(bubbles(), from: box.messages)", body(src, "func push()"))
        keep = body(src, "nonisolated static func keepingOpened(")
        self.assertIn("row.expanded", keep)
        self.assertIn("out[index].expanded = true", keep)

    def test_row_folds_to_three_lines_until_opened(self):
        row = body(read(VIEW), "func noticeRow(_ bubble: L06Bubble)")
        self.assertIn("lines: bubble.expanded ? nil : 3", row)
        self.assertIn("model.messages[index].expanded.toggle()", row)


class RetryAnswerTests(unittest.TestCase):
    """重新发送 / 再查一次 say the server's answer; this row's refusal on the Chinese page, our line in English."""

    def test_store_returns_the_retry_answer(self):
        src = body(read(STORE), "func retry(_ localID: String) async -> U3ChatLiveSendResult?")
        self.assertIn("guard !inFlight.contains(localID) else { return nil }", src)
        self.assertIn("guard current() else { return nil }", src)
        self.assertIn("return answer.result", src)

    def test_page_reports_each_retry(self):
        live = read(LIVE)
        self.assertEqual(live.count("let answer = await live.retry(id); reportRetry(id, answer)"), 2)
        self.assertNotIn("in await live.retry(id) }", live)
        report = body(live, "func reportRetry(")
        self.assertIn("live.refusal(id)", report)
        self.assertIn('en: "Couldn\'t send. Tap the red icon to retry."', report)
        self.assertIn("reportSend(result)", report)


if __name__ == "__main__":
    unittest.main()
