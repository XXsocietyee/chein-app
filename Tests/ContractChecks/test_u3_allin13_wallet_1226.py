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


if __name__ == "__main__":
    unittest.main()
