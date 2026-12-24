"""UI-3 (12-23): search-map with real places. Source guards (no Swift compiler here); the pure functions are
tested in CheinUI/Tests/L02DiscoverTests/L02SearchMapLiveTests.swift.
The live path draws a MapKit map, never the drawn base map, never a sample photo and never a fixed sentence."""
import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'CheinUI/Sources/L02Discover'
LIVE = SOURCES / 'L02SearchMapLive.swift'
PAGE = SOURCES / 'MapCity.swift'
DATA = SOURCES / 'L02DiscoverData.swift'
ADAPTER = ROOT / 'App/CheinDataL02DiscoverLive.swift'


def read(path):
    return path.read_text(encoding='utf-8')


def strip_comments(source):
    source = re.sub(r'/\*.*?\*/', '', source, flags=re.S)
    return re.sub(r'//[^\n]*', '', source)


def search_map(source):
    return source.split('struct L02SearchMap: View {', 1)[1].split('\nstruct L02CityPicker', 1)[0]


class SearchMapLiveTests(unittest.TestCase):
    def test_live_map_is_mapkit(self):
        live = strip_comments(read(LIVE))
        self.assertIn('import MapKit', live)
        self.assertRegex(live, r'\bMap\(position:')
        self.assertIn('Annotation(', live)

    def test_live_path_has_no_drawing_no_sample_no_fixed_sentence(self):
        live = strip_comments(read(LIVE))
        for banned in ('G1DBaseMap', 'G1DMeDot', 'CheinPicture(', 'L02Map.points', 'listOnly', 'allLoaded',
                       'session.say(L02MCCopy.located', 'poi-detail'):
            self.assertNotIn(banned, live, banned)

    def test_page_hands_live_data_to_the_live_map(self):
        page = strip_comments(search_map(read(PAGE)))
        self.assertIn('L02SearchMapLive(', page)
        self.assertRegex(page, r'if isLive \{\s*L02SearchMapLive\(')

    def test_sample_page_keeps_its_drawing(self):
        page = strip_comments(search_map(read(PAGE)))
        self.assertIn('G1DBaseMap(lang: lang)', page)

    def test_points_keep_real_coordinates(self):
        data = strip_comments(read(DATA))
        self.assertNotIn('Projects real coordinates onto the stylised map', read(DATA))
        self.assertRegex(data, r'struct L02SMPlace')
        self.assertIn('latitude', data)

    def test_shop_filter_and_city_are_sent(self):
        data = strip_comments(read(DATA))
        self.assertRegex(data, r'public var shopsOnly: Bool')
        self.assertRegex(data, r'public var city: L02LiveMapCity\?')
        adapter = strip_comments(read(ADAPTER))
        self.assertIn('query.city', adapter)

    def test_location_never_logged(self):
        live = strip_comments(read(LIVE))
        for banned in ('print(', 'NSLog(', 'os_log(', 'Logger(', 'logger.'):
            self.assertNotIn(banned, live, banned)

    def test_settings_button_opens_ios_settings(self):
        live = strip_comments(read(LIVE))
        self.assertIn('UIApplication.openSettingsURLString', live)

    def test_address_sheet_uses_mapkit_and_the_pasteboard(self):
        live = strip_comments(read(LIVE))
        self.assertIn('openInMaps', live)
        self.assertIn('UIPasteboard.general.string', live)

    def test_host_states_listed(self):
        states = read(SOURCES / 'host-states.txt').split()
        self.assertIn('search-map@live', states)
        self.assertIn('search-map@live-empty', states)


if __name__ == '__main__':
    unittest.main()
