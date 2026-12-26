"""Reports and invitation of the growth lane (ui-1, 12-26, wave 7)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"
CORE = ROOT / "Core/UGCContentSafetyService.swift"
SAFETY = ROOT / "CheinUI/Sources/CheinRoute/CheinSafety.swift"
LIVE = ROOT / "App/CheinDataL16GrowthLive.swift"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def block(text: str, header: str) -> str:
    """From `header` to the brace that closes its body."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class OneTrueLimit(unittest.TestCase):
    """A report's text is sent whole or not at all, up to the server's 2000."""

    def setUp(self) -> None:
        self.core = read(CORE)
        self.page = read(L16 / "ReportPages.swift")

    def test_page_and_service_name_the_same_number(self) -> None:
        self.assertIn("public static let reportTextLimit = 2000", self.core)
        self.assertIn("public static let reportNoteLimit = 2000", read(SAFETY))

    def test_nothing_is_cut(self) -> None:
        self.assertNotIn(".prefix(", block(self.core, "private func makeCommunityReportRequest("))
        self.assertNotIn(".prefix(", block(self.core, "public static func reportText("))
        self.assertEqual(self.core.count("details: try Self.reportText("), 3)

    def test_the_page_says_it_and_does_not_send(self) -> None:
        form = block(self.page, "private var form: some View")
        self.assertIn("limit: CheinSafety.reportNoteLimit", form)
        self.assertIn("cuts: false", form)
        self.assertNotIn("300", form)
        self.assertIn("if noteTooLong { return false }", block(self.page, "private var formReady: Bool"))
        self.assertIn("说明最多", block(self.page, "private var formHint: (String, Bool)"))


class SameKeyRetry(unittest.TestCase):
    """report-sheet `unknown`: 再试一次 in place, with the key of the first send."""

    def setUp(self) -> None:
        self.core = read(CORE)
        self.page = read(L16 / "ReportPages.swift")

    def test_the_key_stays_until_the_server_answered(self) -> None:
        submit = self.core[self.core.index("let ownKey: String"):self.core.index("public func blockUser(")]
        self.assertLess(submit.index("ledger.key(for: content, proposed: ownKey)"), submit.index("transport.send(request)"))
        self.assertLess(submit.index("Self.settleWrite("), submit.index("ledger.settle(content)"))
        self.assertEqual(submit.count("ledger.settle("), 1)
        self.assertEqual(submit.count("requestID: reportKey"), 3)

    def test_an_unknown_result_retries_in_place(self) -> None:
        phase = block(self.page, "static func phase(after result: CheinSafetyResult")
        self.assertIn('case .unconfirmed: return "unknown"', phase)
        self.assertIn('open && message == nil ? "unknown" : "failed"', phase)
        self.assertNotIn('"unconfirmed"', self.page + read(L16 / "Catalog.swift"))
        unknown = self.page[self.page.index('case "unknown":'):self.page.index('case "form":')]
        self.assertIn('go("submitting")', unknown)

    def test_the_page_opened_again_returns_to_it(self) -> None:
        self.assertIn('open == nil ? state : "unknown"', self.page)
        live = block(self.page, "private func submitLive(")
        self.assertIn("L16OpenReport.Draft(reason: reason, note: note)", live)


class CaseNumber(unittest.TestCase):
    """受理编号 of an accepted report is the server's `data.id`."""

    def test_it_travels_from_the_answer_to_the_page(self) -> None:
        core = read(CORE)
        self.assertIn('report["id"]', block(core, "static func caseNumber(in data: Data)"))
        submit = core[core.index("let ownKey: String"):core.index("public func blockUser(")]
        self.assertLess(submit.index("guard accepted else"), submit.index("ledger.accept(content"))
        self.assertIn("UGCReportLedger.shared.caseNumber(target: .member(memberID: memberID)",
                      block(read(LIVE), "func reportCase(memberID: Int)"))
        self.assertIn("liveCase = L16Live.data?.reportCase(memberID: member)",
                      block(read(L16 / "ReportPages.swift"), "private func submitLive("))


class FailedRead(unittest.TestCase):
    """A failed read of the reports shows the server's reason in Chinese, the page's own line in English."""

    def test_the_sentence_reaches_both_pages(self) -> None:
        live = read(LIVE)
        self.assertIn("CheinSafety.serverSentence(reader.failureMessage)", block(live, "private static func reportFailure("))
        self.assertEqual(live.count("Self.reportFailure(error, reader: reader)"), 2)
        page = read(L16 / "ReportPages.swift")
        self.assertEqual(page.count("failure = L16LiveMap.readFailure(message, own:"), 2)
        self.assertEqual(page.count("detail: failure, actionTitle"), 2)

    def test_an_http_failure_keeps_it_too(self) -> None:
        reader = read(ROOT / "Core/MemberReportProgressReader.swift")
        status = block(reader, "guard (200..<300).contains(response.1) else")
        self.assertIn("failureMessage = serverSentence(in: response.0)", status)


class InviteBalance(unittest.TestCase):
    """trust.js `invite`: 积分余额 is the third figure and opens 积分明细."""

    def test_live_shows_only_a_read_balance(self) -> None:
        page = read(L16 / "InvitePage.swift")
        stats = block(page, "private var heroStats: [L16Stat]")
        self.assertIn("liveBalance.map", stats)
        self.assertIn('liveInvitees == nil && L16Live.data == nil ? "1280" : nil', stats)
        self.assertRegex(page, r'bus\.push\(CheinLink\.to\("points-history"\), lang: lang\)\s*\}, opens: \{ \$0 == 2 \}\)')

    def test_it_is_the_servers_balance(self) -> None:
        body = block(read(LIVE), "func pointsBalance() async -> Int?")
        self.assertIn("overview.center.value?.points", body)
        self.assertNotIn("?? 0", body)


if __name__ == "__main__":
    unittest.main()
