"""Growth, trust and invitation pages: English, largest text and what the mini-program shows (ui-1 allin9, 12-26)."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
L16 = ROOT / "CheinUI/Sources/L16Growth"
LIVE = ROOT / "App/CheinDataL16GrowthLive.swift"


def read(name) -> str:
    return (L16 / name if isinstance(name, str) else name).read_text(encoding="utf-8")


def block(text: str, header: str) -> str:
    """From `header` to the brace that closes its body."""
    start = text.index(header)
    depth = 0
    for index in range(text.index("{", start), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError(f"no end for {header}")


class OneEnglishWordPerTerm(unittest.TestCase):
    """TRANSLATION.md: one game is a run, never a round; a badge is earned or locked; an answer is a decision."""

    def test_words(self) -> None:
        for path in sorted(L16.glob("*.swift")):
            for word in re.findall(r'en: "((?:[^"\\]|\\.)*)"', path.read_text(encoding="utf-8")):
                with self.subTest(f"{path.name}: {word}"):
                    self.assertNotRegex(word, r"(?i)\b(rounds?|lit|ruling)\b")
                    self.assertNotRegex(word, "[\u3000-\u9fff\uff00-\uffef]")

    def test_badges_are_earned_or_locked_for_voiceover_too(self) -> None:
        self.assertNotIn("not lit", read("BadgesPage.swift"))
        self.assertNotIn("badges lit", read("L16BadgeWallKit.swift"))

    def test_an_upheld_appeal_is_not_an_accepted_report(self) -> None:
        for name in ("L16LiveMap.swift", "L16Data.swift", "OrientScorePage.swift"):
            self.assertNotIn('zh: "已采纳", en: "Accepted"', read(name))

    def test_collectibles_are_not_the_collection(self) -> None:
        self.assertNotIn('zh: "藏品", en: "Collection"', read("BadgesPage.swift"))


class Leaderboard(unittest.TestCase):
    """growthcenter/leaderboard: pictures, the server's rank and one row for the player."""

    def setUp(self) -> None:
        page = read("GrowthPages.swift")
        self.board = page[page.index("struct LeaderboardPage: View"):]

    def test_the_servers_picture_and_rank_reach_the_row(self) -> None:
        rows = block(read("L16LiveMap.swift"), "static func boardRows(")
        self.assertIn("avatarURL: picture, rank: row.rank, mine: mine)", rows)
        self.assertIn("let place = row.rank ?? at", self.board)
        self.assertIn("CheinRemotePicture(url: url", block(self.board, "private func face("))
        self.assertIn("url: row.avatarURL", block(self.board, "private func podiumColumn("))

    def test_a_player_in_the_list_has_no_second_row(self) -> None:
        self.assertIn("!rows.contains(where: { $0.mine })", block(self.board, "private var me: (rank: Int, points: Int?)?"))
        self.assertIn("myMemberID: mine)", read(LIVE))


class ReportTimeline(unittest.TestCase):
    """report-common/view.js `timelineNodes`."""

    def test_no_event_and_no_note_is_dropped(self) -> None:
        page = read("ReportPages.swift")
        nodes = block(page, "static func liveNodes(")
        self.assertIn('zh: "进度更新"', nodes)
        self.assertIn("note: event.note ??", nodes)
        self.assertNotIn("continue", nodes)
        self.assertIn("Text(nodes[i].note)", block(page, "struct L16RepTimeline: View"))
        self.assertNotIn('en: "Enter \\"', page)


class ReportAppealReason(unittest.TestCase):
    """report-common/view.js `validateAppealReason`: a reason is needed, of 1 to 1000 characters."""

    def test_the_limits_are_the_servers(self) -> None:
        page = read("ReportPages.swift")
        detail = page[page.index("struct ReportDetailPage: View"):]
        self.assertIn("private static let appealMax = 1000", detail)
        self.assertIn("limit: Self.appealMax", detail)
        self.assertIn("if text.isEmpty {", block(detail, "private func nextAppeal()"))
        self.assertNotIn("10 个字", page)


class CharacterLevel(unittest.TestCase):
    """character/index.wxml `levelLabel` and `范围`."""

    def test_the_level_word_reaches_the_row(self) -> None:
        self.assertIn("row.levelLabel(levels: card.attributeLevels[row.stateKey] ?? [])", read(LIVE))
        page = read("CharacterPage.swift")
        self.assertIn("level: item.level.map(L16LiveMap.same)", page)
        self.assertIn("rest: [level])", block(page, "private func meter("))
        self.assertIn('zh: "范围"', block(page, "private func attrSheet("))


