"""mp-mine-b K50 myinvite: a next-page failure is one 没加载出来 · 重试 row where 加载更多 sat (MP scene-member-invite-history wxml:57-59)."""
import json, unittest
from pathlib import Path
W=Path(__file__).resolve().parents[2]
V=(W/'App/SocialInviteHistoryView.swift').read_text()
S=json.loads((W/'Resources/Localizable.xcstrings').read_text())['strings']
class InviteMoreFailedTests(unittest.TestCase):
 def test_one_row_label(self):self.assertIn('failed ? "social.invites.moreFailed" : "wallet.loadMore"',V)
 def test_no_second_inline_card(self):self.assertEqual(V.count('ProfileInviteHistoryIssueView(error: error)\n'),1)
 def test_full_page_issue_kept_for_empty(self):self.assertIn('if let error = model.error, model.pagination.members.isEmpty {',V)
 def test_copy(self):
  l=S['social.invites.moreFailed']['localizations']
  self.assertEqual(l['zh-Hans']['stringUnit']['value'],'没加载出来 · 重试')
  self.assertEqual(l['en']['stringUnit']['value'],"Didn't load · Retry")
if __name__=='__main__':unittest.main()
