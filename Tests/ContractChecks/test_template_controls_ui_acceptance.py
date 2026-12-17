"""Supplementary source checks for authored acceptance; not Apple compilation or UI execution."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class TemplateControlsUIAcceptanceChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.fixture = (ROOT / 'App/TemplateAuthoringFixtureSupport.swift').read_text()
        cls.form = (ROOT / 'App/TemplateAuthoringDetailForms.swift').read_text()
        cls.model = (ROOT / 'App/TemplateAuthoringView.swift').read_text()

    def test_debug_fixture_seeds_only_source_and_probe_observes_coordinator(self):
        self.assertTrue(self.fixture.startswith('#if DEBUG\n'))
        for env, target in [
            ('rules-raw', 'seed.ruleInstructions = raw'),
            ('story-raw', 'seed.storyJson = raw; seed.storyTimelineEdited = nil'),
            ('story-text', 'seed.storyText = text'),
            ('hint1', 'seed.hint1 = text'), ('hint2', 'seed.hint2 = text'),
            ('answer-reveal', 'seed.answerReveal = text'),
        ]:
            self.assertIn('environment["--template-author-' + env + '"]', self.fixture)
            self.assertIn(target, self.fixture)
        for token in ['draft: coordinator.draft', 'requestCount: transport.requests.count',
                      'locked: coordinator.locked', 'state: String(describing: coordinator.state)',
                      'inspectionSequence += 1', 'TemplateAuthoringMemoryStorage()']:
            self.assertIn(token, self.fixture)
        # No fixture lock shortcut or live HTTP transport is added for these journeys.
        self.assertNotIn('func lock', self.fixture)
        self.assertNotIn('URLSession', self.fixture)
        self.assertNotIn('savePending(', self.fixture)

    def test_story_ids_resolve_rows_without_changing_stable_row_identity(self):
        for token in ['ForEach(Array(editor.visibleBeats.enumerated()), id: \\.element.id)',
                      'accessibilityPrefix: "templateStory.beat.\\(index)"',
                      '.accessibilityIdentifier("templateStory.open")',
                      '.accessibilityIdentifier("templateStory.summary")',
                      '.accessibilityIdentifier("templateStory.beat.\\(index).imageCount")']:
            self.assertIn(token, self.form)
        for suffix in ['tag', 'text', 'images']:
            self.assertIn('accessibilityPrefix.map { $0 + ".' + suffix + '" }', self.form)
        self.assertIn('accessibilityIdentifier(accessibilityID ?? "templateAuthor.field." + key)', self.model)
        self.assertIn('accessibilityID: String? = nil', self.model)
        self.assertIn('var accessibilityPrefix: String? = nil', self.form)

    def test_local_save_restore_clear_and_locked_readback_are_observed_not_seeded(self):
        # The final base must contain the accepted visibility/edit-permission separation.
        hints = (ROOT / 'App/TemplateLegacyHintFields.swift').read_text()
        self.assertIn('canReadLegacyHints && coordinator.session == session', hints)
        self.assertIn('guard self.canEdit, self.legacyHintLeaseIsCurrent', hints)
        self.assertIn('var canReadLegacyHints: Bool', self.model)
        self.assertIn('var canReadStoryDraft: Bool', self.model)
        self.assertIn('if let issue = editor.visibleIssueKey', self.form)
        self.assertIn('transport = .init(scenario:', self.fixture)


if __name__ == '__main__':
    unittest.main()
