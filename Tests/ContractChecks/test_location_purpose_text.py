"""Location waits for the agreement, and every screen states the same location facts. Source text only."""
import json
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
ZH_USES = '首页城市、附近内容、到点打卡、现场玩法和漫游记录'
EN_USES = 'home city, nearby results, check-ins, on-site play and roam records'
ZH_SHARE = '只有你开启共享，其他玩家才能看到'
EN_SHARE = 'only if you turn on sharing'
FULL = ('App/UsageConsentGateView.swift', 'CheinUI/Sources/L01Frame/L01LoginForms.swift',
        'CheinUI/Sources/L15Account/PrivacyScreen.swift', 'CheinUI/Sources/L15Account/SettingsScreen.swift',
        'Resources/MemberProfile.xcstrings')


def read(path):
    return (ROOT / path).read_text(encoding='utf-8')


class LocationPurposeText(unittest.TestCase):
    def test_consent_and_settings_name_every_use_and_the_sharing_rule(self):
        for path in FULL:
            text = read(path)
            self.assertIn(ZH_USES, text, path)
            self.assertIn(EN_USES, text.replace('Home city', 'home city'), path)
            self.assertIn(ZH_SHARE, text, path)
            self.assertIn(EN_SHARE, text, path)
        home = read('CheinUI/Sources/L01Frame/L01HomeA1.swift')
        self.assertIn('位置用于城市、附近、打卡、玩法和漫游', home)
        self.assertIn('Location is for your city, nearby, check-ins, play and roams', home)

    def test_old_exclusive_claims_are_gone(self):
        for path in FULL + ('CheinUI/Sources/L01Frame/L01HomeA1.swift',):
            text = read(path)
            for claim in ('位置仅用于', '位置只用于', '定位只在你漫游', '不在后台持续采集', '只在游戏中使用',
                          'Location is only', 'Location is used only', 'never collected in the background', 'Only used in play'):
                self.assertNotIn(claim, text, (path, claim))

    def test_permission_string_and_review_notes_cover_nearby_and_both_kinds_of_sharing(self):
        entry = json.loads(read('Resources/InfoPlist.xcstrings'))['strings']['NSLocationWhenInUseUsageDescription']['localizations']
        en, zh = (entry[key]['stringUnit']['value'] for key in ('en', 'zh-Hans'))
        for part in ('home city', 'nearby places, teams and events', 'check-ins', 'roam route'):
            self.assertIn(part, en)
        for part in ('首页城市', '附近的地点、队伍和活动', '到点打卡', '漫游足迹'):
            self.assertIn(part, zh)
        # Team area sharing is off on the server in 1.0, so no purpose text may promise it.
        base = read('Config/Base.xcconfig').split('INFOPLIST_KEY_NSLocationWhenInUseUsageDescription = ', 1)[1].split('\n', 1)[0]
        primer = read('App/DesignSystem/CYPermissionPrimer.swift')
        self.assertEqual(base, en)
        self.assertIn(en, primer)
        self.assertIn(zh, primer)
        for text in (en, base, primer):
            for gone in ('Teammates see', 'approximate area', 'about 500 m', 'in a team activity', 'ends after 30 minutes'):
                self.assertNotIn(gone, text)
        for text in (zh, primer):
            for gone in ('本队队友', '大致位置', '约 500 米', '组队活动中开启共享', '30 分钟后自动结束'):
                self.assertNotIn(gone, text)
        # Seeing people nearby is hidden in 1.0, so iOS must not announce it.
        self.assertNotIn('nearby players', en)
        self.assertNotIn('附近玩家', zh)
        # Own teammates only (api/team/area/*), never the other teams.
        self.assertNotIn('same session', en)
        self.assertNotIn('同场', zh)
        notes = read('docs/release/app-review-notes.md')
        self.assertNotIn("does not share a player's location", notes)
        self.assertIn('city orienteering run', notes)
        for gone in ('approximate area', 'about 500 m', 'only after that player turns on sharing', 'ends after 30 minutes'):
            self.assertNotIn(gone, notes)

    def test_refusal_is_stored_and_read_at_launch(self):
        gate = read('App/UsageConsentGateView.swift')
        self.assertIn('refused: policy.refused', gate)
        self.assertNotIn('declinedThisLaunch', gate)
        decline = read('Core/UsageConsentPolicy.swift').split('public func decline(accountID: Int? = nil)', 1)[1].split('\n    }', 1)[0]
        self.assertIn('storeCurrentVersions(Self.refusalKey)', decline)

    def test_diagnostics_and_analytics_wait_for_the_agreement(self):
        # #649 replaced flush() with upload(_:), which runs the upload pass on the reporter's queue.
        flush = read('App/MetricKitReporter.swift').split('func upload(_ upload: Upload)', 1)[1].split('\n    }', 1)[0]
        self.assertIn('UsageConsentEnvironment.policy.granted', flush)
        client = read('App/PlayerParityBViews.swift').split('var analyticsEventClient: AnalyticsEventClient? {\n        // ', 1)[1]
        self.assertEqual(len(re.findall(r'guard UsageConsentEnvironment\.policy\.granted', client.split('\n    }\n', 1)[0])), 2)

    # Owner 2026-12-22: a refusal or a withdrawal means the app does not read location; a button shows the agreement first.

    def test_every_location_read_waits_for_the_agreement(self):
        reads = re.compile(r'\b\w*[mM]anager\??\.(requestLocation|startUpdatingLocation|requestWhenInUseAuthorization|requestAlwaysAuthorization)\(\)'
                           r'|CLLocationUpdate|CLMonitor\b')
        # The SOS sheet shows the person their own coordinate; it never prompts.
        exempt = {'App/CloudB3Production.swift'}
        # A CheinUI file cannot use the app's gate: it asks through `Studio2Account`, which the app fills with the gate,
        # and refuses when nothing is registered. Each row: the file that reads, the file that asks first, its line.
        bridged = {
            'CheinUI/Sources/L08Clubs/ClubArrivalModel.swift':
                ('CheinUI/Sources/L08Clubs/ClubArrivalModel.swift',
                 'guard let account = CheinData.resolve(Studio2Account.self), await account.askForLocation() else { return .denied }'),
            'CheinUI/Sources/L21Collect/L21ShopReality.swift':
                ('CheinUI/Sources/L21Collect/L21ShopViews.swift',
                 'guard await gate.askForLocation() else { return .denied }'),
        }
        found = set()
        for folder in ('App', 'Core', 'CheinUI/Sources'):
            for path in (ROOT / folder).rglob('*.swift'):
                text = path.read_text(encoding='utf-8')
                if reads.search(re.sub(r'//.*', '', text)):
                    name = path.relative_to(ROOT).as_posix()
                    found.add(name)
                    if name in bridged:
                        asker, line = bridged[name]
                        self.assertIn(line, read(asker), name)
                    elif name not in exempt:
                        self.assertIn('UsageConsentLocationGate.', text, name)
        self.assertIn('App/RuntimeNativeLocationProvider.swift', found)
        self.assertTrue(exempt <= found)
        self.assertTrue(set(bridged) <= found)
        # The shop's reader is made in one place only: the page that asks first.
        shop = [path.name for path in (ROOT / 'CheinUI/Sources/L21Collect').rglob('*.swift') if 'L21ShopLocator()' in path.read_text(encoding='utf-8')]
        self.assertEqual(shop, ['L21ShopViews.swift'])
        self.assertIn('askForLocation: { await UsageConsentLocationGate.ensure() }', read('App/CheinDataL18PublishLive.swift'))

    def test_buttons_ask_and_repeated_reads_stay_silent(self):
        for path in ('App/RuntimeNativeLocationProvider.swift', 'App/PlayNativeDeviceProvider.swift',
                     'App/PlayKitNativeSensorProvider.swift', 'App/SessionBackgroundLocationTracker.swift',
                     'App/WelcomeView.swift', 'App/PlayerGapViews.swift'):
            self.assertIn('await UsageConsentLocationGate.ensure()', read(path).replace('await !', 'await '), path)
        # Loops and reads a page starts by itself would show the agreement again and again.
        for path, line in (
            ('App/RoamPOIActions.swift', 'UsageConsentLocationGate.allows && [.authorizedWhenInUse'),
            ('App/CityKit/CityMonoScreen.swift', 'if asks || UsageConsentLocationGate.allows, let captureFix'),
            ('App/CityKit/CityRoamRootView.swift', 'if recenter || UsageConsentLocationGate.allows,'),
            ('App/CityKit/CityPropertySheet.swift', 'if UsageConsentLocationGate.allows, let captureFix'),
            ('App/CityKit/CityChallengeFlow.swift', 'guard !Task.isCancelled, UsageConsentLocationGate.allows else { break }'),
            ('App/CityKit/CityClaimFlow.swift', 'guard UsageConsentLocationGate.allows else { break }'),
            ('App/CityMonopolyTerritorySection.swift', 'if index > 0, !UsageConsentLocationGate.allows { break }'),
            ('App/CityKit/CityHomeRail.swift', 'RoamDeviceFixGCJ.isAuthorized ?'),
        ):
            self.assertIn(line, read(path), path)
        self.assertEqual(read('App/CheinDataL03RoamLiveLive.swift').count('UsageConsentLocationGate.allows'), 2)

    def test_agreement_can_be_withdrawn_on_the_new_privacy_page(self):
        page = read('CheinUI/Sources/L15Account/PrivacyScreen.swift')
        row = page.split('private var withdrawRow: some View {', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('L15SettingsSource.data?.privacyDecline()', row)
        self.assertIn('destructive: true', row)
        # Signed in and guest: a guest can agree at first launch.
        self.assertEqual(page.count('withdrawRow'), 3)
        decline = read('App/CheinDataL15SettingsLive.swift').split('func privacyDecline() {', 1)[1].split('\n    }', 1)[0]
        self.assertIn('policy.decline(accountID: session.account?.id)', decline)
        self.assertIn('UsageConsentLocationGate.stopSessions()', decline)
        self.assertEqual(read('App/PrivacyProtectionView.swift').count('UsageConsentLocationGate.stopSessions()'), 2)

    def test_home_city_text_says_the_position_stays_on_the_phone(self):
        for path in ('App/HomeCityLocationConsentCard.swift', 'CheinUI/Sources/L02Discover/HomeFeed.swift',
                     'CheinUI/Sources/L15Account/PrivacyScreen.swift'):
            text = read(path)
            for claim in ('位置会发送给', 'location is sent to', 'updates automatically', '打开首页时按位置切换'):
                self.assertNotIn(claim, text, (path, claim))
        for path in ('CheinUI/Sources/L02Discover/HomeFeed.swift', 'CheinUI/Sources/L15Account/PrivacyScreen.swift'):
            self.assertIn('位置只在本机匹配，不会上传', read(path), path)
        # The code behind that sentence: matched against a list on the phone.
        locate = read('App/SessionHomeFeedView.swift').split('private func agreeAndLocateHomeCity()', 1)[1].split('private func selectHomeCity(', 1)[0]
        self.assertEqual(locate.count('HomeCityCentre.nearest(to: fix.coordinate)'), 3)


if __name__ == '__main__':
    unittest.main()
