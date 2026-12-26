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


class SensorSamplesRedrawOnlyTheirOwnView(unittest.TestCase):
    def test_the_whole_screen_reads_no_live_run(self):
        source = read(SENSOR)
        body = source[source.index('    var body: some View {\n        container(AnyView(rows))'):source.index('/// Permission denied / no sensor')]
        for run in ('stage.ball', 'stage.quiet', 'stage.shout', 'stage.compass'):
            self.assertNotIn(run, '\n'.join(l.split('//', 1)[0] for l in body.splitlines()))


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
        dial = source[source.index('struct NativeCompassDial'):source.index('private var northMark')]
        self.assertIn('.dynamicTypeSize(...DynamicTypeSize.xxxLarge)', dial)
        self.assertLess(dial.index('.dynamicTypeSize('), dial.index('.frame(width: Self.dialSize, height: Self.dialSize)'))


class CompassDrawnAsTheApprovedHTML(unittest.TestCase):
    """Games lead 12-24, item 1: `K.compass` — 200 pt ring, 2 pt at 30 % white, N, two-tone needle, no colour."""

    def dial(self):
        source = read(SENSOR)
        return source[source.index('struct NativeCompassDial'):source.index('/// MP `cy-play-calibrate`')]

    def test_ring_needle_and_north(self):
        dial = self.dial()
        self.assertIn('private static let dialSize: CGFloat = 200', dial)
        self.assertIn('.strokeBorder(Color.primary.opacity(aligned ? 1 : 0.3), lineWidth: 2)', dial)
        self.assertIn('Text(verbatim: "N")', dial)
        self.assertIn('Rectangle().fill(Color.primary)', dial)
        self.assertIn('Rectangle().fill(Color.gray)', dial)
        self.assertIn('.frame(width: 4, height: Self.needleLength)', dial)

    def test_no_colour_glow_or_glass(self):
        dial = self.dial()
        for banned in ('NativeSensorTone', 'amber', '.blur(', '.shadow(', 'cyGlass', 'RadialGradient', 'LinearGradient'):
            self.assertNotIn(banned, dial)
        source = read(SENSOR)
        board = source[source.index('private var compassBoard'):source.index('/// MP `g-figure` for the audio kits')]
        self.assertNotIn('NativeSensorTone', board)
        stage = source[source.index('private var compassUnavailableStage'):source.index('private var retry:')]
        self.assertNotIn('cyGlass', stage)
        self.assertNotIn('NativeSensorTone', stage)

    def test_reduce_motion_and_one_voiceover_element(self):
        dial = self.dial()
        self.assertEqual(dial.count('.animation(reduceMotion ? nil : CYMotion.track'), 2)
        self.assertIn('.accessibilityElement(children: .ignore)', dial)
        self.assertIn('.accessibilityLabel(Text("playkit.compass.dial"))', dial)

    def test_aligned_haptic_kept(self):
        self.assertIn('.cyHapticEvent(.sensorCompassAlign, trigger: kind == .compass && stage.compass.aligned', read(SENSOR))

    def test_html_line(self):
        self.assertEqual(catalogue_value('playkit.compass.safe', 'zh-Hans'), '转动手机 · 注意脚下和车辆')
        self.assertEqual(catalogue_value('playkit.compass.safe', 'en'), 'Turn your phone · Watch your step and traffic')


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
        # The needle is white and grey; there is no line at the top of the ring.
        self.assertEqual(catalogue_value('playkit.compass.how', 'zh-Hans'), '把箭头转到正上方')
        self.assertEqual(catalogue_value('playkit.compass.how', 'en'), 'Turn until the arrow points straight up')

    def test_timed_round_has_no_server_word(self):
        self.assertEqual(catalogue_value('playkit.timedRound', 'zh-Hans'), '限时挑战')
        self.assertEqual(catalogue_value('playkit.timedRound', 'en'), 'Timed challenge')

    def test_album_hides_the_raw_request_id(self):
        source = read(ADVANCED)
        panel = source[source.index('private var albumCapturePanel'):source.index('private var albumIdentity')]
        self.assertNotIn('pending.key', panel)
        self.assertNotIn('playkit.album.requestId', panel)
        # The waiting line and its button come from the status above every sheet kit (test_games_w5_kits_1226).
        self.assertIn('PlayKitSheetStatus(model: model, kit: sheet.key)', source)
        status = read('App/PlayKitG5KitSupport.swift')
        status = status[status.index('struct PlayKitWayOnButton'):]
        self.assertIn('Text("playkit.pendingBoundary")', status)
        self.assertIn('"playkit." + kit + ".reconcile"', status)
        self.assertNotIn('pending.key', status)


class SpatialTitleLargeText(unittest.TestCase):
    def test_scan_title_wraps(self):
        source = read(SPATIAL)
        bar = source[source.index('private var topBar'):source.index('private var statusCard')]
        self.assertNotIn('.lineLimit(1)', bar)
        self.assertIn('.lineLimit(2)', bar)


