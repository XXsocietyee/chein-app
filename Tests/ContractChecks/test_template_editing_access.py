"""Native local-editor controls; these contracts do not execute Apple UI."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class TemplateEditingAccessChecks(unittest.TestCase):
    def test_done_controls_only_release_their_own_focus(self):
        sensor = (ROOT / 'App/TemplateSensorDraftConfigurationView.swift').read_text()
        for source, binding, action, identifier in [
            (sensor, '.focused($focusedParameter, equals: parameter.rawValue)',
             'Button("action.done") { focusedParameter = nil }', 'sensorDraft.keyboardDone')]:
            self.assertIn(binding, source)
            self.assertIn(action, source)
            self.assertIn('ToolbarItemGroup(placement: .keyboard)', source)
            self.assertIn(identifier, source)
            for forbidden in ['UIApplication.shared', 'resignFirstResponder', '.send(', 'URLSession', 'AVAudioSession']:
                self.assertNotIn(forbidden, source)
        self.assertIn('if focusedParameter == parameter.rawValue', sensor)


if __name__ == '__main__': unittest.main()
