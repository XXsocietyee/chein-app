"""games-1226: player tools and team sheets during a play. Source checks only; no Swift is compiled or run."""
from pathlib import Path
import json
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / 'App'
ROAM = APP / 'MPGap/PlayRoam'


class PlayTools1226(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tools = (APP / 'PlayInPlayTools.swift').read_text()
        cls.sheet = (ROAM / 'PlayToolsAndLeadSheetView.swift').read_text()
        cls.board = (ROAM / 'PlayCompanionBoardView.swift').read_text()
        cls.player, cls.circle = (APP / 'PlayPlayerAndCircleViews.swift').read_text().split('@MainActor struct PlayCircleView:', 1)
        cls.plan = (APP / 'PlaySharedPlanLifecycleView.swift').read_text()
        cls.advanced = (APP / 'PlayAdvancedView.swift').read_text()
        cls.team = (APP / 'PlayAdvancedTeamViews.swift').read_text()
        cls.strings = json.loads((ROOT / 'Resources/Localizable.xcstrings').read_text())['strings']

    def text(self, key):
        rows = self.strings[key]['localizations']
        return rows['zh-Hans']['stringUnit']['value'], rows['en']['stringUnit']['value']

    def test_clue_drawer_has_loading_failure_retry_and_a_close_button(self):
        drawer = self.tools.split('@MainActor struct PlayClueDrawer', 1)[1].split('/// MP 三十秒留白仪式', 1)[0]
        for part in ['play.clues.loading', 'play.clues.failed', 'play.clues.retry', 'play.clues.done',
                     'if readState == .settled && clues.isEmpty && evidence.isEmpty']:
            self.assertIn(part, drawer)
        toolbar = drawer.split('.toolbar {', 1)[1]
        close = toolbar.split('if !pushed {', 1)[1].split('if let openBackpack {', 1)[0]
        self.assertIn('ToolbarItem(placement: .cancellationAction) {', close)
        self.assertIn('Button("action.close") { dismiss() }', close)
        self.assertEqual(drawer.count('dismiss()'), 1)
        self.assertIn('ToolbarItem(placement: .topBarTrailing) {', toolbar)
        self.assertIn('.task { await read() }', drawer)

    def test_refusal_tip_goes_through_the_safe_text_filter(self):
        self.assertIn('PlayerSafeMessage.display(refusal.tip)', self.advanced)
        self.assertNotIn('return refusal.tip', self.advanced)

    def test_dock_falls_back_to_symbols_and_ritual_scrolls(self):
        self.assertIn('if titled { Label(title, systemImage: symbol).labelStyle(.titleAndIcon) }', self.tools)
        self.assertIn('else { Label(title, systemImage: symbol).labelStyle(.iconOnly) }', self.tools)
        self.assertRegex(self.tools, r'ViewThatFits\(in: \.vertical\) \{\s+ritualContent\s+ScrollView \{ ritualContent')

    def test_haptics_go_through_the_service(self):
        for source in [self.tools, self.sheet, self.player, self.circle, self.plan, self.advanced, self.team]:
            self.assertNotIn('.sensoryFeedback(', source)

    def test_broadcast_line_is_not_announced_as_success(self):
        self.assertNotIn('.cyFeedback(.success, trigger: broadcastNote)', self.sheet)
        self.assertIn('AccessibilityNotification.Announcement(note).post()', self.sheet)

    def test_no_wire_value_on_the_player_page(self):
        self.assertNotIn('Text(verbatim: receipt.outcome)', self.player)
        self.assertNotIn('Text(verbatim: completion)', self.player)
        self.assertNotIn('Text(verbatim: state.playKit[kind]["title"].text ?? kind)', self.advanced)
        self.assertNotIn('playkit.version', self.team)
        self.assertIn('PlayPlayerRoleName.display(member.roleCode, locale: locale)',
                      (APP / 'PlayPlayerTeamStatusView.swift').read_text())

    def test_refused_circle_can_be_read_again_and_has_no_empty_copy_button(self):
        self.assertIn('playx.circle.reloadRefused', self.circle)
        self.assertIn('} else if value.isEmpty {', self.circle)

    def test_read_only_plan_draws_no_write_control_and_no_endless_loading(self):
        for gate in ['.intent, row: row', 'action, row: row', 'action', '.vote', '.accept']:
            self.assertIn('if model.writesEnabled, p.allows(' + gate + ')', self.plan)
        self.assertIsNone(re.search(r'(?<!model\.writesEnabled, )\bp\.allows\([^)]*\) \{', self.plan))
        self.assertIn('if model.writesEnabled, row.started, row.operationNodeID != nil', self.plan)
        self.assertNotIn('else { Text("sharedPlan.loading") }', self.plan)
        self.assertIn('sharedPlan.failed', self.plan)

    def test_pass_card_never_offers_a_pass_it_cannot_open(self):
        card = (ROAM / 'PlayEmptyStateCard.swift').read_text()
        self.assertLess(card.index('case .needPass where passRoute == nil:'), card.index('Text("playx.empty.getPass")'))

    def test_copy_has_no_developer_words_and_does_not_name_a_missing_button(self):
        for key in ['advancedTeam.progress', 'advancedTeam.auto', 'advancedTeam.leader', 'advancedTeam.leaderOnly',
                    'advancedTeam.turnsRecorded', 'playx.advanced.authority', 'playx.advanced.continue',
                    'playx.leadBar.leader', 'sharedPlan.writesOff']:
            zh, en = self.text(key)
            for word in ['服务器', '更多', '尚未更新', '基础任务']:
                self.assertNotIn(word, zh, key)
            for word in ['server', 'under More', "aren't open", 'base task', 'Confirmed status']:
                self.assertNotIn(word.lower(), en.lower(), key)


if __name__ == '__main__':
    unittest.main()
