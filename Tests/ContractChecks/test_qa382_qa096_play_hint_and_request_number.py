"""QA-382 / QA-096 source checks (the Swift views cannot run here)."""
import json, pathlib, re, unittest
ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def body(source, start, end):
    i = source.index(start)
    return source[i:source.index(end, i + len(start))]


class UnlockedHintIsReadableTests(unittest.TestCase):
    def test_unlocked_hint_text_is_not_covered_or_hidden(self):
        panel = read('App/PlayHelpLadderPanel.swift')
        content = body(panel, 'private func contentView(', 'private func actionText(')
        # State after unlock: row.content is set, so the text is drawn directly, without a cover.
        self.assertIn('Text(verbatim: content)', content)
        for token in ['cySpoiler', 'accessibilityHidden', '.opacity(0', '.blur(']:
            self.assertNotIn(token, content)
        for token in ['revealedLevels', 'revealedBinding']:
            self.assertNotIn(token, panel)

    def test_unlocked_hint_is_announced_once_when_it_arrives(self):
        panel = read('App/PlayHelpLadderPanel.swift')
        self.assertEqual(panel.count('.onChange(of: row.content)'), 1)
        announce = body(panel, 'private func announceUnlocked(', '\n    }\n')
        self.assertIn('guard old == nil, let new', announce)
        self.assertIn('AccessibilityNotification.Announcement(new).post()', announce)

    def test_owned_clue_text_is_shown_directly(self):
        tools = read('App/PlayInPlayTools.swift')
        drawer = body(tools, 'struct PlayClueDrawer', '/// MP 三十秒留白仪式')
        for token in ['cySpoiler', 'revealedClues', 'clueRevealed']:
            self.assertNotIn(token, drawer)

    def test_spoiler_modifier_stays_while_the_motion_catalogue_lists_it(self):
        self.assertIn('.cySpoiler(revealed:hint:)', read('docs/parity-g11/motion.md'))
        self.assertIn('func cySpoiler(revealed: Binding<Bool>, hint: LocalizedStringKey)', read('App/DesignSystem/CYMotionCatalog.swift'))


class PlayCardShowsNoRequestNumberTests(unittest.TestCase):
    def test_play_mapper_never_makes_a_request_number(self):
        mapper = body(read('App/PlayTaskSummaryView.swift'), 'enum PlayTaskStatusCardMapper', 'struct PlayTaskStatusBadge')
        for token in ['"REQ-', '"SYNC-', '"DONE-', '"NODE-', 'requestId: "', 'receiptNo: "', 'draftId: "']:
            self.assertNotIn(token, mapper)
        self.assertNotIn('回执而不重复扣次', mapper)

    def test_wrong_answer_has_one_retry_button_and_unknown_checks_first(self):
        mapper = body(read('App/PlayTaskSummaryView.swift'), 'static func recoveryState(', 'static func routeCompletion(')
        failed = body(mapper, 'case .failed(_, let refusal):', 'case .conflict:')
        self.assertIn('onQueryOriginalReceipt: nil', failed)
        self.assertIn('答案还没咬合，再看看四周……', failed)
        unknown = body(mapper, 'static func unconfirmedState(', '\n    }\n')
        self.assertIn('onQueryOriginalReceipt: onRefresh', unknown)
        self.assertIn('copy.t("结果待确认，请先查看结果。", "Result not confirmed. Check it first.")', unknown)

    def test_card_hides_number_line_and_check_button_when_not_given(self):
        card = read('App/DesignSystem/CYBusinessComponents.swift')
        self.assertIn('case submitting(requestId: String?)', card)
        self.assertIn('onQueryOriginalReceipt: (() -> Void)?', card)
        self.assertIn('if let requestId {\n                    Text("cyTask.retryHint', card)
        self.assertIn('if let onQueryOriginalReceipt {', card)
        self.assertIn('Text("cyTask.submittingPlain")', card)
        self.assertIn('case completed(receiptNo: String?', card)
        self.assertIn('draftId: String?,', card)
        self.assertIn('if let receiptNo {\n                    Text("cyTask.receiptNo', card)
        self.assertIn('if let draftId {\n                    Text("cyTask.draftId', card)

    def test_catalogue_has_the_plain_submitting_text(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        loc = strings['cyTask.submittingPlain']['localizations']
        self.assertEqual(loc['zh-Hans']['stringUnit']['value'], '正在提交')
        self.assertEqual(loc['en']['stringUnit']['value'], 'Submitting')
        self.assertFalse(re.search(r'编号|%@|Reference', loc['zh-Hans']['stringUnit']['value'] + loc['en']['stringUnit']['value']))


if __name__ == '__main__':
    unittest.main()
