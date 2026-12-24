"""Source-wiring checks for the 发起组队 created page; not SwiftUI execution."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
L10 = ROOT / "CheinUI/Sources/L10Teams"


def code(path):
    text = path.read_text()
    return "\n".join(line.split("//", 1)[0] if "://" not in line else line for line in text.splitlines())


class TeamCreatedPageTests(unittest.TestCase):
    def setUp(self):
        self.create = code(L10 / "TeamCreateView.swift")
        self.live = code(L10 / "TeamLiveViews.swift")
        self.created = self.create.split("struct L10TeamCreated: View", 1)[1].split("struct L10TeamCreatedFooter", 1)[0]

    def test_line_under_title_has_size_and_mode_in_both_languages(self):
        self.assertIn('let modeZH: String = inviteOnly ? "仅邀请" : "公开招募"', self.created)
        self.assertIn('let modeEN: String = inviteOnly ? "Invite only" : "Open recruitment"', self.created)
        self.assertIn('zh: "\\(size) 人队伍 · \\(modeZH)", en: "\\(size)-person team · \\(modeEN)"', self.created)

    def test_both_pages_use_the_one_created_view(self):
        self.assertIn("L10TeamCreated(size: size, inviteOnly: inviteOnly, code: sampleCode)", self.create)
        self.assertIn("L10TeamCreated(size: createdSize, inviteOnly: createdInviteOnly, code: inviteCode)", self.live)
        self.assertEqual(self.create.count("L10TeamCreatedFooter {"), 1)
        self.assertEqual(self.live.count("L10TeamCreatedFooter {"), 1)
        self.assertIn('router.to(CheinLink.to("team-detail"), params: ["teamId": String(teamID)])', self.live)

    def test_card_only_with_a_code_and_no_explaining_sentence(self):
        self.assertIn("if let code = Self.shownCode(code) {", self.created)
        self.assertIn("你的队伍邀请码", self.created)
        for gone in ("邀请码稍后可在队伍详情里查看", "把邀请码发给队友", "查看队伍", "onSecondary"):
            self.assertNotIn(gone, self.live.split("struct TeamDetailLiveView", 1)[0])

    def test_sample_code_is_debug_only(self):
        sample = self.create.split("private var sampleCode: String? {", 1)[1].split("\n    }\n", 1)[0]
        self.assertIn("#if DEBUG", sample)
        self.assertIn("#else\n        return nil", sample)
        self.assertNotIn("L10Word.teamCode", self.created)

    def test_one_share_text_for_created_and_detail(self):
        both = self.create + self.live
        self.assertEqual(len(re.findall(r"加入我的队伍", both)), 2)  # named and untitled, both in L10TeamShare
        self.assertIn('"加入我的队伍「\\(name)」，加入码 \\(code)"', self.create)
        self.assertIn("L10TeamShareButton(title: title, code: shown))", self.live)
        self.assertNotIn("ShareLink(", self.live)
        button = self.create.split("struct L10TeamShareButton: View", 1)[1].split("\n}\n", 1)[0]
        self.assertIn('recruiting ? "plus" : "square.and.arrow.up"', button)
        self.assertIn("recruiting ? L10Word.invite : L10Word.share", button)
        self.assertIn("var recruiting = true", button)
        self.assertIn("L10TeamShareButton(title: team.title, code: code, recruiting: !Self.isFull(team))", self.live)

    def test_back_never_reopens_the_form_after_create(self):
        task = self.live.split(".task {", 1)[1].split("await load()", 1)[0]
        self.assertIn("if isCreated { return }", task)
        self.assertIn("guard let picked, case .ready(let sizes) = phase else { return }", self.live)

    def test_live_create_returns_the_team_title(self):
        data = code(ROOT / "App/CheinDataL10TeamsLive.swift")
        self.assertIn("return .created(teamID: teamID, inviteCode: code, title: title)", data)


class TeamCreateFormTests(unittest.TestCase):
    def setUp(self):
        self.create = code(L10 / "TeamCreateView.swift")
        self.live = code(L10 / "TeamLiveViews.swift")

    def test_form_copy_as_approved(self):
        for text in ('"选择场次", en: "Choose a session"', '"关闭后，附近持票玩家可申请"', '"场次已开始"', '"已锁定"', '"组队规则"'):
            self.assertIn(text, self.create)
        for gone in ("为哪一场组队", "只能用邀请码加入", "场次已开始，只能建仅邀请队伍", "游戏结束自动解散"):
            self.assertNotIn(gone, self.create + self.live)

    def test_both_pages_use_the_kit_session_sheet_with_start_time(self):
        self.assertEqual(self.create.count("L10TeamCreateFields.sessionOption("), 1)
        # The start as the sample writes it, in the phone's zone (`L10LiveCopy.registrationStart`).
        self.assertIn("start: L10LiveCopy.registrationStart(row, lang: lang))", self.live)
        self.assertIn("when: pickedStart,", self.live)
        data = code(ROOT / "App/CheinDataL10TeamsLive.swift")
        self.assertIn("started: row.teamStartedNow, start: start,", data)
        self.assertIn("startsAt: startsAt)", data)

    def test_both_empty_cases_are_no_ticket(self):
        self.assertIn('L10TeamCreateNoTicket { router.to(CheinLink.to("activity-list")) }', self.live)
        self.assertIn('L10TeamCreateNoTicket { router.to(CheinLink.to("activity-list")) }', self.create)
        self.assertNotIn("暂无可以组队的报名", self.live)
        empty = self.live.split("case .empty:", 1)[1].split("case .failed:", 1)[0]
        self.assertNotIn("backPrevious", empty)

    def test_help_uses_server_sizes_on_the_live_page(self):
        self.assertIn("L10TeamCreateFields.help(sizes: formSizes)", self.live)


if __name__ == "__main__":
    unittest.main()
