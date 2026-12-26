"""QA-1226 regression guards, group 3: the wrong person or the wrong amount on screen.

Swift comments are removed before each check. The undo used to prove each guard is in
docs/qa/qa_1226_guard_proofs.py.
"""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def code(name):
    text = (ROOT / name).read_text(encoding="utf-8")
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"(?m)(^|[^:\"])//.*$", r"\1", text)


def block(text, start):
    at = text.index(start)
    open_at = text.index("{", at)
    depth = 0
    for i in range(open_at, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[at:i + 1]
    raise AssertionError(f"unclosed block after {start!r}")


CLUBS = "App/CheinDataL08ClubsLive.swift"
ORDER = "CheinUI/Sources/L13Orders/OrderDetailView.swift"


class SamplesNeverStandInForTheRealOne(unittest.TestCase):
    def test_qa_132_the_registrant_phone_is_the_orders_own_or_hidden(self):
        page = code(ORDER)
        self.assertRegex(page, r"let phone = shownFact\(order\.facts\?\.phone, nil\)",
                         "QA-132: a fixed sample phone stands in for the registrant's")
        self.assertNotIn("138****0000", page)
        shown = block(page, "private func shownFact(_ value: String?, _ sample: CheinCopy?) -> String?")
        self.assertRegex(shown, r"guard session\.data != nil else \{ return sample\?\.text\(lang\) \}")
        self.assertRegex(shown, r"guard let value, !value\.trimmingCharacters\(in: \.whitespacesAndNewlines\)\.isEmpty else \{ return nil \}")

    def test_qa_024_a_live_order_never_opens_the_sample_activity(self):
        page = code(ORDER)
        for match in re.finditer(r'session\.go\("activity-detail", params: \["id": "a1"\]\)', page):
            before = page[max(0, match.start() - 400):match.start()]
            nearest = before.rfind("if session.data == nil")
            self.assertNotEqual(nearest, -1, "QA-024: a live order opens the sample activity a1")
            self.assertNotIn("} else", before[nearest:], "QA-024: the sample activity is in the live branch")

    def test_qa_133_the_invoice_mailbox_starts_empty_with_live_data(self):
        model = code("CheinUI/Sources/L14Wallet/L14Model.swift")
        init = model.split("init(pageID: String, state: String, lang: CheinLang, params: [String: String], data live: L14WalletData?)")[1][:400]
        self.assertIn('if live != nil { email = "" }', init, "QA-133: a live invoice is sent to the sample mailbox")

    def test_qa_154_the_unfinished_walk_banner_shows_the_saved_distance(self):
        start = code("CheinUI/Sources/L03RoamLive/RoamStartView.swift")
        self.assertRegex(start, r"L03Banner\(text: \(isLive \? L03StartLive\.unfinished\(meters: liveWalkMeters\) : L03StartCopy\.unfinished\)",
                         "QA-154: the live banner shows the sample 1.4 km")
        line = block(start, "static func unfinished(meters: Double?) -> CheinCopy")
        self.assertNotIn("1.4", line)
        self.assertIn("meters / 1000", line)
        self.assertIn("data.unfinishedWalkMeters()", start)
        live = block(code("App/CheinDataL03RoamLiveLive.swift"), "func unfinishedWalkMeters() -> Double?")
        self.assertIn("roamLiveJournalRecord()", live)
        self.assertIn("record.distanceMeters", live)

    def test_qa_016_a_live_topic_offers_no_sample_sessions_or_prices(self):
        topics = code("CheinUI/Sources/L17Topics/Topics.swift")
        sheet = block(topics, "struct L17SessionSheet: View")
        self.assertRegex(sheet, r"private var liveTopic: Bool \{ L17Live\.isLive && L17Live\.serverID\(session\.cart\.topic\.id\) != nil \}")
        body = block(sheet, "var body: some View")
        # First the live picker (only for a live topic, #1513), then the live sheet; the samples are the last branch.
        self.assertRegex(sheet, r"private var pickerID: Int\? \{ liveTopic && ")
        self.assertRegex(body, r"^var body: some View \{\s*if let pickerID \{\s*L17TopicSessionPicker\(topicID: pickerID, "
                               r"session: \$session\)\s*\} else if liveTopic \{")
        live, sample = re.split(r"\n\s*\} else \{\n\s*sampleBody\n", body, maxsplit=1)
        # The live sheet lists the topic's own tickets (or 暂无场次), never the fixture days and ticket types.
        self.assertIn("ForEach(liveTickets)", live)
        for fixture in ("ForEach(days", "tickets.first", "sampleBody"):
            self.assertNotIn(fixture, live, f"QA-016: a live topic shows the sample sessions and prices ({fixture})")


class OwnNumbersAndRoles(unittest.TestCase):
    def test_qa_242_the_viewers_own_level_comes_from_the_home_source(self):
        clubs = code(CLUBS)
        rows = clubs.split("let rows: [L08LiveMember] = directory.members.map")[1][:900]
        self.assertRegex(rows, r"let level: Int = \(member\.memberId == viewerID \? viewerLevel : nil\) \?\? member\.displayedLevel \?\? 0")
        self.assertRegex(rows, r"role: role, level: level,", "QA-242: the viewer's row shows player_growth.level, not the 主页 level")
        before = clubs.split("let rows: [L08LiveMember] = directory.members.map")[0][-700:]
        self.assertIn("viewerLevel = await homeLevel(session)", before)
        home = block(clubs, "private func homeLevel(_ session: AppSession) async -> Int?")
        self.assertIn("growthCenterReader", home)
        self.assertIn("overview.center.value?.level ?? overview.progress.value?.level", home)

    def test_qa_243_the_contribution_board_reads_the_club_leaderboard(self):
        clubs = code(CLUBS)
        board = block(clubs, "func clubBoard(clubID: String, sort: Int) async -> CheinLoad<[L08LiveBoardRow]>")
        self.assertIn("access.read(.leaderboard, scope: ClubGovernanceScope(clubID: id)", board)
        self.assertIn("ClubInlineLeaderboardModel.fold(values, myMemberID: session.account?.id)", board,
                      "QA-243: 我 is not marked by the signed-in member")
        self.assertIn("guard !rows.isEmpty else { return .empty }", board)
        page = code("CheinUI/Sources/L08Clubs/ClubDetail.swift")
        self.assertIn("await liveData.clubBoard(clubID: live.clubID, sort: sortIndex)", page,
                      "QA-243: the club page no longer reads its board (暂未开放 again)")

    def test_qa_158_account_deletion_blocks_club_admins_at_every_step(self):
        settings = code("App/CheinDataL15SettingsLive.swift")
        self.assertRegex(settings, r"if \[ComplianceStep\.notice, \.verify, \.review\]\.contains\(coordinator\.state\.step\) \{\s*let clubs = await clubIdentityBlockers\(\)\s*if !clubs\.isEmpty \{ return \.blocked\(reasons: clubs\) \}",
                         "QA-158: a later deletion step no longer checks the managed clubs")
        blockers = block(settings, "private func clubIdentityBlockers() async -> [String]")
        self.assertIn("for club in home.joined where !ownedIDs.contains(club.id) && !club.isOwner", blockers)
        self.assertIn("service.detail(id: club.id, token: token)", blockers,
                      "QA-158: an admin is read only from api/club/home, which never marks admins")
        self.assertIn("detail.viewerIsAdmin", blockers)
        self.assertIn("guard owner || adminIDs.contains(club.id) else { continue }", blockers)


class AmountsAndCounts(unittest.TestCase):
    def test_qa_245_an_unnamed_ticket_type_hides_its_row(self):
        line = block(code("CheinUI/Sources/L13Orders/Fixtures.swift"), "func ticketTypeLine(_ lang: CheinLang) -> String?")
        self.assertIn('guard !name.isEmpty, name != "—" else { return nil }', line)
        for name, call in ((ORDER, "order.ticketTypeLine(lang)"), ("CheinUI/Sources/L13Orders/TicketViews.swift", "order?.ticketTypeLine(lang)")):
            view = code(name)
            self.assertIn(f"if let ticketLine = {call}", view, f"QA-245: {name} shows 「— × 1」")
            self.assertNotRegex(view, r"L13Copy\.ticketType, L13Copy\.times\(", f"QA-245: {name} formats the row without the check")

    def test_qa_255_redeemed_coupon_times_stop_at_the_minute(self):
        live = code("App/CheinDataL13OrdersLive.swift")
        used = re.split(r"let used: CheinCopy\? = (?:playerTime\()?row\.usedTime\)?\.map", live)[1][:300]
        self.assertIn('raw.count == 19 && raw.dropFirst(16).first == ":" ? String(raw.prefix(16)) : raw', used,
                      "QA-255: 已核销 shows seconds")
        self.assertIn('"\\(minute) 已核销"', used)
        domain = block(code("Core/CouponManagementDomain.swift"), "public static func display(_ date: Date) -> String")
        self.assertIn('formatter("yyyy.MM.dd HH:mm")', domain)
        self.assertNotIn("HH:mm:ss", domain)

    def test_qa_183_home_and_profile_count_the_stamp_album(self):
        live = code("App/CheinDataL01FrameLive.swift")
        total = block(live, "private func stampTotal() async -> Int?")
        self.assertIn("guard let session, let owner = session.account?.id, owner > 0 else { return nil }", total)
        self.assertRegex(live, r"stamps: \{ await self\.stampTotal\(\) \}", "QA-183: 主页 reads the season book again")
        self.assertIn("guard let total = await stampTotal() else", block(live, "func l01StampTotal() async -> CheinLoad<Int>"))

    def test_qa_155_the_export_counts_the_walks_the_history_lists(self):
        passport = code("App/CheinDataL04PassportLive.swift")
        prepare = passport.split("passportExport = nil")[1][:1200]
        self.assertIn("await passportWalks(start: start, endExclusive: endExclusive)", prepare)
        # The walks of 漫游记录 decide; the server's snapshot is asked only when they give no file.
        listed = prepare.split("case .read(let walks) where !walks.isEmpty:", 1)
        self.assertEqual(len(listed), 2, "QA-155: the export reports the server's 0 / 1 rows while 漫游记录 lists more")
        self.assertLess(listed[1].index("return .prepared(read: 0, expected: file.rows)"), listed[1].index("case .cut"))
        self.assertLess(prepare.index("passportWalks("), prepare.index("if coordinator.phase != .prepared"))
        # A history that breaks off is a failure, never a shorter file that passes for the whole range.
        self.assertRegex(prepare, r"case \.cut\(let message\):\s*return \.failed\(message: message\)")


if __name__ == "__main__":
    unittest.main()
