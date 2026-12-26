"""ui-3 all-in 14, area official: mini-program gaps of official-organizer and official-detail.

(2) official-organizer: 扫描候选码 (MP event-attendance wxml:22, index.js:165-168) opens the system scanner, fills the
check-in field with the scanned text and sends nothing; 核验到场签到 stays the only send, behind its confirm.
(1) official-detail: 榜单 with my rank, 奖励 and 全城点亮 from Core's decoded answer, in a type of their own
(`L11OfficialStandings`); a part the server did not send draws nothing.
"""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L11 = ROOT / "CheinUI/Sources/L11Checkout"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def section(text: str, start: str, end: str) -> str:
    head = text.index(start)
    return text[head:text.index(end, head + len(start))]


class OrganizerScan(unittest.TestCase):
    def setUp(self) -> None:
        self.ops = read(L11 / "L11OfficialOps.swift")
        self.live = section(self.ops, "struct OfficialOrganizerLiveView: View {", "\n}\n")

    def test_the_button_sits_beside_verify_and_stacks(self) -> None:
        buttons = section(self.live, "@ViewBuilder private var attendButtons: some View {", "\n    }\n")
        self.assertLess(buttons.index("L11CodeScanner.title"), buttons.index('"核验到场签到"'))
        self.assertIn("enabled: !attendBusy", buttons)
        self.assertIn("ViewThatFits(in: .horizontal)", self.live)
        self.assertIn("VStack(spacing: CheinRadius.s) { attendButtons }", self.live)

    def test_a_scan_fills_the_field_and_sends_nothing(self) -> None:
        scanned = section(self.live, "private func scanned(_ text: String) {", "\n    }\n")
        self.assertIn("code = text", scanned)
        self.assertIn("L11CodeScanner.checkLine", scanned)
        for send in ("attend(", "data.verify", "askVerify"):
            self.assertNotIn(send, scanned)
        start = section(self.live, "private func startScan() {", "\n    }\n")
        self.assertEqual(start.count("guard !attendBusy, !scanning else { return }"), 2)
        self.assertIn("await L11CodeScanner.askReady()", start)
        self.assertIn("L11CodeScanner.missedLine", start)

    def test_the_scanner_is_the_system_one_and_reads_one_qr_code(self) -> None:
        scanner = section(self.ops, "enum L11CodeScanner {", "\n}\n")
        self.assertIn("DataScannerViewController.isSupported && DataScannerViewController.isAvailable", scanner)
        self.assertIn('"请核对候选码后点击核验"', scanner)
        self.assertIn('"未取得签到码，可手动输入后核验"', scanner)
        view = section(self.ops, "struct L11CodeScannerView: UIViewControllerRepresentable {", "\n}\n")
        self.assertIn("recognizedDataTypes: [.barcode(symbologies: [.qr])]", view)
        self.assertIn("guard !delivered else { return }", view)
        self.assertIn(".fullScreenCover(isPresented: $scanning)", self.live)


class OfficialStandings(unittest.TestCase):
    def setUp(self) -> None:
        self.types = read(L11 / "OfficialOpsLive.swift")
        self.view = section(read(L11 / "OfficialDetailView.swift"), "struct L11OfficialStandingsSection: View {", "\n}\n")
        self.registry = read(ROOT / "App/CheinDataLiveRegistry.swift")

    def test_the_protocol_member_has_a_default(self) -> None:
        self.assertIn("func standings(eventID: String) async -> L11OfficialStandings?\n}", self.types)
        self.assertIn("public func standings(eventID: String) async -> L11OfficialStandings? { nil }", self.types)

    def test_the_provider_maps_core_fields_only(self) -> None:
        read_ = section(self.registry, "func standings(eventID: String) async -> L11OfficialStandings? {", "\n    }\n")
        self.assertIn("session.officialEventReader.detail(id: number)", read_)
        self.assertIn("return value.isEmpty ? nil : value", read_)
        mapper = section(self.registry, "nonisolated static func standings(_ event: OfficialEvent) -> L11OfficialStandings {", "\n    }\n")
        for field in ("event.leaderboard", "event.collective", "found.enabled", "event.rewards", "event.hasCollectiveReward"):
            self.assertIn(field, mapper)

    def test_the_section_draws_only_what_came(self) -> None:
        self.assertIn("if let board = standings.board { boardSection(board) }", self.view)
        self.assertIn("if !standings.rewards.isEmpty { rewardSection(standings.rewards) }", self.view)
        self.assertIn("if let collective = standings.collective { collectiveSection(collective) }", self.view)
        self.assertIn("if let percent = collective.percent {", self.view)
        self.assertIn("if let current = collective.current, let threshold = collective.threshold {", self.view)
        self.assertIn('"暂无成绩"', self.view)
        for sample in ("北岛", "37", "128 / 400", "80 成长值"):
            self.assertNotIn(sample, self.view)

    def test_the_rank_chip_and_mp_reward_words(self) -> None:
        self.assertIn('CheinCopy(zh: "第 \\(rank) 名"', self.types)
        self.assertIn('CheinCopy(zh: "暂列第 \\(rank) 名"', self.types)
        for word in ("结算限定徽章", "结算专属券", "成长值", "集体达标券", "全城达标且本人完成全部任务后发放"):
            self.assertIn(word, self.types)

    def test_large_text_and_voiceover(self) -> None:
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)", self.view)
        self.assertIn('.accessibilityLabel(t("第 \\(row.rank) 名', self.view)
        self.assertIn("VStack(alignment: .leading, spacing: 4) { collectiveFigures(collective) }", self.view)


if __name__ == "__main__":
    unittest.main()
