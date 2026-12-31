"""games-w6 job 4: special games with a sensor, a clock or the camera, as in the mini-program.

Source checks only; nothing is compiled or run here.
"""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


def between(text, start, end):
    return text.split(start, 1)[1].split(end, 1)[0]


TIMED = read('App/NativeR2/Games/NativeGameTimedKit.swift')
SENSOR = read('App/NativeR2/Games/NativeGameSensorKit.swift')
CAMERA = read('App/NativeR2/Games/CameraKits.swift')
SPATIAL = read('App/PlayKitSpatialRevealView.swift')
STRINGS = json.loads(read('Resources/Localizable.xcstrings'))['strings']


def words(key):
    entry = STRINGS[key]['localizations']
    return tuple(entry[lang]['stringUnit']['value'] for lang in ('zh-Hans', 'en'))


class Countdown(unittest.TestCase):
    def test_the_lock_screen_does_not_end_it(self):
        self.assertIn('if value != .active, kind != .countdown { interrupt() }', TIMED)
        self.assertIn('if kind != .countdown { childReset = UUID() }', read('App/PlayKitScreen.swift'))

    def test_zero_is_reported_once_the_page_can_send(self):
        self.assertIn('.onChange(of: countdownDue && enabled) { _, ready in', TIMED)
        clock = between(TIMED, 'else if kind == .countdown {', '} else {')
        self.assertIn('countdownDue = true', clock)
        self.assertNotIn('finishCountdown', clock)
        self.assertIn('countdownDue = false', between(TIMED, 'private func interrupt() {', '\n    }\n'))


class StopwatchAndTyping(unittest.TestCase):
    def test_no_count_in(self):
        self.assertNotIn('runCountIn', TIMED)
        self.assertNotIn('countIn', TIMED)

    def test_every_hidden_figure_uses_the_one_limit(self):
        self.assertNotIn('>= 1000', TIMED)
        self.assertEqual(TIMED.count('hideAfterMs'), 5)  # definition, stage value, figure, line, small clock
        self.assertEqual(words('playkit.stopwatch.capOn'), ('3 秒后数字会藏起来', 'The numbers hide after 3 seconds'))

    def test_both_skins_keep_typing_neutral_until_confirmed(self):
        self.assertEqual(TIMED.count('.onChange(of: input)'), 2)
        self.assertNotIn('submitExactText(', TIMED)
        self.assertNotIn('Self.typedExactly(', TIMED)
        self.assertNotIn('typeInPrompt.hasPrefix(input)', TIMED)
        self.assertIn('if kind == .typeIn, timing.phase == .measured { reviewMeasurement() }', TIMED)
        self.assertIn('requestReview("SUBMIT_TYPE_IN", ["text": .string(input)', TIMED)
        self.assertIn('Button("确认")', read('App/PlayKitScreen.swift'))


class BallPushes(unittest.TestCase):
    def test_four_spoken_system_buttons_while_the_ball_runs(self):
        view = between(SENSOR, 'struct NativeBallPushes: View {', '\n}\n')
        self.assertIn('if stage.phase == .running {', view)
        self.assertNotIn('stage.ball.', view)
        self.assertIn('.buttonStyle(.cy(.secondary))', view)
        self.assertIn('.accessibilityLabel(Text(label))', view)
        for way, text in {'left': ('向左推', 'Push left'), 'up': ('向上推', 'Push up'),
                          'down': ('向下推', 'Push down'), 'right': ('向右推', 'Push right')}.items():
            self.assertIn('"playkit.ball.push.' + way + '"', view)
            self.assertEqual(words('playkit.ball.push.' + way), text)


class BallRollsDownhill(unittest.TestCase):
    def test_core_motion_axes_are_turned_for_the_run(self):
        self.assertIn('x: reading.acceleration.x * g, y: reading.acceleration.y * g', read('App/PlayKitNativeSensorProvider.swift'))
        self.assertIn('ball.ingest(x: -x, y: -y,', read('App/PlayKitSensorChallengeView.swift'))


class ScanFromAPicture(unittest.TestCase):
    def test_the_system_picker_and_the_same_submit(self):
        view = between(CAMERA, 'struct CameraScanInput: View {', '// MARK: - Album')
        self.assertIn('.photosPicker(isPresented: $choosingPicture, selection: $picture, matching: .images)', view)
        read_picture = between(view, 'private func readPicture(', '\n    }\n')
        self.assertIn('liveCode = (expected, found)', read_picture)
        self.assertNotIn('upload', read_picture)
        self.assertEqual(words('playkit.scan.noCode'), ('没读到码', 'No code found'))


class ARInterruption(unittest.TestCase):
    def test_a_call_is_no_failure(self):
        stopped = between(SPATIAL, 'func sessionWasInterrupted(', '\n        }\n')
        self.assertIn('self.onInterrupted()', stopped)
        self.assertNotIn('onFailure', stopped)
        self.assertIn('interrupted: { prepared = nil })', SPATIAL)
        self.assertIn('self.onFailure()', between(SPATIAL, 'didFailWithError error: Error) {', '\n        }\n'))


if __name__ == '__main__':
    unittest.main()
