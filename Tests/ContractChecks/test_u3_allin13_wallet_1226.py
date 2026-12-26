"""Thirteenth group, wallet (ui-3, 12-26): participation, passes and invoice pages, repairs pinned by source."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "App"
CORE = ROOT / "Core"


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8")


class WalletThirteenthGroupTests(unittest.TestCase):
    def test_participation_cover_reads_every_server_form(self) -> None:
        live = read(APP / "CheinDataL12PassesLive.swift")
        body = live.split("private static func record(_ record: ParticipationRecord", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("TopicChapterCards.imageList(record.cover).first", body)
        self.assertNotIn('.split(separator: ",")', body)
        core = read(CORE / "TopicChapterCards.swift")
        self.assertIn('text.hasPrefix("[")', core)
        self.assertIn('$0 == "," || $0 == ";"', core)

    def test_participation_detail_has_no_dead_hero_or_code_row(self) -> None:
        page = read(ROOT / "CheinUI" / "Sources" / "L12Passes" / "ParticipationDetailScreen.swift")
        self.assertIn(".disabled(!canOpenSource)", page)
        self.assertIn("if let feed { return !feed.sourceID.isEmpty }", page)
        code = page.split("private var showsCode: Bool {", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("L12ParticipationPlay.isActive(feed) && feed.voucher", code)
        self.assertIn("if showsCode {", page)
        self.assertIn("divider: showsCode,", page)

    def test_invoice_order_name_has_its_english_fallback(self) -> None:
        live = read(APP / "CheinDataL14WalletLive.swift")
        self.assertIn('nameEN: invoiceLaunchOrderName(order, locale: Locale(identifier: "en_US"))', live)
        page = read(ROOT / "CheinUI" / "Sources" / "L14Wallet" / "L14Live.swift")
        self.assertIn("L14ApplyOrder(id: $0.id, name: CheinCopy(zh: $0.name, en: $0.nameEN)", page)
        self.assertIn("L14InvoiceOrder(name: CheinCopy(zh: $0.name, en: $0.nameEN)", page)
        self.assertNotIn("en: $0.name)", page)
        data = read(ROOT / "CheinUI" / "Sources" / "L14Wallet" / "L14WalletData.swift")
        self.assertIn("self.nameEN = nameEN ?? name", data)

    def test_state_kicker_wraps_instead_of_cutting(self) -> None:
        paper = read(ROOT / "CheinUI" / "Sources" / "L12Passes" / "L12Paper.swift")
        body = paper.split("struct L12Kicker: View {", 1)[1].split("\n}\n", 1)[0]
        self.assertNotIn(".lineLimit(1)", body)
        self.assertIn(".fixedSize(horizontal: false, vertical: true)", body)


if __name__ == "__main__":
    unittest.main()
