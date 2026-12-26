"""chatcards-1226 (all-in 4): rows 1, 2, 3, 6, 7, 9 and 10 of server-notices-1226, app side."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


ADAPTER = "App/CheinDataL06MessagesLive.swift"
CORE = "Core/IMChatCardReport.swift"


class NoticeTargetTests(unittest.TestCase):
    """Rows 1, 2, 6, 10: a system notice opens only what its server id names."""

    def test_core_maps_each_server_shape(self):
        src = body(read(CORE), "public static func liveOpen(")
        self.assertIn("guard senderID == 0", src)
        self.assertIn('"ACTIVITY_CANCELLED" ? .ticketWallet : .activity(id)', src)
        self.assertIn("activityNoticeOpen(", src)
        self.assertIn("reviewOriginal(", src)
        self.assertIn('result["taskId"] == nil', src)
        self.assertIn('== "ACTIVITY"', src)

    def test_adapter_turns_a_named_notice_into_the_card_row(self):
        src = read(ADAPTER)
        self.assertIn('case 1: body = notice(message).map { .card($0) } ?? .text(message.content ?? "")', src)
        notice = body(src, "static func notice(")
        self.assertIn("IMSystemCardTarget.liveOpen(senderID: message.senderID, messageType: 1", notice)
        self.assertIn("kind: .other", notice)
        generic = body(src, "private static func card(")
        self.assertIn("IMSystemCardTarget.liveOpen(senderID: message.senderID, messageType: 3", generic)

    def test_tap_opens_only_open_pages(self):
        src = read("CheinUI/Sources/L06Messages/ChatLive.swift")
        tap = body(src, "func openTarget(")
        for page in ('"activity-detail"', '"topic-detail"', '"post-detail"', '"ticket-wallet"'):
            self.assertIn(page, tap)
        self.assertIn("session.go(", tap)
        self.assertNotIn("CheinRoute.view(", tap)
        self.assertIn("if let target = bubble.opens", src)
        view = read("CheinUI/Sources/L06Messages/ChatView.swift")
        self.assertIn("var opens: U3ChatLiveTarget? = nil", view)
        self.assertIn("if !live.isOn || bubble.topicID != nil || bubble.opens != nil {", view)


class TeamCardTests(unittest.TestCase):
    """Row 3: the team card names its team; there is no team id, so it opens nothing."""

    def test_team_title_is_the_second_line(self):
        src = read("Core/MessagingContracts.swift")
        self.assertIn('(type == "teamStatus" ? text(j["teamTitle"]) : nil)', src)


class FollowUpTests(unittest.TestCase):
    """Row 7: what to do next and the task number."""

    def test_follow_up_and_task_number_reach_the_row(self):
        src = read(ADAPTER)
        self.assertIn("followUp: card.result?.followUp, taskNumber: task", src)
        self.assertIn("IMSystemCardTarget.positiveID(card.result?.taskID)", src)
        live = read("CheinUI/Sources/L06Messages/U3ChatLive.swift")
        step = body(live, "nonisolated static func nextStep(")
        self.assertIn('"任务编号 \\($0)"', step)
        self.assertIn('"Task no. \\($0)"', step)


class RouteTests(unittest.TestCase):
    """Row 9: a route the server no longer shows opens nothing."""

    def test_route_target_comes_from_the_projection(self):
        src = body(read(ADAPTER), "private static func card(")
        self.assertIn("topicID: projection?.topicID", src)
        self.assertNotIn("lines: lines, topicID: card.topicID", src)


if __name__ == "__main__":
    unittest.main()
