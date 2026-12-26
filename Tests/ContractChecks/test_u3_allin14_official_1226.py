"""ui-3 all-in 14, area official: mini-program gaps of official-organizer and official-detail.

(2) official-organizer: 扫描候选码 (MP event-attendance wxml:22, index.js:165-168) opens the system scanner, fills the
check-in field with the scanned text and sends nothing; 核验到场签到 stays the only send, behind its confirm.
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
        self.assertIn("guard !attendBusy else { return }", start)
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


if __name__ == "__main__":
    unittest.main()
