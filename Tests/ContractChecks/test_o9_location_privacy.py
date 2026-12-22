"""O9 (wave-1224) location privacy: source invariants for every CLLocationManager use. Linux, no Swift runtime."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
SOURCES = [p for d in ('App', 'CheinUI/Sources', 'Core') for p in (ROOT / d).rglob('*.swift')]


def text(path):
    return (ROOT / path).read_text()


class LocationPrivacyChecks(unittest.TestCase):
    def test_background_location_only_in_the_session_tracker(self):
        offenders = [str(p.relative_to(ROOT)) for p in SOURCES
                     if re.search(r'allowsBackgroundLocationUpdates\s*=\s*true', p.read_text())]
        self.assertEqual(offenders, ['App/SessionBackgroundLocationTracker.swift'])
        tracker = text('App/SessionBackgroundLocationTracker.swift')
        # Background flags are set together and cleared together on stop.
        self.assertEqual(tracker.count('allowsBackgroundLocationUpdates = true'), 1)
        self.assertEqual(tracker.count('showsBackgroundLocationIndicator = true'), 1)
        stop = tracker.split('func stopUpdates()', 1)[1].split('static var declaresBackgroundLocationMode', 1)[0]
        for needle in ('stopUpdatingLocation()', 'allowsBackgroundLocationUpdates = false',
                       'showsBackgroundLocationIndicator = false', 'latest = nil'):
            self.assertIn(needle, stop)

    def test_never_always_authorization(self):
        for p in SOURCES:
            self.assertNotIn('requestAlwaysAuthorization', p.read_text(), str(p))

    def test_team_area_sampler_is_coarse_foreground_and_purges_on_stop(self):
        rec = text('App/TeamTrailForegroundRecorder.swift')
        self.assertNotIn('requestWhenInUseAuthorization', rec)
        self.assertNotIn('kCLLocationAccuracyBest', rec)
        self.assertIn('kCLLocationAccuracyHundredMeters', rec)
        stop = rec.split('func stop()', 1)[1].split('func locationManagerDidChangeAuthorization', 1)[0]
        self.assertIn('stopUpdatingLocation()', stop)
        self.assertIn('trail.clear()', stop)

    def test_team_sync_sends_only_coarse_areas(self):
        model = text('Core/PlayerGapRoutes.swift')
        body = model.split('public final class TeamTrailModel', 1)[1].split('static func shapeTeams(', 1)[0]
        self.assertIn('area = [cell.centre]', body)
        self.assertNotIn('dropFirst(sentCount)', body, 'the walked route is never uploaded')
        self.assertIn('TeamAreaShareSession', body)

    def test_team_sync_loop_reaches_tick_when_permission_is_revoked(self):
        view = text('App/PlayerGapViews.swift')
        loop = view.split('struct TeamTrailSection', 1)[1].split('private func consentSheet', 1)[0]
        self.assertIn('trail.wantsTick', loop)
        self.assertNotIn('scenePhase == .active, TeamTrailForegroundRecorder.isAuthorized else { continue }', loop)
        self.assertIn('stopSharing(.permissionRevoked)', loop)
        self.assertIn('gap.trail.sharingIndicator', loop)

    def test_fog_and_roam_progress_never_read_shared_positions(self):
        writers = ['Core/RoamLiveSessionController.swift', 'Core/RoamLiveService.swift', 'Core/RoamLiveFogProjection.swift',
                   'Core/FogCoverageReading.swift', 'Core/FogRevealEvent.swift']
        for path in writers:
            if not (ROOT / path).exists():
                continue
            src = text(path)
            for shared in ('TeamTrailTeam', 'TeamTrailModel', 'CoarseArea', 'PersonalLocationShare', 'teamsSink',
                           'cityOrientationTeamsSink', 'studioAreaShare', 'teamPeerArea'):
                self.assertNotIn(shared, src, f'{path} must not take {shared}')

    def test_roam_allow_action_opens_settings_when_denied(self):
        live = text('App/CheinDataL03RoamLiveLive.swift')
        fn = live.split('func requestLocation() async -> Bool {', 1)[1].split('// MARK: official routes', 1)[0]
        self.assertIn('UIApplication.openSettingsURLString', fn)
        self.assertIn('promptGate.decide(.roam', fn)

    def test_no_real_location_literals_in_new_privacy_tests(self):
        # Synthetic grid points only (repo is public): every coordinate literal sits on a 0.0005° grid.
        src = text('Tests/CoreTests/LocationPrivacyControlTests.swift')
        for lat in re.findall(r'latitude: (\d+\.\d+)', src):
            self.assertLessEqual(len(lat.split('.')[1]), 4, lat)


if __name__ == '__main__':
    unittest.main()
