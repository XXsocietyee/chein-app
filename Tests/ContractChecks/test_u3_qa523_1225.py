import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


class RefusedMessage(unittest.TestCase):
    """QA-523: a message the server refused stayed 'not confirmed' and closed the chat for every next one."""

    def test_the_receipt_decides_about_a_refused_send(self):
        for path in ("Core/MessageActionCoordinator.swift", "Core/IMExpandedCoordinator.swift"):
            source = read(path)
            settle = source.split("private func settleRefusal(")[1].split("\n    }\n")[0]
            self.assertIn("reader.readSent(intent", settle)
            self.assertIn("isServerAnswer", source)
        self.assertIn("reader.canReadSent", read("Core/IMExpandedCoordinator.swift"))
        self.assertIn("var isServerAnswer: Bool { httpStatus == nil && code != nil }", read("Core/MessagingService.swift"))

    def test_the_chinese_page_shows_the_servers_reason(self):
        failed = read("CheinUI/Sources/L06Messages/ChatLive.swift").split("case .failed?:")[1].split("case .notConfirmed?:")[0]
        self.assertIn("live.refusal(nil)", failed)
        self.assertIn("live.refusal(id)", read("CheinUI/Sources/L06Messages/ChatLive.swift"))
        live = read("App/CheinDataL06MessagesLive.swift")
        self.assertEqual(live.count("reason: sender.refusal"), 2)
        self.assertIn("reason: owner.refusal", live)

    def test_the_mark_stands_beside_the_bubble(self):
        row = read("CheinUI/Sources/L06Messages/ChatView.swift").split("func chatRow(")[1].split("func whoLine(")[0]
        self.assertIn("sendState(bubble).alignmentGuide(.leading) { $0.width }", row)
        self.assertEqual(row.count("sendState(bubble)"), 1)


if __name__ == "__main__":
    unittest.main()
