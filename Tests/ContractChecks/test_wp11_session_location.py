"""WP-11 source contracts. Each test names the completeness row it closes."""
import pathlib
import plistlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


def swift_sources(*dirs):
    for d in dirs:
        yield from sorted((ROOT / d).rglob('*.swift'))


class WP11SessionLocationContracts(unittest.TestCase):
    def read(self, relative):
        return (ROOT / relative).read_text()

    def test_own_d07a_plist_declares_only_session_location_background_and_when_in_use(self):
        info = plistlib.loads((ROOT / 'Config/Info.plist').read_bytes())
        # P-083 story audio used to declare `audio`. Nothing plays in the background, so 2.5.4
        # drops that mode (3297aa5ee). Session location stays.
        self.assertEqual(info['UIBackgroundModes'], ['location'])
        base = self.read('Config/Base.xcconfig')
        self.assertIn('INFOPLIST_KEY_NSLocationWhenInUseUsageDescription', base)
        for source in swift_sources('App', 'Core'):
            text = source.read_text()
            self.assertNotIn('requestAlwaysAuthorization', text, str(source))
            if 'allowsBackgroundLocationUpdates = true' in text:
                # Only the session tracker turns it on, and only behind the declared-mode guard.
                self.assertEqual(source.name, 'SessionBackgroundLocationTracker.swift')
                self.assertIn('if background, Self.declaresBackgroundLocationMode', text)

    def test_own_d07a_zh_and_en_purpose_strings_describe_session_background_and_no_sharing(self):
        catalog = self.read('Resources/InfoPlist.xcstrings')
        self.assertIn('keeps recording in the background', catalog)
        self.assertIn('only if you turn on sharing: during a roam, nearby players see your rough location', catalog)
        self.assertIn('锁屏后仍会记录轨迹', catalog)
        self.assertIn('只有你开启共享，其他玩家才能看到你的位置：漫游中，附近玩家会看到你的大致位置', catalog)

    def test_own_d07bc_play_and_roam_hold_the_tracker(self):
        play = self.read('App/PlayExperienceView.swift')
        self.assertIn('.modifier(PlaySessionLocationHold(', play)
        tracker = self.read('App/SessionBackgroundLocationTracker.swift')
        self.assertIn('ledger.acquire(next, foregroundOnly: true', tracker)
        self.assertIn('acquire(Self.key, foregroundOnly: false', tracker)
        session = self.read('App/AppSession.swift')
        self.assertIn('location = SessionTrackedRoamLocationProvider(owner:', session)

    def test_own_d07a_only_the_session_tracker_owns_background_location(self):
        """G4-wp11: no second location manager may turn background updates on outside the hold table."""
        for source in swift_sources('App', 'Core'):
            text = source.read_text()
            for match in re.finditer(r'allowsBackgroundLocationUpdates\s*=\s*([^\n;]+)', text):
                if match.group(1).strip() != 'false':
                    self.assertEqual(source.name, 'SessionBackgroundLocationTracker.swift', str(source))

    def test_own_d07ade_city_orienteering_reads_through_the_hold_table(self):
        observer = self.read('App/NativeR2/CityOrientation/CityOrientationLocationObserver.swift')
        self.assertNotIn('CLLocationManager()\n', observer.split('static var currentAccess')[0])
        self.assertNotIn('CLLocationManagerDelegate', observer)
        self.assertNotIn('startUpdatingLocation', observer)
        self.assertIn('"orient:" + UUID().uuidString', observer)
        self.assertIn('tracker.ledger.acquire(holdKey, foregroundOnly: !mayRunInBackground', observer)
        self.assertIn('tracker.ledger.setForegroundOnly(holdKey, !mayRunInBackground)', observer)
        self.assertIn('tracker.ledger.release(holdKey)', observer)
        self.assertIn('observeRevocation(holdKey)', observer)
        ledger = self.read('Core/SessionLocationHoldLedger.swift')
        self.assertIn('case orient', ledger)
        catalog = self.read('Resources/Localizable.xcstrings')
        self.assertIn('"privacy.location.holds.orient"', catalog)
        self.assertIn('本机正在为城市定向或自由探索使用定位', catalog)

    def test_own_d07d_account_change_releases_every_hold(self):
        session = self.read('App/AppSession.swift')
        # G5-integrator 12-01: the release sits in its own account-id clause so the older
        # test_community_media_integration pin (`if account?.id != newValue?.id { platformConsumers.invalidate() }`) still holds.
        # Same trigger (account id change), same willSet, right after the platform consumers are invalidated.
        self.assertIn('if account?.id != newValue?.id { platformConsumers.invalidate() }; '
                      'if account?.id != newValue?.id { SessionBackgroundLocationTracker.shared.ledger.releaseAll() }', session)

    def test_own_d07e_privacy_pages_show_holds_with_stop(self):
        for page in ('App/PrivacyProtectionView.swift', 'App/SettingsPrivacyLocationView.swift'):
            self.assertIn('SessionLocationHoldsSection()', self.read(page))
        self.assertIn('ledger.revoke(purpose)', self.read('App/SessionLocationHoldsSection.swift'))
        self.assertIn('SessionBackgroundLocationTracker.shared.ledger.revoke(.roam)', self.read('App/AppSessionRoamConsent.swift'))

    def test_own_d07f_personal_location_share_approvals_stay_nil(self):
        """Closes the native side of OWN-OPT-052: no production code installs a sharing approval."""
        session = self.read('App/AppSession.swift')
        for name in ('personalLocationShareReadApproval', 'personalLocationShareWriteApproval', 'personalLocationShareCaptureApproval'):
            self.assertRegex(session, r'private var ' + name + r': \w+\? = nil')
        callers = [str(p) for p in swift_sources('App', 'Core')
                   if 'installReviewedPersonalLocationShareApprovals(' in p.read_text()
                   and 'func installReviewedPersonalLocationShareApprovals' not in p.read_text()]
        self.assertEqual(callers, [])
        host = self.read('App/PersonalLocationShareHost.swift')
        for name in ('readApproval', 'writeApproval', 'captureApproval'):
            self.assertRegex(host, name + r': @escaping \(\) -> \w+\? = \{ nil \}')

    def test_own_10_3c_schema_has_no_runtime_loader_or_validated_claim(self):
        project = self.read('Questify.xcodeproj/project.pbxproj')
        self.assertNotIn('content-schema', project)
        literal = re.compile(r'"[^"\n]*content-schema[^"\n]*"')
        for source in swift_sources('App', 'Core'):
            code = '\n'.join(line for line in source.read_text().splitlines() if not line.strip().startswith('//'))
            self.assertIsNone(literal.search(code), str(source))
        for path in list((ROOT / 'Resources').glob('*.xcstrings')) + list(swift_sources('App', 'Core')):
            text = path.read_text().lower()
            for claim in ('validated by schema', 'runtime validated', '运行时已校验'):
                self.assertNotIn(claim, text, str(path))

    def test_own_d01c_app_and_core_have_no_client_point_deduct_rate(self):
        for source in swift_sources('App', 'Core'):
            self.assertNotIn('pointDeductRate', source.read_text(), str(source))

    def test_own_opt042b_countdown_does_not_tick_from_the_device_clock(self):
        screen = self.read('App/PlayKitScreen.swift')
        # mp-journey r3: the static dash became a "Timed challenge" line (MP play-stage timer bar); still no device-clock tick.
        self.assertIn('Label("playkit.timedRound", systemImage: "timer")', screen)
        self.assertNotIn('TimelineView(.periodic(from: .now, by: 1))', screen)
        advanced = self.read('App/PlayAdvancedView.swift')
        # a11y-dt r3 run 63: the static "—" now also carries a spoken "Unknown" label; still no device-clock tick.
        self.assertIn('Label("playkit.timedRound", systemImage: "timer")', advanced)
        self.assertNotIn('remainingSeconds(nowMilliseconds: Int64(Date()', advanced)
        self.assertNotIn('timeIntervalSince1970 * 1000', advanced)
        window = self.read('Core/NativeTimeWindowContract.swift')
        self.assertIn('nextOpenAt.timeIntervalSince1970 - serverNow.timeIntervalSince1970', window)
        reminder = self.read('App/NativeMotionReminderViews.swift')
        self.assertIn('countdown(window.countdownSeconds)', reminder)
        self.assertNotIn('nextOpenAt.timeIntervalSince(context.date)', reminder)
        challenge = self.read('App/PlayKitTimedChallengeView.swift')
        self.assertIn('if kind == .countdown { return "—" }', challenge)
        self.assertNotIn('if kind == .countdown, elapsed >=', challenge)

    def test_own_opt072_reference_is_recorded_and_shown(self):
        self.assertIn('RequestReferenceLedger.shared.record(http)', self.read('Core/AuthService.swift'))
        self.assertIn('RequestReferenceRow(pathFragment: "/api/play/")', self.read('App/PlayExperienceView.swift'))


if __name__ == '__main__':
    unittest.main()
