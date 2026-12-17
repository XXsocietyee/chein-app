"""Run51 retained-image/shelf source checks only; not runtime evidence."""
from pathlib import Path
import unittest
ROOT = Path(__file__).resolve().parents[2]
def read(name): return (ROOT/name).read_text()

class RetainedShelfUIRegressions(unittest.TestCase):

    def test_row_actions_remain_independent_and_fail_closed(self):
        text = read('App/RetainedImageSelectionView.swift')
        self.assertIn('.buttonStyle(.borderless)', text)
        for expected in ['!model.context.picker.enabled', 'model.context.uploads.locked',
                         'await model.context.uploads.confirm(review)',
                         'model.context.uploads.applyLocally(image, consume: apply)',
                         '.onDisappear { model.leave() }']:
            self.assertIn(expected, text)

    def test_shelf_identity_and_terminal_outcomes_are_exact(self):
        view = read('App/TemplateAuthoringMineView.swift')
        # Row identity is the exact template id in the row identifier (no longer duplicated as an accessibility value).
        self.assertIn('.accessibilityIdentifier("memberTemplate.mine.\\(row.id)")', view)
        self.assertIn('.disabled(!coordinator.canSubmit || locked || busy || !coordinator.rows.contains(row))', view)
        self.assertIn('coordinator.cancelShelfReview()', view)
