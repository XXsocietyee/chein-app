"""Fifteenth group, wallet (ui-3, 12-26): live wallet text claims only what the server said."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
WALLET = ROOT / "CheinUI" / "Sources" / "L14Wallet"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


def body(text: str, start: str) -> str:
    return text.split(start, 1)[1].split("\n    }\n", 1)[0]


class WalletFifteenthGroupTests(unittest.TestCase):
    def test_live_withdrawal_stages_follow_the_server_status(self) -> None:
        model = read(WALLET / "L14Model.swift")
        stages = body(model, "func withdrawStages(_ status: Int) -> [(CheinCopy, Bool)] {")
        self.assertIn("if live != nil { return Self.liveWithdrawStages(status) }", stages)
        live = body(model, "static func liveWithdrawStages(_ status: Int) -> [(CheinCopy, Bool)] {")
        self.assertIn("(L14Copy.stageReview, paid || refused)", live)
        self.assertIn("(L14Copy.stepOffline, paid)", live)
        self.assertNotIn("(L14Copy.stageReview, true)", live)

    def test_live_withdrawal_names_no_serial_and_no_wechat(self) -> None:
        sheets = read(WALLET / "L14Sheets.swift")
        detail = sheets.split("private func withdrawal(_ item: L14Withdrawal) -> some View {", 1)[1].split("\n    }\n", 1)[0]
        serial = detail.split("L14KV(key: session.t(L14Copy.serial)", 1)[0]
        self.assertTrue(serial.rstrip().endswith("if !session.isLive {"))
        funds = read(WALLET / "L14Funds.swift")
        self.assertIn("title: session.t(session.isLive ? L14Copy.withdraw : L14Copy.toWeChat),", funds)
        self.assertNotIn("title: session.t(L14Copy.toWeChat),", funds)

    def test_live_apply_success_promises_no_e_invoice(self) -> None:
        model = read(WALLET / "L14Model.swift")
        success = body(model, "func successMessage() -> String {")
        self.assertIn("t(live == nil ? L14Copy.successDetail : L14Copy.successDetailLive)", success)
        copy = read(WALLET / "L14Copy.swift")
        line = copy.split("static let successDetailLive = ", 1)[1].split("\n", 1)[0]
        self.assertNotIn("发到", line)
        self.assertNotIn("sent to", line)

    def test_stage_track_stacks_at_accessibility_sizes(self) -> None:
        sheets = read(WALLET / "L14Sheets.swift")
        track = sheets.split("struct L14StageTrack: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertIn("if typeSize.isAccessibilitySize {\n            stacked", track)
        stacked = track.split("private var stacked: some View {", 1)[1].split("private var track", 1)[0]
        self.assertIn("VStack(alignment: .leading", stacked)
        self.assertIn(".accessibilityElement(children: .combine)", stacked)
        self.assertIn(".accessibilityAddTraits(on ? .isSelected : [])", stacked)


if __name__ == "__main__":
    unittest.main()
