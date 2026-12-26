"""games-1226 C: backpack, records and story items of a play. Source checks, not a Swift build."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


BAG = read('App/PlayThemeBackpackView.swift')
TEAM = read('App/PlayTeamBackpackView.swift')
RECORDS = read('App/PlayThemeRecordsView.swift')
REPLAY = read('App/PlayThemePresentation.swift')
GAP = read('App/PlayRuntimeGapViews.swift')
STRINGS = json.loads(read('Resources/Localizable.xcstrings'))['strings']


def value(key, language):
    return STRINGS[key]['localizations'][language]['stringUnit']['value']


class PlayItemsTests(unittest.TestCase):
    def test_team_read_runs_on_the_list_not_on_an_empty_row(self):
        self.assertIn('.modifier(PlayTeamBackpackHost(page: team))', BAG)
        sections = TEAM.split('struct PlayTeamBackpackSections: View {', 1)[1].split('/// `coop-help` popup', 1)[0]
        self.assertNotRegex(sections, r'\.task\b')
        self.assertNotIn('.cySheet(', sections)

    def test_backpack_draws_no_button_that_does_nothing(self):
        self.assertNotIn('gameplay.openChallengeNode(', BAG)
        self.assertLess(BAG.index('if Self.runsHere(row, opensStops: openStop != nil) {'), BAG.index('{ tapTask(row, index: idx, gameplay: gameplay) }'))
        sync = BAG.split('private func syncZeroHP() async {', 1)[1].split('let outcome =', 1)[0]
        self.assertEqual(sync.count('zeroSyncNotSent(); return'), 3)

    def test_tasks_tab_can_be_read_again(self):
        self.assertIn('retryIdentifier: "playx.backpack.game.retry"', BAG)
        sync = BAG.split('private func syncLiveGameplay() async {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('let client = gap.client() else { liveTasks = .unavailable; return }', sync)
        self.assertIn('liveTasks = .failed(message)', sync)
        unavailable = BAG.split('case .unavailable:\n            CYEmptyStateView(systemImage: "checklist"', 1)[1].split('case .failed', 1)[0]
        self.assertNotIn('etry', unavailable)

    def test_a_failed_pull_keeps_what_is_shown(self):
        self.assertIn('.refreshable { await model.refresh() }', RECORDS)
        self.assertIn('case .refreshFailed: "play.refreshFailed"', RECORDS)
        self.assertEqual(TEAM.count('"play.refreshFailed"'), 3)
        self.assertIn('reload: { await page.reread(runtimeGap) }', TEAM)
        self.assertEqual(value('play.refreshFailed', 'zh-Hans'), '刷新失败，请重试')

    def test_help_list_can_be_read_again_and_closed(self):
        self.assertIn('.accessibilityIdentifier("playTeam.help.retry")', TEAM)
        self.assertIn('guard let flow = help, flow.busyLevel == nil else { return false }', TEAM)

    def test_team_command_shows_no_code_and_asks_before_a_discard(self):
        for gone in ('receipt.outcome', 'receipt.receiptID', 'receipt.revision', 'PlayTeamCommandInterpretation.dash'):
            self.assertNotIn(gone, TEAM)
        self.assertIn('.confirmationDialog("play.teamBackpack.discardAsk"', TEAM)
        self.assertEqual(TEAM.count('model.discard(item.id)'), 1)
        self.assertIn('model.phase != .ready)', TEAM)

    def test_records_errors_carry_their_retry(self):
        self.assertIn('retryIdentifier: "playx.themeRecords.more"', RECORDS)
        self.assertIn('retryIdentifier: "playx.themeRecords.retryCard"', RECORDS)
        self.assertIn('if issue == .teamCardMissing { await model.open() }', RECORDS)

    def test_replay_loads_on_the_list_and_says_the_outcome(self):
        self.assertIn('.task(id: model.cardSessionID) { await replay.load(', RECORDS)
        for key in ('mpd.replay.started', 'mpd.replay.failed', 'mpd.replay.unconfirmed'):
            self.assertIn('line("' + key + '"', REPLAY)
            self.assertNotIn('—', value(key, 'zh-Hans') + value(key, 'en'))

    def test_server_reason_is_never_shown_raw(self):
        self.assertIn('chinese ? (PlayerSafeMessage.display(message) ?? own) : own', GAP)
        self.assertNotIn('Text(verbatim: model.disabledReason)', GAP)
        self.assertNotIn('error = read.error', GAP)

    def test_copy_has_no_developer_words(self):
        for key in ('playx.backpack.gameUnavailable', 'playx.backpack.unavailable', 'playx.backpack.clueImages %lld',
                    'playx.os.private', 'play.teamBackpack.refused', 'play.teamBackpack.unknown', 'play.teamBackpack.applied'):
            text = value(key, 'zh-Hans') + ' ' + value(key, 'en').lower()
            for word in ('未开放', '当前版本', '构建', 'version', 'build', 'command'):
                self.assertNotIn(word, text, key)


if __name__ == '__main__':
    unittest.main()
