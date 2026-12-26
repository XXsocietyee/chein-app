"""漫游 tab root against the approved HTML (xcx-roam-root.js): read results, ticket row, band and passport pane."""
import unittest
from pathlib import Path

FRAME = Path(__file__).resolve().parents[2] / "CheinUI/Sources/L01Frame"


def source(name):
    return (FRAME / name).read_text(encoding="utf-8")


def between(text, start, end):
    at = text.index(start)
    return text[at:text.index(end, at)]


class PassportRead(unittest.TestCase):
    def test_a_failed_passport_read_shows_the_error_with_retry(self):
        page = source("L01Roam.swift")
        load = between(page, "private func load(", "private static func failed<")
        self.assertIn("passportFailed = Self.failed(passportResult)", load)
        self.assertIn("return !keeps && !passportKept", load)
        body = between(page, "private var introBody", "private func applyState(")
        self.assertIn('shown == "passport-error" || (live != nil && passportFailed)', body)
        # The guest passport reads nothing, so it is asked before the error.
        self.assertLess(body.index("} else if guestPassport {"), body.index("passportFailed"))
        retry = between(page, "private var passportError", "private func loadError(")
        self.assertLess(retry.index("passportReading = true"), retry.index("reloads += 1"))

    def test_the_tab_reads_again_for_another_account(self):
        self.assertIn('.task(id: "\\(reloads) \\(account.account?.id ?? 0)")', source("L01Roam.swift"))


class TicketRow(unittest.TestCase):
    def test_the_dots_are_a_page_control(self):
        dots = between(source("L01RoamTickets.swift"), "private func dots(", "static func stop(")
        self.assertIn(".frame(height: CheinHit.minimum)", dots)
        self.assertIn(".onTapGesture { point in move(", dots)
        self.assertIn(".accessibilityAdjustableAction", dots)
        self.assertIn(".accessibilityValue(", dots)

    def test_the_route_ticket_draws_the_approved_glyph(self):
        card = between(source("L01RoamTickets.swift"), "struct RoamTicketCard: View {", "struct RoamRouteGlyph")
        self.assertIn("RoamRouteGlyph()", card)
        self.assertNotIn("point.topleft.down", card)


class PassportTiles(unittest.TestCase):
    def test_three_tiles_share_the_width(self):
        tiles = between(source("L01RoamPassportPane.swift"), "private var tiles", "private func tileButton")
        large, usual = tiles.split("} else {", 1)
        self.assertIn("ScrollView(.horizontal", large)
        self.assertNotIn("ScrollView(", usual)
        self.assertIn(".aspectRatio(1, contentMode: .fit)", usual)


class Band(unittest.TestCase):
    def test_the_band_stands_on_the_bottom_of_the_screen(self):
        page = source("L01Roam.swift")
        self.assertIn(".frame(minHeight: startShown ? room : nil", page)
        self.assertIn("(peekFolded ? 102 : 166) - roomInset", page)
        # A lazy row in a page of a set height takes that height unless it is told not to.
        rows = between(page, "private var activities", "private func bandCard(")
        self.assertEqual(rows.count(".fixedSize(horizontal: false, vertical: true)"), 2)


if __name__ == "__main__":
    unittest.main()
