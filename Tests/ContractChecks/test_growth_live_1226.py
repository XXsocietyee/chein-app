"""Live reads and writes of the growth, invitation, report, appeal and complaint pages (ui-1, 12-26)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"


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


class InterruptedReads(unittest.TestCase):
    """A read cut off by a new token or approval ends as a failure with a retry, never as an endless 正在加载."""

    def setUp(self) -> None:
        self.live = read(ROOT / "App/CheinDataL16GrowthLive.swift")

    def test_no_adapter_read_answers_loading_by_itself(self) -> None:
        self.assertNotIn("return .loading", self.live)
        self.assertEqual(self.live.count("catch is CancellationError {\n            return Self.interrupted()"), 7)

    def test_only_a_page_that_left_gets_loading(self) -> None:
        body = block(self.live, "static func interrupted<Value: Sendable>")
        self.assertIn('cancelled ? .loading : .failed(message: "")', body)


class Complaint(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L16 / "ComplaintPage.swift")

    def test_a_refused_read_is_tried_again(self) -> None:
        refused = self.page[self.page.index('case "no-permission":'):self.page.index('case "loading":\n')]
        self.assertIn("liveTick += 1", refused)

    def test_follow_up_needs_an_event_to_choose(self) -> None:
        self.assertIn("L16Live.data == nil || (!topics.isEmpty && phase != \"submitting\")", self.page)
        menu = block(self.page, "private func historyMenu(")
        self.assertRegex(menu, r"if canFile \{\s*actions\.append\(CheinPopupAction\(CheinCopy\(zh: \"对处理结果不满意，继续投诉\"")
        self.assertIn("let opens = canFile || Self.hasNote(item)", self.page)

    def test_an_unknown_result_is_not_sent_again_from_the_banner(self) -> None:
        pending = self.page[self.page.index("case .pending(let message):"):self.page.index("case .signedOut:")]
        self.assertIn("livePending = true", pending)
        self.assertIn("await refreshLiveHistory(data)", pending)
        self.assertRegex(block(self.page, "private var failedBanner: some View"), r"if !livePending \{\s*L16HitButton")

    def test_a_complaint_on_its_way_is_not_cut_off_or_covered(self) -> None:
        load = block(self.page, "private func loadLive() async")
        self.assertIn('if liveTopics != nil, phase == "submitting" || phase == "failed" { return }', load)
        self.assertIn("topic = value.firstIndex(where: { $0.id == chosen }) ?? -1", load)
        self.assertRegex(self.page, r"didFinish = true\s*//[^\n]*\n\s*Task \{ @MainActor in\s*guard await submitLive\(")
        self.assertIn('.disabled(phase == "submitting" && L16Live.data != nil)', self.page)

    def test_a_failed_history_says_so(self) -> None:
        self.assertIn("if case .failed = historyResult { historyFailed = true } else { historyFailed = false }", self.page)
        self.assertRegex(block(self.page, "private var historyBlock: some View"),
                         r'if historyFailed, history\.isEmpty \{[^}]*zh: "加载失败"')


class Growth(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L16 / "GrowthPages.swift")

    def test_unread_badges_are_not_no_badges(self) -> None:
        self.assertIn('phase == "normal" && live != nil && live?.badgeCount == nil', self.page)
        self.assertIn('} else if phase == "error" || badgesUnread {', self.page)

    def test_a_refusal_drops_the_earlier_account(self) -> None:
        self.assertIn('guard data.isSignedIn else { live = nil; phase = "signed-out"; return }', self.page)
        self.assertIn("if !L16Network.keepsPage(message) { live = nil }", self.page)
        board = self.page[self.page.index("struct LeaderboardPage"):]
        load = block(board, "private func loadLive(")
        self.assertLess(load.index("guard data.isSignedIn"), load.index("liveBoards[liveKey] == nil"))
        self.assertIn("if !L16Network.keepsPage(message) { liveBoards = [:] }", load)


class Appeals(unittest.TestCase):
    def test_reputation_is_named_only_after_the_server_said_it(self) -> None:
        page = read(L16 / "AppealPage.swift")
        self.assertIn("L16Live.data == nil || liveRestricted != nil", page)
        self.assertRegex(page, r"if knowsReputation \{\s*L16DotStatus\(")
        self.assertIn("current: knowsReputation && !restricted)", page)


class Invitations(unittest.TestCase):
    def test_paid_people_and_points_come_from_the_whole_ledger(self) -> None:
        live = read(ROOT / "App/CheinDataL16GrowthLive.swift")
        self.assertIn("history.rewardsReady ? history.rewardScan.map { Array($0.rewards.values) } : nil", live)
        page = read(L16 / "InvitePage.swift")
        self.assertEqual(page.count("livePaid?.people ?? liveEarned.count"), 2)
        self.assertIn('if let livePaid { return "+" + livePaid.points }', page)

    def test_joined_and_filed_days_are_the_phones(self) -> None:
        live = read(ROOT / "App/CheinDataL16GrowthLive.swift")
        self.assertIn("joinedAt: CheinZone.wallText(member.createdAt, in: CheinZone.player)", live)
        self.assertIn("created: CheinZone.wallText(row.createTime, in: CheinZone.player)", live)


class Reports(unittest.TestCase):
    def setUp(self) -> None:
        self.page = read(L16 / "ReportPages.swift")

    def test_the_two_filters_look_through_every_report(self) -> None:
        self.assertIn("all = tab == 0 ? Array(liveReports.prefix(liveShown)) : liveReports", self.page)

    def test_one_report_is_sent_once_and_not_cut_off(self) -> None:
        self.assertRegex(self.page, r"guard !sending else \{ return \}\s*sending = true\s*Task \{ @MainActor in\s*"
                                    r"await submitLive\(live\.0, member: live\.1\)\s*sending = false")

    def test_no_way_to_a_closed_history(self) -> None:
        live = read(ROOT / "App/CheinDataL16GrowthLive.swift")
        self.assertIn('L15SettingsLive.helpAvailable("report-list", session: session)', live)
        self.assertIn("if liveTarget == nil || historyOpen {", self.page)
        # The way out of an unknown result is 再试一次 on the page itself; the history is offered after success only.
        unknown = self.page[self.page.index('case "unknown":'):self.page.index('case "form":')]
        self.assertNotIn("report-list", unknown)
        self.assertIn("reportHistoryOpen ?? true", read(L16 / "L16Chrome.swift"))


if __name__ == "__main__":
    unittest.main()
