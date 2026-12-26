"""Passport and history (all-in 10, 03): the walk's name, the saved picture's figures, the 去走走 cards."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def part(text, start, end):
    begin = text.index(start)
    return text[begin:text.index(end, begin + len(start))]


class WalkName(unittest.TestCase):
    adapter = read("App/CheinDataL04PassportLive.swift")

    def test_the_server_zone_is_read(self):
        fact = part(read("Core/RoamPassportHistoryContracts.swift"), "public struct RoamPassportHistoryFact", "public struct RoamPassportHistoryPage")
        self.assertIn("shops, zone, track }", fact)
        self.assertIn("forKey: .zone)", fact)

    def test_the_row_and_the_record_are_named_by_it(self):
        self.assertEqual(self.adapter.count("zone: fact.zone ?? local?.meaningfulZone"), 2)
        self.assertNotIn("zone: local?.meaningfulZone", self.adapter)

    def test_the_saved_picture_has_the_name_of_its_page(self):
        register = part(self.adapter, "enum L04PassportLiveRegistration", "// MARK: - roam-record")
        self.assertIn("named.keep(answer)", register)
        self.assertIn("zone: named.zone(runID)", register)
        card = part(read("App/RoamHistoryViews.swift"), "static func card(_ record: RoamHistoryRecord, scan: URL?", "scanURL: scan")
        self.assertIn("let title = zone ?? record.meaningfulZone ??", card)


class SavedPicture(unittest.TestCase):
    def test_an_unknown_figure_is_left_out(self):
        card = part(read("App/RoamHistoryViews.swift"), "static func card(_ record: RoamHistoryRecord, scan: URL?", "scanURL: scan")
        self.assertIn("record.pois.isEmpty ? nil : String(record.footprintCount)", card)
        self.assertIn('"roam.share.card.footprints", locale: locale), places)', card)
        self.assertIn("var shownStats: [CYShareStat] { stats.filter { $0.value != nil } }", read("App/DesignSystem/CYShareCard.swift"))
        archive = part(read("Core/RoamLiveSessionController.swift"), "private func archive(", "private func persist(")
        self.assertIn('"pois": []', archive)


class PassportCards(unittest.TestCase):
    page = read("CheinUI/Sources/L04Passport/PassportPage.swift")
    adapter = read("App/CheinDataL04PassportLive.swift")

    def test_the_cards_use_the_existing_reads(self):
        reads = part(self.adapter, "// MARK: 去走走", "// MARK: 漫游记录")
        self.assertIn("session.playerGapService?.activeOfficialForRoam()", reads)
        # The page the card opens decides with the same read.
        entry = part(read("App/PlayerGapViews.swift"), "struct RoamPassportOfficialEventEntry", "// MARK: team")
        self.assertIn("session.playerGapService?.activeOfficialForRoam()", entry)
        self.assertIn("session.officialRouteReader", reads)
        self.assertIn("$0.kind == .preset", reads)

    def test_an_answer_for_the_last_account_is_dropped(self):
        load = part(self.page, "private func loadCards(", "private func retry(")
        self.assertEqual(load.count("if Task.isCancelled || epoch != accountEpoch { return }"), load.count("await data."))
        self.assertIn("events = nil", part(load, "if cardsEpoch != epoch {", "}"))

    def test_no_invented_line_or_cover_when_live(self):
        line = part(self.page, "private var routeLine", "private func trip(")
        self.assertIn('guard let routes else { return CheinCopy(zh: "", en: "") }', line)
        self.assertIn("CheinRemotePicture(url: url) { _ in CheinPicture(cover) }", self.page)


if __name__ == "__main__":
    unittest.main()