class ScanViewfinder(unittest.TestCase):
    """Games lead 12-24, items 2 and 3."""

    def test_viewfinder_box_above_scan_button(self):
        source = read(CAMERA)
        box = source[source.index('private struct CameraScanViewfinder'):source.index('private struct CameraScanBubble')]
        self.assertIn('private static let height: CGFloat = 240', box)
        self.assertEqual(box.count('RoundedRectangle(cornerRadius: 22, style: .continuous)'), 3)
        self.assertIn('.fill(Color.black)', box)
        self.assertIn('.frame(width: 170, height: 170)', box)
        self.assertIn('Rectangle().fill(Color.white)', box)
        self.assertIn('.accessibilityHidden(true)', box)
        self.assertIn('.onAppear { sweep(!reduceMotion) }', box)
        self.assertIn('withTransaction(still) { sweeping = false }', box)
        scan = source[source.index('struct CameraScanInput'):source.index('// MARK: - Album')]
        body = scan[scan.index('var body: some View'):]
        self.assertLess(body.index('CameraScanViewfinder()'), body.index('scanButton.buttonStyle('))

    def test_a_refused_camera_leads_to_settings_and_no_button_does_nothing(self):
        source = read(CAMERA)
        way = source[source.index('private var noCameraWayOn'):source.index('var body: some View {\n        // One row carries the cover')]
        self.assertIn('Label("playkit.camera.gated", systemImage: "camera")', way)
        self.assertLess(way.index('CameraKitSettings.cameraRefused'), way.index('Button("playkit.scan.goSettings")'))
        # a refresh reads the server and cannot bring a camera back (review, 12-24)
        self.assertNotIn('playx.refresh', source)
        self.assertIn('Button("playkit.scan.goSettings") { openURL(url) }', way)
        self.assertIn('return status == .denied || status == .restricted', source)
        self.assertIn('import AVFoundation', source)


class SpatialPurposeAndHaptic(unittest.TestCase):
    """Games lead 12-24, items 4 and 5."""

    def test_purpose_is_one_short_sentence(self):
        zh = catalogue_value('playkitSpatial.purposeDetail', 'zh-Hans')
        en = catalogue_value('playkitSpatial.purposeDetail', 'en')
        self.assertEqual(zh, '相机用来把作品放进眼前的画面。')
        self.assertEqual(en, 'The camera places the artwork in your view.')
        self.assertNotIn('上传', zh)
        self.assertEqual(zh.count('。'), 1)

    def test_haptic_after_the_camera_cover_closed(self):
        source = read(SPATIAL)
        host = source[source.index('struct PlayKitSpatialSurfaceHost'):source.index('private var topBar')]
        self.assertNotIn('cyHaptic', host)
        self.assertIn('if next == .placed { onPlaced?() }', host)
        button = source[source.index('struct PlayKitSpatialRevealButton'):source.index('enum PlayKitSpatialCamera')]
        dismiss = button[button.index('.cyFullScreenCover(item: $prepared, onDismiss: {'):button.index('}) { item in')]
        self.assertIn('guard placedInSession else { return }', dismiss)
        self.assertIn('CYHaptics.success.play()', dismiss)
        self.assertIn('onPlaced: { placedInSession = true }', button)


class StopPackWayOn(unittest.TestCase):
    """Games lead 12-24, item 6."""

    def test_no_phase_row_and_unknown_kit_refresh(self):
        source = read(ADVANCED)
        self.assertNotIn('LabeledContent("playx.state")', source)
        self.assertNotIn('playx.advanced.specialGate', source)
        unknown = source[source.index('PlayAdvancedKitSheet.ownKeys.contains($0)'):source.index('if state.isMultiplayer')]
        self.assertIn('Text("playx.stop.cannotComplete")', unknown)
        self.assertIn('CYPillButton("playx.refresh", style: .secondary, systemImage: "arrow.clockwise")', unknown)
        self.assertIn('Task { await model.refreshAuthoritative() }', unknown)


class BallShakeNotices(unittest.TestCase):
    """Games lead 12-24, item 7: no 重新开始会重新校准 explanations."""

    def test_notices_are_short(self):
        expected = {
            'playkit.ball.notice.interrupted': ('本次已中断', 'This run was interrupted'),
            'playkit.ball.notice.readLost': ('动作读取已中断', 'Motion reading stopped'),
            'playkit.ball.notice.unavailable': ('无法读取手机动作', "Can't read the phone's motion"),
        }
        for key, (zh, en) in expected.items():
            self.assertEqual(catalogue_value(key, 'zh-Hans'), zh)
            self.assertEqual(catalogue_value(key, 'en'), en)
        source = read(SENSOR)
        self.assertNotIn('重新校准', source)
        self.assertNotIn('recalibrates', source)
        self.assertIn('locale.pick("动作读取未能开始", "Motion reading couldn’t start")', source)


class TriesEndWithTheTask(unittest.TestCase):
    """QA-452: 还能错 goes once the task is done, before the count is read."""

    def test_no_tries_after_the_task(self):
        host = read('App/NativeR2/Games/NativeGameScreenHost.swift')
        hud = host[host.index('var nativeHUD: NativeGameHUDModel {'):host.index('var nativeStatusSections')]
        self.assertLess(hud.index('if model.state?.readyForBase == true { return hud }'), hud.index('hud.triesCap = effective'))


class AlbumClosesItself(unittest.TestCase):
    """Games lead 12-24, item 8: the 1.2 s self-close stays."""

    def test_self_close_kept(self):
        source = read(CAMERA)
        self.assertIn('try? await Task.sleep(for: .milliseconds(1200))', source)


if __name__ == '__main__':
    unittest.main()
