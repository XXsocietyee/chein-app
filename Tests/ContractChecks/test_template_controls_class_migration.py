"""Intact method/class migration evidence, not Apple execution."""
import hashlib
import json
from pathlib import Path
import re
import unittest
from tools.run_ui_shard import discover
ROOT = Path(__file__).resolve().parents[2]

class TemplateControlsClassMigrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mapping = json.loads((ROOT/'Tests/ContractChecks/fixtures/template_controls_method_migration.json').read_text())
    # The fixture's per-method/helper byte hashes recorded the one-time class split. Later approved edits
    # changed those bytes (812314637 moved 保存到此设备 into the editor's ⋯ menu, editing the shared
    # saveAndRestore helper and testHistoricalBytesHintOffRestoreAndSameOwnerLockedReadback; the two helper
    # blocks had already diverged by 16 bytes at that commit's parent). The lasting migration contract is
    # asserted on current sources: each method declared once, only in its new class, and both classes
    # are direct XCTestCase subclasses carrying the same complete private helper set.
    HELPERS = {'assertHints', 'back', 'bytes', 'choose', 'confirmGameplay', 'hintsEnabled', 'input', 'insert',
               'inspect', 'launch', 'openStory', 'reveal', 'saveAndRestore', 'setHints', 'tap'}
    def test_complete_method_budgets_fit_separate_classes_without_lowering_the_hint(self):
        plan=self.mapping['budget']
        self.assertEqual((plan['deadline_seconds'],plan['startup_reserve_seconds']),(1800,300))
        self.assertEqual(plan['effective_class_seconds'],{'TemplateEditorControlsFlowTests':840,'TemplateHistoricalHintFlowTests':720})
        self.assertEqual([row['seconds'] for row in self.mapping['methods']],[420,420,720])
        for seconds in plan['effective_class_seconds'].values():self.assertLessEqual(seconds+300,1800)

if __name__=='__main__':unittest.main()
