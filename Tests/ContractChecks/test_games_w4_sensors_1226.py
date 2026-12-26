"""games-w4 job 3: sensor stops keep a way on when the sensor does not work.

Source checks only; nothing is compiled or run here.
"""
from pathlib import Path
import json
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


KIT = read('App/NativeR2/Games/NativeGameSensorKit.swift')
STAGE = read('App/PlayKitSensorChallengeView.swift')
PROVIDER = read('App/PlayKitNativeSensorProvider.swift')


class SensorStops(unittest.TestCase):
    def test_a_refusal_outlives_the_answer_to_its_report(self):
        interrupt = between(STAGE, 'func interrupt(_ error: PlayKitSensorError) {', '\n    }\n')
        self.assertIn('if phase != .interrupted || error != .interrupted { issue = error }', interrupt)

    def test_an_answered_run_is_not_called_interrupted(self):
        update = between(STAGE, 'func updateRevision(', '\n    }\n')
        self.assertIn('let answered = phase == .measured', update)
        self.assertIn('if answered { phase = .idle; issue = nil }', update)

    def test_the_drift_report_marks_its_run_before_it_is_sent(self):
        drift = between(KIT, 'struct NativeCompassDriftReport: ViewModifier {', '\n}\n')
        self.assertIn('!stage.byHand', drift)
        self.assertLess(drift.index('stage.reportsWhileRunning()'), drift.index('report?(false)'))
        self.assertIn('if reportOut, phase == .running, keepsCompass(segment) {', STAGE)

    def test_the_dial_by_hand_comes_only_after_a_failed_compass(self):
        rule = between(KIT, 'private var showsHand: Bool {', '\n    }\n')
        for part in ('kind == .compass && handOffered', '!skipped', 'segment["done"].bool != true'):
            self.assertIn(part, rule)
        self.assertEqual(KIT.count('handOffered = true'), 1)
        self.assertIn('if kind == .compass, let next, Self.offersHand(after: next) { handOffered = true }', KIT)
        begin = between(STAGE, 'func beginByHand(', '\n    }\n')
        self.assertIn('guard kind == .compass,', begin)
        self.assertIn('compass.target - 130', begin)

    def test_the_hand_controls_are_the_systems(self):
        view = between(KIT, 'struct NativeCompassHandControls: View {', '\n}\n')
        self.assertIn('Slider(value:', view)
        self.assertIn('minHeight: CYSpacing.minTouchTarget', view)
        self.assertIn('AnyLayout(VStackLayout(', view)
        self.assertNotIn('DragGesture', view)

    def test_the_first_start_after_allowing_waits_for_the_app(self):
        prepare = between(PROVIDER, 'func prepare(_ kind: PlayKitSensorKind) async throws {', '\n    }\n')
        self.assertEqual(prepare.count('await waitUntilActive()'), 2)
        self.assertLess(prepare.rindex('await waitUntilActive()'), prepare.rindex('applicationState == .active'))

    def test_copy(self):
        entry = json.loads(read('Resources/Localizable.xcstrings'))['strings']['playkit.compass.byHand']['localizations']
        self.assertEqual(entry['zh-Hans']['stringUnit']['value'], '改用手动操作')
        self.assertEqual(entry['en']['stringUnit']['value'], 'Turn the dial by hand')


if __name__ == '__main__':
    unittest.main()
