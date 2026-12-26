"""games-1226 D: finish, route map, help and recovery pages of a play.

Source checks: the views cannot run here. One test for each repair that changes behaviour.
"""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


def strings(name):
    return json.loads(read('Resources/%s.xcstrings' % name))['strings']


def text(entry, lang):
    return entry['localizations'][lang]['stringUnit']['value']


class HelpTests(unittest.TestCase):
    def test_free_answer_in_a_game_asks_before_it_scores_zero(self):
        sheet = read('App/NativeR2/Games/NativeGameHintSheet.swift')
        tap = between(sheet, 'private func tap(', '\n    }\n')
        self.assertLess(tap.index('row.isAnswer { confirmLevel = row.level; return }'), tap.index('startCharge(row); return'))
        confirm = between(sheet, 'onPrimary: {', 'onSecondary:')
        self.assertIn('if row.state == .free, !row.pending { startCharge(row) } else { use(level) }', confirm)
        panel = between(read('App/PlayHelpLadderPanel.swift'), 'private func tap(', '\n    }\n')
        self.assertIn('row.isAnswer { confirmLevel = row.level; return }', panel)

    def test_shown_content_has_no_enabled_button_and_is_not_dimmed_in_a_game(self):
        row = between(read('App/NativeR2/Games/NativeGameHintSheet.swift'), 'private func layerRow(', '@ViewBuilder private func contentView(')
        self.assertIn('PlayHelpLadderPanel.showsAlready(row)', row)
        self.assertLess(row.index('.disabled('), row.index('contentView(content'))

    def test_failed_reads_can_be_tried_again_without_losing_an_open_request(self):
        for path in ('App/PlayHelpLadderPanel.swift', 'App/NativeR2/Games/NativeGameHintSheet.swift'):
            source = read(path)
            self.assertIn('guard !model.busy else { return }', source, path)
            self.assertIn('await model.load(); model.markSavedRequests()', source, path)
            self.assertIn('playHelp.offline.retry', source, path)
            self.assertIn('PlayHelpReceiptFailure(model: model)', source, path)

    def test_waiting_is_not_an_error_and_haptics_go_through_the_service(self):
        panel = read('App/PlayHelpLadderPanel.swift')
        self.assertEqual(panel.count('case .pending, .pendingNote: return true'), 2)
        self.assertNotIn('.sensoryFeedback(', panel)
        self.assertIn('.cyHaptic(.impactLight, trigger: tick)', panel)
        self.assertIn('CYHaptics.impactMedium.play()', panel)


class RouteMapTests(unittest.TestCase):
    def test_no_action_id_or_foreign_failure_line_for_a_player(self):
        page = read('App/PlayRouteMapView.swift')
        i = page.index('if actionRead != nil {')
        self.assertEqual(page[:i].rstrip().splitlines()[-2].strip(), '#if DEBUG')
        self.assertLess(page.index('Text(verbatim: shownActionRow.actionID)'), page.index('#endif', i))

    def test_a_players_build_sends_no_action_read(self):
        lines = [line.strip() for line in read('App/PlayRouteMapView.swift').splitlines()]
        calls = [i for i, line in enumerate(lines) if line == 'await readThisAction()']
        self.assertEqual(len(calls), 2)
        for i in calls:
            self.assertEqual((lines[i - 1], lines[i + 1]), ('#if DEBUG', '#endif'))

    def test_finished_run_says_so_and_back_is_the_system_back(self):
        page = read('App/PlayRouteMapView.swift')
        self.assertLess(page.index('} else if snapshot.availability == .completed {'), page.index('Text("playRoute.noCurrent")'))
        self.assertNotIn('playRoute.back', page)


class FinishTests(unittest.TestCase):
    def test_nearby_card_offers_tickets_only_when_it_opens(self):
        card = read('App/PlayFinishRouteCardView.swift')
        action = between(card, 'private var actionColumn', '@ViewBuilder private var price')
        self.assertLess(action.index('if destination != nil {'), action.index('playx.finishRoute.action'))
        self.assertNotIn('.lineLimit(', card)

    def test_result_squares_wrap(self):
        grid = between(read('App/PlayFinishLoopSections.swift'), 'private func gridSection(', 'private func gallerySection(')
        self.assertIn('LazyVGrid(columns: [GridItem(.adaptive(minimum: 22, maximum: 22)', grid)

    def test_a_badge_code_is_never_shown(self):
        view = read('App/PlayRewardBadgeViews.swift')
        self.assertNotRegex(view, r'Text\(verbatim: [^)]*\.code')
        self.assertNotRegex(view, r'value: model\.target\.code')
        self.assertIn('$0.name ?? appLocalized("medalDeck.unnamed", locale: locale)', view)


