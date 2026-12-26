"""QA-567: everything that waits for `ColdStartAfterFirstFrame` needs the app root to open it."""
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class StartGate(unittest.TestCase):
    def test_the_app_root_opens_the_gate(self):
        app = (ROOT / 'App/QuestifyApp.swift').read_text()
        body = app[app.index('var body: some Scene'):app.index('@ViewBuilder private var appRoot')]
        code = re.sub(r'//[^\n]*', '', body)
        self.assertEqual(code.count('.modifier(ColdStartDeferredLaunch())'), 1)

    def test_the_modifier_opens_after_the_first_appearance(self):
        gate = (ROOT / 'App/ColdStartAfterFirstFrame.swift').read_text()
        self.assertIn('DispatchQueue.main.async { ColdStartAfterFirstFrame.open() }', gate)


if __name__ == '__main__':
    unittest.main()