class Complaint(unittest.TestCase):
    """subpackageMember/complaint/index.js."""

    def setUp(self) -> None:
        self.page = read("ComplaintPage.swift")

    def test_a_complaint_the_form_refuses_cannot_be_sent(self) -> None:
        self.assertIn("topic >= 0 && writtenLength >= 5", self.page)
        self.assertIn('zh: "请至少写 5 个字"', self.page)

    def test_a_refused_history_says_why(self) -> None:
        self.assertIn("if case .denied(let sentence)? = controller.issue", read(LIVE))
        self.assertIn("L16LiveMap.message(historyRefusal,", block(self.page, "private var historyBlock: some View"))

    def test_no_time_limit_is_claimed(self) -> None:
        # `selectComplainableTopics` has none, and complaint/index.wxml names none.
        self.assertNotIn("30 天内可投诉", self.page)

    def test_the_whole_complaint_and_note_can_be_read(self) -> None:
        self.assertIn("message: fullText(row),", block(self.page, "private func historyMenu("))
        self.assertIn("rest: [line], lines: 20)", block(self.page, "private func historyRow("))

    def test_a_failed_read_says_what_the_server_said(self) -> None:
        self.assertIn('readFailure = refused ? "" : message', self.page)
        self.assertIn("L16LiveMap.message(readFailure, fallback: L16Network.detail)", self.page)
        self.assertIn("message: controller.issueServerMessage)", read(LIVE))


class NoChineseOnTheEnglishPage(unittest.TestCase):
    def test_a_server_sentence_is_for_the_chinese_page(self) -> None:
        body = block(read("L16LiveMap.swift"), "static func message(")
        self.assertIn("chinese ? CheinCopy(zh: text, en: fallback.en) : same(text)", body)
        self.assertIn("fallback: Self.notSent", read("ReportPages.swift"))

    def test_statuses_and_reasons_of_the_server_are_translated(self) -> None:
        live = read("L16LiveMap.swift")
        status = block(live, "static func complaintStatus(")
        # CoopComplaintProgressVO.getStatusText.
        for word in ("状态待确认", "已受理", "已先行垫付", "处理中", "已关闭"):
            self.assertIn(f'zh: "{word}", en: "', status)
        self.assertIn("reason: live.reason.map(reason)", live)
        self.assertIn("status: L16LiveMap.complaintStatus(row.status)", read("ComplaintPage.swift"))
        self.assertNotIn('"#\\(topic.id)"', read(LIVE))


class ReportReasons(unittest.TestCase):
    """The report sheet of the mini-program offers the server's reasons; each must reach its own policy code."""

    LABELS = {
        "现实人身危险或违法行为": "dangerous", "未成年人安全": "minorSafety", "自伤或自杀风险": "selfHarm", "色情低俗内容": "sexual",
        "人身攻击或骚扰": "harassment", "仇恨或歧视": "hate", "诈骗": "fraud", "冒充他人": "impersonation", "虚假信息": "falseInformation",
        "垃圾广告或站外导流": "spam", "隐私泄露": "privacy", "知识产权或内容盗用": "intellectualProperty", "其他": "other",
    }

    def test_a_live_report_offers_them_in_order(self) -> None:
        data = read("L16Data.swift")
        rows = data[data.index("static let serverReasons"):data.index("static let reportReasons")]
        self.assertEqual(re.findall(r'\(CheinCopy\(zh: "([^"]+)"', rows), list(self.LABELS))
        self.assertIn("liveTarget != nil ? L16Library.serverReasons : L16Library.reportReasons", read("ReportPages.swift"))

    def test_each_reaches_its_own_code(self) -> None:
        safety = (ROOT / "CheinUI/Sources/CheinRoute/CheinSafety.swift").read_text(encoding="utf-8")
        rules = [(case, re.findall(r'"([^"]+)"', words)) for case, words in re.findall(r"\(\.(\w+), \[([^\]]+)\]\)", safety)]
        for label, code in self.LABELS.items():
            found = next((case for case, words in rules if any(word in label for word in words)), "other")
            self.assertEqual(found, code, label)


class Growth(unittest.TestCase):
    """growthcenter/index."""

    def setUp(self) -> None:
        page = read("GrowthPages.swift")
        self.page = page[:page.index("struct LeaderboardPage: View")]

    def test_the_score_opens_the_points_history(self) -> None:
        self.assertIn('bus.push(CheinLink.to("points-history"), lang: lang)', block(self.page, "private var summary: some View"))

    def test_a_badge_earned_since_the_last_read_is_named(self) -> None:
        load = block(self.page, "private func loadLive(")
        self.assertLess(load.index("newBadges = Self.newlyEarned(value, since: live)"), load.index("live = value"))
        self.assertIn("newBadges.joined", block(self.page, "private var newBadgeLine: CheinCopy"))


