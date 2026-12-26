"""allin4-02 (12-26): leftovers of the roam tools, journey, settings and the frame's largest text, read from the source."""
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L04 = "CheinUI/Sources/L04Passport/"


def source(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def between(text: str, start: str, end: str) -> str:
    return text.split(start, 1)[1].split(end, 1)[0]


class GoalForm(unittest.TestCase):
    """The open 创建目标 form outlives an expired sign-in, for the same person only."""

    def setUp(self) -> None:
        self.page = between(source(L04 + "ToolsPages.swift"), "struct GoalsPage: View {", "struct AnniversaryPage")

    def test_every_way_to_the_signed_out_page_holds_the_form(self) -> None:
        lines = [line.strip() for line in self.page.splitlines()]
        ways = [index for index, line in enumerate(lines) if line == 'mode = "signed-out"']
        self.assertEqual(len(ways), 2)
        for index in ways:
            self.assertEqual(lines[index - 1], "holdForm()")
        changed = between(self.page, "private func accountChanged() {", "\n    }\n")
        self.assertLess(changed.index("holdForm()"), changed.index('mode = "loading"'))

    def test_an_account_that_replaced_another_drops_it(self) -> None:
        changed = between(self.page, "private func accountChanged() {", "\n    }\n")
        self.assertIn('else if mode == "creating" || !L04GoalForm.sameOwner(formOwner, me?.nickname) {', changed)

    def test_it_opens_again_only_after_the_goals_were_read(self) -> None:
        load = between(self.page, "private func loadLive(", "private func liveWrite(")
        self.assertLess(load.index("epoch != accountEpoch { return }"), load.index("reopenForm()"))
        again = between(self.page, "private func reopenForm() {", "\n    }\n")
        self.assertIn('guard mode != "pending", L04GoalForm.sameOwner(', again)
        self.assertLess(again.index("sameOwner("), again.index('mode = "creating"'))

    def test_the_frame_closes_the_page_for_somebody_else(self) -> None:
        frame = between(source("CheinUI/Sources/L01Frame/Session.swift"), "func accountChanged(from old:", "\n    }\n")
        self.assertIn("guard let first = owner, first != after.id else { return }", frame)
        self.assertGreaterEqual(frame.count("signedOut()"), 2)


class ColdStart(unittest.TestCase):
    """漫游记录 and 漫游护照 read again when the account changes, and never show the account before."""

    def test_the_read_follows_the_account(self) -> None:
        for name in ("HistoryPage", "PassportPage"):
            with self.subTest(name):
                page = source(f"{L04}{name}.swift")
                self.assertIn('.task(id: "\\(liveTick)-\\(accountEpoch)") { await loadLive() }', page)
                self.assertIn("l04Live(L04PassportData.self)?.l04AccountEpoch ?? 0", page)
                load = between(page, "private func loadLive(", "switch result {")
                self.assertLess(load.index("readEpoch != epoch"), load.index("guard data.l04SignedIn"))
                self.assertLess(load.index("await data.l04"), load.index("epoch != accountEpoch { return }"))

    def test_late_answers_of_history_are_dropped(self) -> None:
        page = source(L04 + "HistoryPage.swift")
        for start, answer, use in (("private func loadLive(", "await data.l04Summary()", "summary = value"),
                                   ("private func loadMoreLive(", "await data.l04MoreHistory(", "switch result {")):
            body = page.split(start, 1)[1]
            asked = body.index(answer)
            fence = body.index("guard epoch == accountEpoch else { return }", asked)
            self.assertLess(fence, body.index(use, asked))


class ServerSentence(unittest.TestCase):
    """The English journey pages show their own line for the server's Chinese sentence."""

    def test_seats_and_settle(self) -> None:
        seats = source("CheinUI/Sources/L05Journey/JourneySeatsLive.swift")
        settle = source("CheinUI/Sources/L05Journey/JourneySettleLive.swift")
        self.assertEqual(seats.count("L05ServerLine.copy("), 3)
        self.assertNotIn("en: error)", seats)
        self.assertNotIn("en: text)", seats + settle)
        self.assertIn("case .server(let text): return L05ServerLine.copy(text, or: Self.rateDenied)", settle)


class SettingsLanguage(unittest.TestCase):
    def test_the_adapter_speaks_the_language_of_the_app(self) -> None:
        text = source("App/CheinDataL15SettingsLive.swift")
        self.assertIn("cheinLiveText(String.LocalizationValue(key))", between(text, "private func text(_ key: String)", "\n    }\n"))
        self.assertIn("if let message, cheinLiveIsChinese { return .failed(message: message) }", text)
        self.assertNotIn("Locale.current", text)
        self.assertNotIn("locale: .current", text)


class LargestTextFrame(unittest.TestCase):
    FRAME = "CheinUI/Sources/L01Frame/"

    def test_passport_totals_stand_under_each_other(self) -> None:
        pane = source(self.FRAME + "L01RoamPassportPane.swift")
        row = between(pane, "private func totalsRow(", "private var tiles")
        self.assertIn("AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.s))", row)
        self.assertIn("AnyLayout(HStackLayout(alignment: .top, spacing: 0))", row)
        name = between(pane, "private func tileName(", "static func tilePage(")
        large, usual = name.split("} else {", 1)
        self.assertIn(".fixedSize()", large)
        # allin5: the tiles share the width, and the name is as wide as its tile.
        self.assertIn(".frame(maxWidth: .infinity, alignment: .leading)", usual)
        self.assertNotIn(".lineLimit(", usual)

    def test_ticket_row_is_not_lazy_and_words_fit(self) -> None:
        tickets = source(self.FRAME + "L01RoamTickets.swift")
        row = between(tickets, "struct RoamTicketRow: View {", "private struct RoamTicketEndWatch")
        large, usual = between(row, "if typeSize.isAccessibilitySize {", "private func applyFocus").split("} else {", 1)
        self.assertNotIn("LazyHStack(", large)
        self.assertIn("LazyHStack(alignment: .top, spacing: RoamTabTokens.ticketGap) { ticketButtons(list) }", usual)
        self.assertEqual(row.count(".scrollTargetLayout()"), 2)
        card = between(tickets, "struct RoamTicketCard: View {", "struct RoamTicketShape")
        self.assertIn("typeSize.isAccessibilitySize ? 320 : RoamTabTokens.ticketWidth", card)
        self.assertIn(".dynamicTypeSize(...DynamicTypeSize.accessibility2)", card)

    def test_impact_rows_are_whole(self) -> None:
        row = between(source(self.FRAME + "G1BImpactKit.swift"), "struct G1BRow<Lead: View>", "extension G1BRow")
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 2)", row)
        self.assertIn(".lineLimit(typeSize.isAccessibilitySize ? nil : 1)", row)
        self.assertIn("if typeSize.isAccessibilitySize, let value { valueText(value) }", row)

    def test_the_skipped_texts_are_on_no_page_of_the_release_app(self) -> None:
        """If one of these opens in Release, its largest text has to be repaired first."""
        catalog = source(self.FRAME + "Catalog.swift")
        self.assertIn('case "safety-share" where !loginHost.isPreview,', catalog)
        self.assertIn("usesSamplePage(samplesAllowed: CheinData.samplesAllowed, state: state) { ImpactMemoryPage(", catalog)
        roam = source(self.FRAME + "L01Roam.swift")
        self.assertIn("if L01RoamStates.map.contains(state) {\n            L01RoamMapScreen(", roam)
        self.assertIn("} else if L01RoamStates.settle.contains(state) {\n            L01RoamSettleScreen(", roam)
        tickets = source(self.FRAME + "L01RoamTickets.swift")
        self.assertIn('if ticket.kind == .roam && state == "continue" {', tickets)
        for path in (ROOT / "CheinUI/Sources").rglob("*.swift"):
            self.assertNotIn('setState("roam", "continue")', path.read_text(encoding="utf-8"), path.name)


if __name__ == "__main__":
    unittest.main()
