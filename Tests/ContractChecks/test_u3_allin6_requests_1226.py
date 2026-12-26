"""requests-1226 (all-in 6): the requests chat2 could not send in Release, and what the chat pages do with them."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def body(src, start, end="\n    }\n"):
    i = src.index(start)
    return src[i:src.index(end, i) + len(end)]


ADMISSION = "Core/ReleaseReviewedRouteAdmission.swift"
CONTRACTS = "Core/MessagingContracts.swift"


def signed_in_routes():
    src = read(ADMISSION)
    block = body(src, "public static let signedInRawRoutes: [String] = [", "\n    ]\n")
    return re.findall(r'^\s*"((?:GET|POST) /[^"]+)"', block, re.M)


class NoticeClickTests(unittest.TestCase):
    """Wish 4 of #1429: `POST api/official/broadcast/{id}/click`, JSON `{"channel":"inapp"}`, signed in."""

    def test_the_click_is_one_exact_signed_in_route(self):
        self.assertIn("POST /api/official/broadcast/{}/click", signed_in_routes())
        self.assertNotIn("GET /api/official/broadcast/{}/stats", signed_in_routes())
        self.assertNotIn("POST /api/official/broadcast", signed_in_routes())

    def test_the_body_is_the_one_the_app_writes(self):
        src = read(ADMISSION)
        self.assertIn('("POST /api/official/broadcast/{}/click", IMBroadcastClick.body)', src)
        self.assertIn("if let exact = exactJSONBodies[entry] { return body == exact }", src)
        contracts = body(read(CONTRACTS), "public enum IMBroadcastClick {", "\n}\n")
        self.assertIn('public static let body = Data(#"{"channel":"inapp"}"#.utf8)', contracts)
        self.assertIn("request.httpBody = body", contracts)

    def test_the_route_is_served_by_master(self):
        self.assertIn('"POST /api/official/broadcast/{}/click"', read("Tests/ContractChecks/server-routes-master.json"))


LIVE = "App/CheinDataL06MessagesLive.swift"
STORE = "CheinUI/Sources/L06Messages/U3ChatLive.swift"
CHAT = "CheinUI/Sources/L06Messages/ChatView.swift"
CHATLIVE = "CheinUI/Sources/L06Messages/ChatLive.swift"


class MessageRequestTests(unittest.TestCase):
    """Wish 1 of #1429: `dmRequest` decoded, accept / decline admitted, list and chat bar connected."""

    def test_both_decisions_are_exact_form_routes(self):
        routes = signed_in_routes()
        self.assertIn("POST /api/im/dm/request/accept", routes)
        self.assertIn("POST /api/im/dm/request/decline", routes)
        self.assertNotIn("POST /api/im/dm/requests", routes)
        self.assertNotIn("POST /api/im/dm/permission", routes)
        src = read(ADMISSION)
        self.assertIn("if conversationForms.contains(entry) { return false }", src)
        self.assertIn("return canonical.httpBody == body", body(src, "static func isConversationForm"))

    def test_the_row_and_page_carry_the_request(self):
        src = read(CONTRACTS)
        self.assertIn("dmRequest = MessagingDMRequest.decode(c, forKey: .dmRequest)", src)
        self.assertIn("carriesDMRequest = c.contains(.dmRequest)", src)
        self.assertIn('if role == "RECIPIENT" && (status == "PENDING" || status == "DECLINED") { return .incoming }', src)
        self.assertIn('public var isIncomingPending: Bool { role == "RECIPIENT" && status == "PENDING" }', src)

    def test_the_list_groups_only_incoming_pending_requests(self):
        self.assertIn("isRequest: kind == .direct && row.dmRequest?.isIncomingPending == true", read(LIVE))

    def test_a_refusal_is_not_a_success_and_no_answer_is_not_a_failure(self):
        src = body(read(CONTRACTS), "public static func answer(data: Data, status: Int)")
        self.assertIn("if code == 200 { return .done }", src)
        self.assertIn("return .notConfirmed", src)
        live = body(read(LIVE), "func decideRequest(accept: Bool, conversationID id: Int)")
        self.assertIn("guard !deciding.contains(id) else { return .unavailable }", live)
        self.assertIn('code == "IM_DM_REQUEST_NOT_FOUND" || code == "IM_DM_REQUEST_FORBIDDEN"', live)

    def test_one_tap_sends_one_decision(self):
        src = body(read(STORE), "func decideRequest(accept: Bool, answered:")
        guard = src.index("!busy, current() else { return }")
        taken = src.index("busy = true")
        asked = src.index("await data.decideRequest(")
        self.assertLess(guard, taken)
        self.assertLess(taken, asked)

    def test_the_live_bar_sends_instead_of_pretending(self):
        chat = read(CHAT)
        self.assertIn("if live.isOn { decideLiveRequest(accept: true); return }", body(chat, "func acceptRequest()"))
        self.assertIn("if live.isOn { decideLiveRequest(accept: false); return }", body(chat, "func deleteRequest()"))
        self.assertIn("if live.isOn { confirmLiveBlock(); return }", body(chat, "func blockRequest()"))
        self.assertIn(".disabled(live.isOn && live.busy)", chat)
        decide = body(read(CHATLIVE), "func decideLiveRequest(accept: Bool)")
        self.assertIn("CheinSafety.serverSentence(reason)", decide)
        self.assertIn("还没收到答复，稍后再看", decide)


