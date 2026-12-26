"""games wave 4: the player's tags on the live play page, and what saving a tag says. Source checks, not a Swift build."""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class GamesW4Tags1226(unittest.TestCase):
    def setUp(self):
        self.tags = read('App/PlayLiveTagTools.swift')
        self.views = read('App/PlayPreferenceViews.swift')
        self.question = self.views.split('@MainActor struct PlayOperatingSummaryView:', 1)[0]

    def test_the_page_is_the_existing_summary_on_the_session_coordinator(self):
        self.assertIn('PlayOperatingSummaryView(model: summary, sourceIsCurrent: { source.accepts(', self.tags)
        self.assertIn('session?.playOperatingSummary(topicID: topicID)', self.tags)
        for word in ['"api/', 'URLRequest', 'PlayExperienceService(', 'UserDefaults', '.revoke(']:
            self.assertNotIn(word, self.tags, word)

    def test_a_new_read_of_the_play_opens_the_page_anew(self):
        self.assertIn('if let read = runtime.makeInteractionLifetime()?.identity', self.tags)
        self.assertIn('.id(read)', self.tags)

    def test_the_row_waits_for_an_answer_with_something_in_it(self):
        look = self.tags.split('func look(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('guard !hasSummary,', look)
        self.assertIn('context != looked', look)
        self.assertIn('guard model.issue == nil, let summary = model.summary else { return }', look)
        self.assertIn('if !summary.isEmpty { hasSummary = true }', look)
        self.assertIn('return tags.hasSummary ? AnyView(PlayLiveTagsRow(page: page)) : nil', self.tags)

    def test_saving_a_tag_needs_its_purpose_and_recipient(self):
        self.assertIn('if let tag = model.pendingTag, tag.status == 1 || submission.canDiscloseTag {', self.question)
        self.assertIn('if submission.canDiscloseTag, submission.availableTagValues.count >= 2 {', self.question)
        message = self.question.split('private var tagConfirmMessage: String {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('correctedValue.isEmpty ? model.pendingTag?.value : correctedValue', message)
        self.assertIn('[value, purpose, appLocalized("playx.preference.sendTo \\(recipient)"', message)

    def test_no_tag_code_is_shown(self):
        self.assertNotIn('tag.code', self.views)

    def test_answering_again_needs_questions(self):
        self.assertIn('if !model.steps.isEmpty { Button("playx.preference.answerAgain")', self.question)

    def test_the_revocation_line_names_no_page_without_a_way_in(self):
        entry = json.loads(read('Resources/Localizable.xcstrings'))['strings']['playx.preference.revocable']['localizations']
        self.assertEqual(entry['zh-Hans']['stringUnit']['value'], '保存后可随时撤回。')
        self.assertEqual(entry['en']['stringUnit']['value'], 'You can take it back any time.')

    def test_the_file_is_in_the_project(self):
        project = read('Questify.xcodeproj/project.pbxproj')
        self.assertEqual(project.count('"path" = "App/PlayLiveTagTools.swift";'), 1)
        for ident in ['5F1A7E26C0DE1226D0000001', '5F1A7E26C0DE1226D0000002']:
            self.assertEqual(project.count('\t\t\t\t"%s",\n' % ident), 1)


if __name__ == '__main__':
    unittest.main()