class DatesInEnglish(unittest.TestCase):
    """TRANSLATION.md: 「12月5日 19:30」 is Dec 5, 7:30 PM."""

    def test_report_and_appeal_days(self) -> None:
        page = read("ReportPages.swift")
        nodes = block(page, "static func liveNodes(")
        self.assertIn("time: L16ReportDate.full(created).text(lang)", nodes)
        self.assertIn("event.time.map { L16ReportDate.full($0).text(lang) }", nodes)
        live = read("L16LiveMap.swift")
        self.assertIn("live.created.flatMap(L16ReportDate.day)", block(live, "static func appeal("))
        self.assertIn("L16ReportDate.moment($0)?.en ?? $0", live)


class Invite(unittest.TestCase):
    """scene-member-invite-history."""

    def test_a_row_says_when_the_invitee_joined(self) -> None:
        self.assertIn("rest: [person.when.text(lang)], lines: 4)", block(read("InvitePage.swift"), "private func personLine("))
        self.assertIn("live.joinedAt.flatMap(L16ReportDate.moment)", read("L16LiveMap.swift"))


class LargestText(unittest.TestCase):
    """At the accessibility sizes and 320 pt nothing is cut, runs over its frame or breaks letter by letter."""

    def test_marks_stay_inside_their_fixed_frames(self) -> None:
        cap = ".dynamicTypeSize(...DynamicTypeSize.xxxLarge)"
        for name, header in (("GrowthPages.swift", "private func face("), ("GrowthPages.swift", "private var avatar: some View"),
                             ("InvitePage.swift", "private func face("), ("L16G6Kit.swift", "struct L16TintTile: View"),
                             ("L16StateKit.swift", "struct L16StateTile: View"), ("L16BadgeWallKit.swift", "struct L16BadgeWallRing: View"),
                             ("AppealPage.swift", "private func repRow("), ("BadgesPage.swift", "private struct L16Badge3DCoin: View, Animatable")):
            with self.subTest(f"{name} {header}"):
                self.assertIn(cap, block(read(name), header))

    def test_badges_and_the_podium_leave_their_columns(self) -> None:
        self.assertIn("count: size.isAccessibilitySize ? 1 : 3", read("L16BadgeWallKit.swift"))
        for name in ("GrowthPages.swift", "BadgesPage.swift"):
            self.assertIn("LazyVGrid(columns: L16BadgeColumns.items(typeSize)", read(name))
        self.assertIn("all.count >= 3 && !typeSize.isAccessibilitySize", read("GrowthPages.swift"))

    def test_segments_and_chips_stack(self) -> None:
        self.assertIn("stacked ? AnyLayout(VStackLayout(spacing: 0))", block(read("L16G6Kit.swift"), "struct L16PillTabs: View"))
        self.assertIn("L16StackRow(", block(read("GrowthPages.swift"), "private var metrics: some View"))

    def test_heads_and_their_trailing_parts_stack(self) -> None:
        kit = read("L16G6Kit.swift")
        for name, header in ((kit, "struct L16BigNumber: View"), (kit, "struct L16SecHeader: View"),
                             (read("InvitePage.swift"), "private func monthBlock("), (read("InvitePage.swift"), "private var summary: some View"),
                             (read("ComplaintPage.swift"), "private var historyBlock: some View")):
            with self.subTest(header):
                self.assertIn("L16StackRow(", block(name, header))

    def test_a_word_under_four_figures_shrinks_instead_of_breaking(self) -> None:
        self.assertIn(".minimumScaleFactor(stats.count >= 4 ? 0.7 : 1)", block(read("L16G6Kit.swift"), "struct L16StatGrid: View"))

    def test_rows_and_button_pairs_stack(self) -> None:
        for name, header in (("ComplaintPage.swift", "private func pickerRow("), ("ComplaintPage.swift", "private var failedBanner: some View"),
                             ("CharacterPage.swift", "private func meter("), ("CharacterPage.swift", "private func tickRow("),
                             ("ReportPages.swift", "private func appealCover(")):
            with self.subTest(f"{name} {header}"):
                self.assertIn("L16StackRow(", block(read(name), header))
        self.assertRegex(read("BadgesPage.swift"), r'L16StackRow\(spacing: CheinRadius\.s\) \{\s*CheinButton\(CheinCopy\(zh: "翻面"')

    def test_the_label_of_the_text_field_does_not_lie_on_the_text(self) -> None:
        area = block(read("ReportPages.swift"), "fileprivate struct L16RepTextArea: View")
        self.assertIn("@ScaledMetric(relativeTo: .caption) private var labelRoom", area)
        self.assertIn("max(labelRoom, CheinSpace.titleToContent)", area)


if __name__ == "__main__":
    unittest.main()
