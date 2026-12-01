"""mp-mine-b (P44, 20:40 sweep): 我的 draws 记录 + 徽章 between the identity card and the 项目/帖文/成就/关于 tabs."""
import json, unittest
from pathlib import Path
W=Path(__file__).resolve().parents[2]
A=(W/'App/AccountView.swift').read_text()
F=(W/'App/DesignFixtures/D2Fixtures.swift').read_text()
S=json.loads((W/'Resources/Localizable.xcstrings').read_text())['strings']
class RecordsRowTests(unittest.TestCase):
 def test_order_card_records_tabs(self):
  card=A.index('MemberIdentityCardSection(account: account'); rec=A.index('MemberRecordsSection('); tabs=A.index('account.mine.tabs')
  self.assertLess(card,rec); self.assertLess(rec,tabs)
 def test_fixture_mirrors_order(self):
  self.assertLess(F.index('MemberRecordsContent('),F.index('account.mine.tabs'))
 def test_strings_both_languages(self):
  for k in ('member.records.title','member.records.distance','member.records.walks','member.records.empty','member.records.empty.action','member.records.badges.empty','member.records.badge.locked'):
   loc=S[k]['localizations'];self.assertTrue(loc['en']['stringUnit']['value']);self.assertTrue(loc['zh-Hans']['stringUnit']['value'])
if __name__=='__main__':unittest.main()
