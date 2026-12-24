#!/usr/bin/env python3
"""Play tasks B (camera, sensors, personal) to the page standard, 12-24.

Source contract assertions only, not Swift execution or runtime proof.
One assertion group per repair that changes behaviour.
"""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text()


def catalogue_value(key, language):
    strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
    return strings[key]['localizations'][language]['stringUnit']['value']


SENSOR = 'App/NativeR2/Games/NativeGameSensorKit.swift'
CAMERA = 'App/NativeR2/Games/CameraKits.swift'
ADVANCED = 'App/PlayAdvancedView.swift'
SPATIAL = 'App/PlayKitSpatialRevealView.swift'


class SensorKitHaptics(unittest.TestCase):
    def test_haptics_go_through_the_service(self):
        source = read(SENSOR)
        self.assertNotIn('.sensoryFeedback(', source)
        for event in ('.impactLight', '.impactMedium', '.sensorQuietWarn', '.sensorCompassAlign', '.success'):
            self.assertIn('.cyHapticEvent(' + event + ', trigger:', source)
        self.assertIn('trigger: kind == .ballShake ? stage.ball.hits : 0, where: CYHapticTransition.increased', source)


class SensorKitRefusedMicrophone(unittest.TestCase):
    def test_refused_microphone_offers_settings_in_both_audio_kits(self):
        source = read(SENSOR)
        self.assertEqual(source.count('micSettingsButton'), 3)  # definition + quiet hold + shout
        quiet = source[source.index('private var quietBoard'):source.index('// MARK: Shout')]
        shout = source[source.index('private var shoutBoard'):source.index('// MARK: Compass')]
        for board in (quiet, shout):
            denied = board[board.index('if micDeniedBeforeStart {'):]
            self.assertLess(denied.index('micSettingsButton'), denied.index('if let issue = stage.issue'))
        button = source[source.index('private var micSettingsButton'):]
        button = button[:button.index('\n    }\n')]
        self.assertIn('NativeGamePermissionView.settingsURL', button)
        self.assertIn('Button("playkit.media.openSettings") { openURL(url) }', button)
        self.assertIn('@Environment(\\.openURL) private var openURL', source)
        self.assertEqual(catalogue_value('playkit.media.openSettings', 'zh-Hans'), '打开设置')


class CompassDialLargeText(unittest.TestCase):
    def test_fixed_dial_caps_text_size(self):
        source = read(SENSOR)
        dial = source[source.index('private var radarDial'):source.index('private var radialAura')]
        self.assertIn('.dynamicTypeSize(...DynamicTypeSize.xxxLarge)', dial)
        self.assertLess(dial.index('.dynamicTypeSize('), dial.index('.frame(width: Self.dialSize, height: Self.dialSize)'))


class CameraKitsHaptics(unittest.TestCase):
    def test_camera_haptics_go_through_the_service(self):
        source = read(CAMERA)
        self.assertNotIn('.sensoryFeedback(', source)
        self.assertIn('.cyHaptic(.success, trigger: uploadedURL != nil, where: CYHapticTransition.isOn)', source)
        self.assertIn('.cyHaptic(.success, trigger: code, where: CYHapticTransition.isSet)', source)
        self.assertIn('.cyHaptic(.success, trigger: appeared, where: CYHapticTransition.isOn)', source)


class PhotoCaptureBarLargeText(unittest.TestCase):
    def test_capture_bar_stacks_at_accessibility_sizes(self):
        source = read(CAMERA)
        self.assertIn('@Environment(\\.dynamicTypeSize) private var dynamicTypeSize', source)
        bar = source[source.index('private var captureBar'):source.index('private var shutterButton')]
        self.assertIn('let stacked = dynamicTypeSize.isAccessibilitySize', bar)
        self.assertIn('AnyLayout(VStackLayout(', bar)
        self.assertIn('AnyLayout(HStackLayout(', bar)
        self.assertEqual(bar.count('shutterButton'), 2)
        self.assertIn('"playkit.photo.library"', bar)
        self.assertIn('"playkit.photo.continueWithout"', bar)
        shutter = source[source.index('private var shutterButton'):source.index('private func takePhoto()')]
        self.assertIn('.accessibilityLabel(Text(LocalizedStringKey(hasPrior ? "playkit.photo.again" : "playkit.photo.capture")))', shutter)
        self.assertIn('.disabled(!enabled || model.busy || !model.supports(.photo))', shutter)
        body = source[source.index('struct CameraPhotoInput'):source.index('private var captureBar')]
        self.assertIn('captureBar', body)
        self.assertNotIn('Circle().fill(CYDS.Tone.text).frame(width: 60, height: 60)', body)


class PlayTaskCopy(unittest.TestCase):
    def test_compass_line_names_no_colour(self):
        # The native needle is amber (green once aligned), never red.
        self.assertEqual(catalogue_value('playkit.compass.how', 'zh-Hans'), '把箭头转到顶上的白线')
        self.assertEqual(catalogue_value('playkit.compass.how', 'en'), 'Turn until the arrow meets the line at the top')

    def test_timed_round_has_no_server_word(self):
        self.assertEqual(catalogue_value('playkit.timedRound', 'zh-Hans'), '限时挑战')
        self.assertEqual(catalogue_value('playkit.timedRound', 'en'), 'Timed challenge')

    def test_album_hides_the_raw_request_id(self):
        source = read(ADVANCED)
        panel = source[source.index('private var albumCapturePanel'):source.index('private var albumIdentity')]
        self.assertNotIn('pending.key', panel)
        self.assertNotIn('playkit.album.requestId', panel)
        self.assertIn('Text("playkit.pendingBoundary")', panel)
        self.assertIn('"playkit.album.reconcile"', panel)


class SpatialTitleLargeText(unittest.TestCase):
    def test_scan_title_wraps(self):
        source = read(SPATIAL)
        bar = source[source.index('private var topBar'):source.index('private var statusCard')]
        self.assertNotIn('.lineLimit(1)', bar)
        self.assertIn('.lineLimit(2)', bar)


if __name__ == '__main__':
    unittest.main()
