#!/usr/bin/env python3
"""Games wave 4, job 1: the AR reveal of a scan stop on play-session.

Source contract assertions only, not Swift execution or device proof.
"""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


SPATIAL = 'App/PlayKitSpatialRevealView.swift'


def button():
    source = read(SPATIAL)
    return source[source.index('struct PlayKitSpatialRevealButton'):source.index('enum PlayKitSpatialCamera')]


class TapPath(unittest.TestCase):
    """play-session -> stop -> station page -> 特殊玩法 -> 扫码 -> the reveal, with the Release approval all the way."""

    def test_a_stop_with_a_special_game_opens_the_station_page_done_or_not(self):
        live = read('CheinUI/Sources/L19Games/L19LivePlay.swift')
        sheet = live[live.index('.sheet(item: stationSheet'):live.index('L19LiveStopSheet(stationID: ref.id)')]
        self.assertIn('model.liveStation(ref.id)?.kit == true', sheet)
        self.assertNotIn('done', sheet)
        adapter = read('App/CheinDataL19GamesLive.swift')
        self.assertIn('return node.hasAdvancedPrerequisite || ', adapter)
        self.assertIn('AnyView(PlayLiveStationPage(session: session', adapter)
        self.assertIn('base.l19StationPage(scope: scope, stationID: stationID)', read('App/CheinUsageLive.swift'))

    def test_the_approval_reaches_the_button(self):
        page = read('App/PlayExperienceView.swift')
        station = page[page.index('struct PlayLiveStationPage'):]
        self.assertIn('spatialApproval: session.playKitSpatialApproval', station)
        node = page[page.index('private struct PlayExperienceNodeView'):]
        pushed = node[node.index('PlayAdvancedView(model: advanced'):]
        self.assertIn('spatialApproval: spatialApproval', pushed[:pushed.index('{ state in')])
        self.assertIn('spatialApproval: spatialApproval', read('App/PlayAdvancedView.swift'))
        camera = read('App/NativeR2/Games/CameraKits.swift')
        form = camera[camera.index('var cameraScanForm'):]
        done = form[form.index('if projection.complete {'):form.index('CameraScanInput(')]
        self.assertIn('PlayKitSpatialRevealButton(segment: raw, approval: spatialApproval', done)
        self.assertLess(done.index('artwork(raw["overlayUrl"].text)'), done.index('PlayKitSpatialRevealButton('))

    def test_release_registration(self):
        leases = read('App/ReviewedPlayerWriteLeases.swift')
        self.assertIn('.withSpatial(Self.playSpatialApproval(apiBase: context.baseURL))', leases)


class Offer(unittest.TestCase):
    def test_no_button_where_ar_cannot_run(self):
        source = read(SPATIAL)
        offer = source[source.index('enum PlayKitSpatialOffer'):source.index('struct PlayKitSpatialRevealButton')]
        self.assertIn('return reason == .unvalidatedScan ? .hidden : .line(reason)', offer)
        self.assertIn('guard deviceSupported else { return .line(.deviceUnavailable) }', offer)
        self.assertIn('if failedThisVisit { return .line(issue ?? .interrupted) }', offer)
        self.assertIn('if issue == .permissionDenied { return .line(.permissionDenied) }', offer)
        view = button()
        shown = view[view.index('case .button(let reason):'):view.index('case .line(let reason):')]
        self.assertIn('CYPillButton("playkitSpatial.open")', shown)
        self.assertEqual(view.count('CYPillButton('), 1)

    def test_the_camera_is_asked_only_after_the_tap(self):
        view = button()
        self.assertEqual(view.count('PlayKitSpatialCamera.authorize'), 1)
        self.assertEqual(len(re.findall(r'(?<!func )\bprepare\(\)', view)), 1)
        self.assertNotIn('.onAppear', view)
        self.assertNotIn('.task', view)

    def test_choosing_the_picture_is_no_failure(self):
        self.assertIn('choosePicture: { prepared = nil }', button())
        host = read(SPATIAL)
        host = host[host.index('struct PlayKitSpatialSurfaceHost'):]
        self.assertIn('Button(action: choosePicture ?? fallback)', host)


class Copy(unittest.TestCase):
    def test_player_lines_are_short_and_not_technical(self):
        strings = json.loads(read('Resources/Localizable.xcstrings'))['strings']
        listed = json.loads(read('docs/playkit-spatial-localizations.json'))
        keys = ['open', 'purpose'] + ['error.' + k for k in (
            'disabled', 'unsupportedMode', 'unsupportedModel', 'assetUnavailable', 'markerCalibrationRequired',
            'permissionDenied', 'deviceUnavailable', 'interrupted')]
        for key in keys:
            for language, limit in (('zh-Hans', 24), ('en', 60)):
                with self.subTest(key=key, language=language):
                    text = strings['playkitSpatial.' + key]['localizations'][language]['stringUnit']['value']
                    self.assertLessEqual(len(text), limit)
                    self.assertNotRegex(text, r'GLB|approved|session|[Ss]patial|已批准|会话|空间|回落|渲染')
                    if key not in ('error.permissionDenied', 'error.deviceUnavailable'):
                        self.assertEqual(listed['playkitSpatial.' + key][language], text)

    def test_camera_purpose_names_ar_in_both_languages(self):
        plist = json.loads(read('Resources/InfoPlist.xcstrings'))['strings']['NSCameraUsageDescription']['localizations']
        self.assertIn('AR 场景', plist['zh-Hans']['stringUnit']['value'])
        self.assertIn('augmented-reality', plist['en']['stringUnit']['value'])
        self.assertIn('augmented-reality', read('Config/Base.xcconfig'))


if __name__ == '__main__':
    unittest.main()