class RecoveryTests(unittest.TestCase):
    def test_server_reason_in_chinese_own_line_otherwise(self):
        helper = between(read('App/PlayRecoveryViews.swift'), 'enum PlayServerText {', '\n}\n')
        self.assertLess(helper.index('LocaleDisplay.isChinese(locale) { return text }'), helper.index('\\\\p{Han}'))
        for path in ('App/PlayTaskSummaryView.swift', 'App/PlayNodeDetailView.swift', 'App/PlaySessionView.swift',
                     'App/PlayHelpLadderPanel.swift', 'App/NativeR2/Games/NativeGameHintSheet.swift'):
            self.assertIn('PlayServerText.', read(path), path)

    def test_a_refusal_never_shows_a_code_or_a_technical_text(self):
        for path in ('App/PlayRecoveryViews.swift', 'App/PlayTaskSummaryView.swift', 'App/PlayNodeDetailView.swift',
                     'App/PlayRetentionLayer.swift', 'App/PlayHelpLadderPanel.swift', 'App/NativeR2/Games/NativeGameHintSheet.swift'):
            view = read(path)
            self.assertIn('PlayServerReason.sentence(', view, path)
            self.assertNotRegex(view, r'PlayServerText\.shown\([^,]*[mM]essage', path)
        helper = between(read('App/PlayRuntimeGapViews.swift'), 'enum PlayServerReason {', '\n}\n')
        self.assertIn('PlayerSafeMessage.display(message) : nil', helper)

    def test_a_closed_stop_keeps_a_reason_on_an_english_page(self):
        helper = between(read('App/PlayRecoveryViews.swift'), 'static func lockReason(', '\n    }\n')
        self.assertLess(helper.index('shown(sent, locale: locale) { return text }'), helper.index('Complete prerequisite stop to unlock'))
        self.assertIn('Waiting for weather condition', helper)

    def test_an_authors_answer_text_stays_and_a_refusal_is_filtered(self):
        self.assertIn('refusal.answerWrong ? refusal.message : PlayServerReason.sentence(refusal.message, locale: locale)', read('App/PlayRecoveryViews.swift'))
        self.assertIn('refusal.answerWrong ? refusal.message : PlayServerReason.sentence(refusal.message, locale: copy.locale)', read('App/PlayTaskSummaryView.swift'))

    def test_run_header_is_grey_not_orange(self):
        self.assertNotIn('.orange', read('App/PlayRetentionLayer.swift'))

    def test_download_page_shows_no_key_and_no_empty_delete(self):
        view = between(read('App/PlayRecoveryViews.swift'), 'struct PlayOfflinePackView', 'struct PlayOfflinePackHost')
        self.assertNotRegex(view, r'Text\(verbatim: [^)]*asset(Key|\.mime)')
        self.assertNotIn('revisionNo', view)
        self.assertLess(view.index('if hasStored {'), view.index('model.clearDownloads()'))
        kinds = strings('PlayRecovery')
        for kind in ('image', 'audio', 'video', 'file'):
            for lang in ('en', 'zh-Hans'):
                self.assertTrue(text(kinds['pack.kind.' + kind], lang))

    def test_unavailable_download_page_can_try_again(self):
        host = read('App/PlayRecoveryViews.swift').split('struct PlayOfflinePackHost', 1)[1]
        self.assertIn('Button { model = make() }', host)


class ReadOnlyPageTests(unittest.TestCase):
    def test_a_page_that_cannot_send_offers_no_answer_controls(self):
        page = read('App/PlayNodeDetailView.swift')
        self.assertIn('} else if availability == .text, model.reader.supportsAnswerSubmission {', page)
        options = between(page, 'ForEach(options.keys.sorted()', 'play.answer.placeholder')
        self.assertLess(options.index('if !model.reader.supportsAnswerSubmission {'), options.index('answer = key'))
        self.assertIn('if let ext = node.externalGame, externalGameSession != nil {', page)
        self.assertNotIn('ext.gameName ?? ext.gameID', page)
        self.assertNotIn('Text(verbatim: mode)', page)
        read_only = between(page, '} else if !model.reader.supportsAnswerSubmission, availability', 'Text("play.answer.readOnly")')
        self.assertIn('availability != .missingQuestion', read_only)


class LargestTextTests(unittest.TestCase):
    def test_rows_stack_at_accessibility_sizes(self):
        for path in ('App/PlayHelpLadderPanel.swift', 'App/PlayFinishLoopSections.swift', 'App/PlayFinishRouteCardView.swift',
                     'App/PlayRetentionLayer.swift', 'App/MPGap/PlayShell/PlayScoreScreenView.swift', 'App/MPGap/PlayShell/PlayPlaceFacts.swift'):
            source = read(path)
            self.assertRegex(source, r'typeSize\.isAccessibilitySize \? AnyLayout\(VStackLayout', path)
        self.assertNotIn('.lineLimit(1)', read('App/PlayRetentionLayer.swift'))


class CopyTests(unittest.TestCase):
    def test_no_developer_words(self):
        rows = {k: v for k, v in strings('Localizable').items() if re.match(r'(playRoute|playRouteCamera|playBadge|playHelp|play\.answer\.readOnly)', k)}
        for name in ('PlayRecovery', 'PlayBranchHistory'):
            rows.update(strings(name))
        for key, entry in rows.items():
            for lang in ('zh-Hans', 'en'):
                unit = entry['localizations'].get(lang, {}).get('stringUnit')
                if unit:
                    self.assertNotRegex(unit['value'], r'相机|会话|编号|服务器校验|作弊|暂未开放|[Cc]amera|cheating|in this session', key)


if __name__ == '__main__':
    unittest.main()
