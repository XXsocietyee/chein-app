"""taps-1226 (ui-1): the taps of L01Frame, L03RoamLive, L04Passport, L05Journey, L15Account and L16Growth end somewhere.
Read from the sources, no compiler: every page of these lanes is drawn by its lane, every page they open by a written
name has an owner, and the sources they read are installed by the app for a signed-in session.

What it does not see: a page id that is a variable, and whether a page then has something to show."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI/Sources'

# lane -> the file whose switch draws its pages
LANES = {
    'L01Frame': 'Catalog.swift',
    'L03RoamLive': 'L03Chrome.swift',
    'L04Passport': 'L04Chrome.swift',
    'L05Journey': 'Flow.swift',
    'L15Account': 'Catalog.swift',
    'L16Growth': 'L16Chrome.swift',
}

# Drawn by the `default:` of the lane's switch.
DEFAULTS = {'onb-location'}

# Opened by `CheinRoutedPage` through the session host, not by a lane.
APP_PAGES = {'member-profile'}

# Second names of a lane's page, answered by the resolver of `CheinAppRoot`.
SECOND_NAMES = {'user-profile-self', 'follow-list-followers'}

# A name the frame's own stack turns into a tab (`tabPage`, Session.swift).
FRAME_TABS = {'publish': 'template'}

# Protocols the app installs for a signed-in session; the way each is written differs, the call does not.
INSTALLED = {
    'L01Frame': ['L01FrameData', 'U3ChannelLiveData', 'U3WidgetsGalleryData'],
    'L03RoamLive': ['L03RoamLiveData', 'PlaceCardFavouriteData', 'PlaceCardVisitorsData'],
    'L04Passport': ['L04PassportData', 'L04CityCodeData'],
    'L05Journey': ['L05JourneyData', 'L05JourneyInviteData', 'L05JourneySeatsData', 'L05JourneySettleData',
                   'L05XmasHuntData', 'JourneyReportData'],
    'L15Account': ['L15AccountProfileData', 'L15AccountMemberData', 'L15LoginPasswordData', 'L15SettingsData',
                   'L15SettingsEntriesData', 'MyDataCopyData', 'PrivacyYourDataSource', 'SignedInDevicesData',
                   'SupportRequestsData'],
    'L16Growth': ['L16GrowthData'],
}


def read(path):
    return path.read_text(encoding='utf-8')


def code(path):
    """The file without whole-line comments."""
    return '\n'.join('' if line.lstrip().startswith('//') else line for line in read(path).split('\n'))


def swift(lane):
    return sorted((SOURCES / lane).rglob('*.swift'))


def owned():
    return {page for path in SOURCES.glob('L*/pages.txt') for page in read(path).split()}


OPENS = re.compile(r'(?:\.(?:go|open|push|replace|present)\(|CheinLink\.to\(|CheinRoutedPage\(id: |CheinRoute\.view\()\s*"([a-z][a-z0-9-]*)"')


class TapRouteTests(unittest.TestCase):
    def test_every_page_of_the_six_lanes_is_drawn_by_its_lane(self):
        for lane, name in LANES.items():
            cases = {page for line in code(SOURCES / lane / name).split('\n') if re.match(r'\s*case "', line)
                     for page in re.findall(r'"([a-z0-9-]+)"', line.split(':', 1)[0])}
            for page in read(SOURCES / lane / 'pages.txt').split():
                with self.subTest(lane=lane, page=page):
                    self.assertIn(page, cases | DEFAULTS)

    def test_every_page_opened_by_name_has_an_owner(self):
        known, seen = owned() | APP_PAGES | SECOND_NAMES, 0
        for lane in LANES:
            names = known | (set(FRAME_TABS) if lane == 'L01Frame' else set())
            for path in swift(lane):
                source = code(path)
                for match in OPENS.finditer(source):
                    seen += 1
                    with self.subTest(at='%s:%d' % (path.relative_to(SOURCES), source.count('\n', 0, match.start()) + 1)):
                        self.assertTrue(match.group(1) in names, match.group(1) + ' has no page')
        self.assertGreater(seen, 60, 'the reader no longer finds the taps')

    def test_every_session_page_has_a_lane_page_or_an_app_screen(self):
        route = code(SOURCES / 'CheinRoute/CheinRoute.swift')
        native = set(re.findall(r'"([a-z0-9-]+)"', route.split('nativeWhenLive: Set<String> = [', 1)[1].split('\n    ]', 1)[0]))
        self.assertGreater(len(native), 80)
        self.assertEqual(sorted(native - owned() - SECOND_NAMES), [])

    def test_second_names_are_answered_by_the_root(self):
        root = code(SOURCES / 'CheinApp/CheinAppRoot.swift')
        self.assertIn('["user-profile-self", "follow-list-followers"].contains($0)', root)
        self.assertIn('if id == "user-profile-self", let account = CheinLane.owner["user-profile"] {', root)
        self.assertIn('tabPage = ["publish": "template", "posts": "post-feed"]', code(SOURCES / 'L01Frame/Session.swift'))

    def test_the_sources_of_the_six_lanes_are_installed(self):
        app = '\n'.join(code(path) for path in sorted((ROOT / 'App').rglob('*.swift')))
        for lane, names in INSTALLED.items():
            lane_source = '\n'.join(code(path) for path in swift(lane))
            for name in names:
                with self.subTest(lane=lane, source=name):
                    self.assertRegex(lane_source, r'protocol %s\b' % name)
                    self.assertRegex(app, r'CheinData\.register\(\s*\(?(?:any )?%s\)?\.self' % name)

    def test_the_registrations_run_for_a_signed_in_session(self):
        registry = code(ROOT / 'App/CheinDataLiveRegistry.swift')
        body = registry.split('static func register(_ session: AppSession) {', 1)[1].split('\n    }\n', 1)[0]
        body = re.sub(r'#if DEBUG.*?#endif', '', body, flags=re.S)
        for name in ('L01FrameLiveRegistration', 'L03RoamLiveLiveRegistration', 'L04PassportLiveRegistration',
                     'L05JourneyLiveRegistration', 'L15AccountProfileLiveRegistration', 'L15SettingsLiveRegistration',
                     'SignedInDevicesLiveRegistration', 'SupportRequestsLiveRegistration', 'L15LoginPasswordLive',
                     'PrivacyYourDataLiveRegistration', 'L16GrowthLiveRegistration', 'CheinSafetyLiveRegistration',
                     'CheinCommunityLiveRegistration'):
            with self.subTest(name=name):
                self.assertIn(name + '.register(session)', body)


if __name__ == '__main__':
    unittest.main()