class ReviewLogTests(unittest.TestCase):
    """Wish 2 of #1429: `GET api/audit/{taskId}/detail`, then the drawn sheet of the review result card."""

    def test_one_exact_bodiless_read(self):
        self.assertIn("GET /api/audit/{}/detail", signed_in_routes())
        src = read(ADMISSION)
        self.assertIn("if exactReads.contains(entry), url.query != nil { return false }", src)
        reads = body(src, "static let bodylessReads: Set<String> = Set([", "\n    ].compactMap")
        self.assertIn('"GET /api/audit/{}/detail"', reads)
        self.assertNotIn("POST /api/audit/appeal", signed_in_routes())

    def test_the_card_offers_the_record_only_where_the_server_answers(self):
        live = read(LIVE)
        self.assertIn("IMReviewAuditDetail.hidesDetail(cardTitle: card.title) ? nil : task", live)
        read_ = body(live, "static func reviewRead(data: Data, status: Int, taskID: Int, chinese: Bool)")
        self.assertIn("reply.data?.task?.id == Int64(taskID)", read_)
        self.assertIn("retry: code != 403 && code != 404", read_)

    def test_the_sheet_is_the_drawn_one(self):
        chatlive = read(CHATLIVE)
        self.assertIn('"当前审核记录"', chatlive)
        self.assertIn('"正在读取当前审核记录…"', chatlive)
        self.assertIn('"审核记录没有加载"', chatlive)
        self.assertIn('"网络异常，审核记录没有加载"', chatlive)
        self.assertIn('CheinCopy(zh: "查看生成时记录"', read(CHAT))


class ReportBadgeTests(unittest.TestCase):
    """Decided 12-26: the 我的举报 badge counts the newest row per report, as the mini-program; the entry stays."""

    def test_newest_row_per_report(self):
        src = body(read(LIVE), "static func newestReportUnread(_ rows: [SquareGovernanceNotification]) -> Int")
        self.assertIn('"SYSTEM_GOVERNANCE"', src)
        self.assertIn('row.action.hasPrefix("REPORT_")', src)
        seen = src.index("!seen.contains(report)")
        counted = src.index("if row.unread { unread += 1 }")
        self.assertLess(seen, counted)

    def test_the_read_stays_read_only(self):
        src = body(read(LIVE), "func reportUnread() async -> Int? {")
        self.assertIn("service.readsEnabled", src)
        self.assertNotIn("markRead", src)
        self.assertNotIn("/read", src)


if __name__ == "__main__":
    unittest.main()
