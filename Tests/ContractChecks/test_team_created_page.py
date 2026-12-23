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
        self.assertIn("L10TeamCreated(size: size, inviteOnly: inviteOnly, code: code)", self.live)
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
        self.assertIn("L10TeamShareButton(title: title, code: code)", self.live)
        self.assertIn("L10TeamShareButton(title: team.title, code: code)", self.live)
        self.assertNotIn("ShareLink(", self.live)

    def test_back_never_reopens_the_form_after_create(self):
        task = self.live.split(".task {", 1)[1].split("await load()", 1)[0]
        self.assertIn("if isCreated { return }", task)
        self.assertIn("guard let picked, case .ready(let sizes) = phase else { return }", self.live)

    def test_live_create_returns_the_team_title(self):
        data = code(ROOT / "App/CheinDataL10TeamsLive.swift")
        self.assertIn("return .created(teamID: teamID, inviteCode: code, title: title)", data)


if __name__ == "__main__":
    unittest.main()
