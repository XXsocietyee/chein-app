"""u3 all-in 5, area safety (12-26): report, block and unblock results, the policy version, a stale WeChat return.

1. A report, block or unblock that got HTTP 5xx or a body without a code is "not confirmed", never failed or done.
2. CheinUI reports read the policy version from the server; a club report without an answer is not confirmed;
   one request per report, block or unblock; a report sent again after "not confirmed" keeps its requestId.
3. #1399: a WeChat pay or sign-in return that no driver waits for stays silent.
4. user-profile: a block or unblock that ends signed out opens the sign-in page.
"""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def body(source: str, start: str, end: str) -> str:
    begin = source.index(start)
    return source[begin:source.index(end, begin + len(start))]


class SafetyNotConfirmed(unittest.TestCase):
    def test_service_writes_settle_no_answer_before_reading_the_code(self) -> None:
        s = read("Core/UGCContentSafetyService.swift")
        self.assertIn("case notConfirmed", s)
        settle = body(s, "public static func settleWrite(", "\n    }\n")
        self.assertIn("(500..<600).contains(status)", settle)
        self.assertIn("code == nil", settle)
        self.assertIn("UGCContentSafetyError.signedOut", settle)
        report = body(s, "requestID: String?\n    ) async throws -> String? {", "public func blockUser(")
        self.assertIn("try Self.settleWrite(status: status, code: decoded.code)", report)
        self.assertNotIn("decoded.code == nil || decoded.code == 200", report)
        mutation = body(s, "private func sendMemberBlockMutation(", "private func makeCommunityReportRequest(")
        self.assertIn("try Self.settleWrite(status: status, code: decoded.code)", mutation)
        self.assertNotIn("decoded.code == nil || decoded.code == 200", mutation)

    def test_live_adapter_maps_not_confirmed(self) -> None:
        s = read("App/CheinDataSafetyLive.swift")
        result = body(s, "static func result(_ error: Error) -> CheinSafetyResult {", "\n    }\n")
        self.assertIn("case .notConfirmed?: return .unconfirmed", result)


class SafetyPolicyAndOnce(unittest.TestCase):
    def setUp(self) -> None:
        self.s = read("App/CheinDataSafetyLive.swift")

    def test_report_reads_the_server_policy_version(self) -> None:
        send = body(self.s, "private func sendReport(", "func block(memberID")
        self.assertIn("context.loadCapabilities()", send)
        self.assertIn("policyVersion: policyVersion, requestID: requestID", send)
        self.assertNotIn("policyVersion: UGCReportReasonOption.fallbackPolicyVersion)", send)

    def test_club_report_uses_the_shared_settling(self) -> None:
        club = body(self.s, "static func clubReportResult(", "\n    }\n")
        self.assertIn("UGCContentSafetyHTTPService.settleWrite(status: status, code: code)", club)
        self.assertIn("code == 200", club)
        self.assertNotIn("code == nil || code == 200", club)

    def test_every_write_runs_once(self) -> None:
        for kind in ("report", "block", "unblock"):
            self.assertIn('return await once("\\(account)|%s|' % kind, self.s)
        once = body(self.s, "private func once(", "\n    }\n")
        self.assertIn("if let running = runningWrites[key] { return await running.value }", once)

    def test_unconfirmed_report_keeps_its_request_id(self) -> None:
        send = body(self.s, "private func sendReport(", "func block(memberID")
        self.assertIn("unconfirmedReports[fingerprint] ?? UUID().uuidString.lowercased()", send)
        self.assertIn("if result == .unconfirmed {", send)


class StaleWeChatReturn(unittest.TestCase):
    def test_a_wx_return_nobody_takes_is_silent(self) -> None:
        s = read("App/AppSession.swift")
        receiver = s[s.index("func receiveNativeURL("):s.index("func receiveWeChatUserActivity(")]
        silent = receiver.index('if url.scheme?.lowercased().hasPrefix("wx") == true { return }')
        self.assertLess(receiver.index("weChatSDKDriver.handle"), silent)
        self.assertLess(receiver.index("nativeWeChatPaymentDriver.handle"), silent)
        self.assertLess(silent, receiver.index("receiveNativeIntent(.routeError(.unsupported))"))


class ProfileSignedOut(unittest.TestCase):
    def test_block_and_unblock_signed_out_open_login(self) -> None:
        s = read("CheinUI/Sources/L15Account/UserProfileScreen.swift")
        live = body(s, "private func liveSafety(", "private func report()")
        self.assertIn('if result == .signedOut { return hub.go("login") }', live)
        self.assertLess(live.index("result == .signedOut"), live.index("guard result == .done"))


if __name__ == "__main__":
    unittest.main()
