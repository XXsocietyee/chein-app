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
                       'session.say(L02MCCopy.located'):
            self.assertNotIn(banned, live, banned)
        # Moved (ui-3 12-24, discover rows): poi-detail only for a shop without a place, by merchantId alone.
        self.assertEqual(live.count('poi-detail'), 1)

    def test_page_hands_live_data_to_the_live_map(self):
        page = strip_comments(search_map(read(PAGE)))
        self.assertIn('L02SearchMapLive(', page)
        self.assertRegex(page, r'if isLive \{\s*L02SearchMapLive\(')

    def test_sample_page_keeps_its_drawing(self):
        page = strip_comments(search_map(read(PAGE)))
        self.assertIn('G1DBaseMap(lang: lang)', page)

    def test_points_keep_real_coordinates(self):
        data = read(DATA)
        self.assertNotIn('Projects real coordinates onto the stylised map', data)
        self.assertNotIn('static func mapPoints(', data)
        live = strip_comments(read(LIVE))
        self.assertIn('struct L02SMPlace', live)
        self.assertIn('latitude: point.latitude', live)
        self.assertIn('CLLocationCoordinate2D(latitude: latitude, longitude: longitude)', live)

    def test_shop_filter_and_city_are_sent(self):
        data = strip_comments(read(DATA))
        for field in ('public var tag: String', 'public var cityRole: String', 'public var merchantCategory: String',
                      'public var city: String', 'public var area: L02LiveArea?', 'public var nearMe: Bool'):
            self.assertIn(field, data)
        live = strip_comments(read(LIVE))
        for line in ('query.merchantCategory = filter.category', 'query.tag = filter.tag', 'query.cityRole = filter.role',
                     '@AppStorage("homeIndex.manualCity")'):
            self.assertIn(line, live)
        adapter = strip_comments(read(ADAPTER))
        self.assertIn('SearchMapStartArea.resolve(homeCity:', adapter)
        self.assertIn('reader.merchantCategories()', adapter)
        self.assertIn('cityRole: query.cityRole', adapter)
        self.assertIn('tag: query.tag', adapter)

    def test_load_more_is_real(self):
        live = strip_comments(read(LIVE))
        self.assertIn('if hasMore {', live)
        self.assertIn('l02SearchMapMore(', live)
        adapter = strip_comments(read(ADAPTER))
        self.assertIn('reader.cityActivityPage(city, page: page)', adapter)
        self.assertIn('result.activityPage?.hasMore', adapter)

    def test_shops_and_places_open_place_card_never_poi_detail(self):
        live = strip_comments(read(LIVE))
        self.assertIn('CheinRoute.view("place-card", params:', live)
        self.assertIn('session.open(CheinLink.to("activity-detail"), item: id)', live)
        # Moved (ui-3 12-24, discover rows): the one way into poi-detail is a shop the place card cannot show, with
        # only `merchantId` (L02ShopWay); shops and places with a place keep the place card.
        self.assertEqual(live.count('"poi-detail"'), 1)
        self.assertIn('case .shop(let params):\n            selectedID = nil\n            route = nil\n'
                      '            session.open(CheinLink.to("poi-detail"), params: params)', live)

    def test_place_card_only_once_the_roam_lane_gets_params(self):
        root = read(ROOT / 'CheinUI/Sources/CheinApp/CheinAppRoot.swift')
        drops = 'case .roamLive: AnyView(L03RoamLive.screen(id: id, state: state))' in root
        live = strip_comments(read(LIVE))
        if drops:
            self.assertIn('static let placeCardTakesParams = false', live)

    def test_location_only_after_a_tap(self):
        live = strip_comments(read(LIVE))
        self.assertEqual(live.count('l02Locate()'), 1)
        self.assertIn('private func locate()', live)
        adapter = strip_comments(read(ADAPTER))
        self.assertIn('userInitiated: true', adapter)
        self.assertIn('session.locateRoamArea()', adapter)

    def test_location_never_logged(self):
        live = strip_comments(read(LIVE))
        for banned in ('print(', 'NSLog(', 'os_log(', 'Logger(', 'logger.'):
            self.assertNotIn(banned, live, banned)

    def test_settings_button_opens_ios_settings(self):
        live = strip_comments(read(LIVE))
        self.assertIn('UIApplication.openSettingsURLString', live)

    def test_address_sheet_uses_the_shared_map_app_rows(self):
        # #1030: the shared `hs-addr` sheet (CheinMapApp rows, 复制地址 through CheinShareTargets); no second copy here.
        live = strip_comments(read(LIVE))
        self.assertIn('L02MCAddressSheet(name: address.name, address: address.address', live)
        # Review point 5 (#1062): the server's point goes along unchanged, so the apps open the place itself.
        self.assertIn('point: CheinMapPoint(latitude: address.latitude, longitude: address.longitude)', live)
        for banned in ('struct L02SMAddressSheet', 'openInMaps', 'UIPasteboard', 'CheinCopy(zh: "苹果地图"', 'CheinCopy(zh: "复制地址"'):
            self.assertNotIn(banned, live, banned)
        kit = strip_comments(read(SOURCES / 'L02MCKit.swift'))
        sheet = kit.split('struct L02MCAddressSheet: View {', 1)[1]
        for part in ('CheinMapApp.installed()', 'app.open(name: name, address: address, point: point)', 'var point: CheinMapPoint? = nil', 'CheinShareTargets.copy(text)',
                     'if showsMap, CheinData.samplesAllowed { miniMap }'):
            self.assertIn(part, sheet, part)

    def test_place_card_params_are_the_keys_the_root_passes(self):
        # The keys L02 sends must be among L03RootParams.placeCardKeys (PlaceCardPlace.Key values).
        model = read(ROOT / 'CheinUI/Sources/L03RoamLive/PlaceCardModel.swift')
        key_block = model.split('public enum Key {', 1)[1].split('\n    }', 1)[0]
        page_keys = set(re.findall(r'static let \w+ = "(\w+)"', key_block))
        live = strip_comments(read(LIVE))
        block = live.split('enum PlaceCardKey {', 1)[1].split('\n    }', 1)[0]
        sent = set(re.findall(r'static let \w+ = "(\w+)"', block))
        self.assertTrue(sent)
        self.assertTrue(sent <= page_keys, sent - page_keys)
        root = read(ROOT / 'CheinUI/Sources/CheinApp/CheinAppRoot.swift')
        self.assertIn('case .roamLive: AnyView(L03RoamLive.screen(id: id, state: state, params: L03RootParams.filter(id, params)))', root)
        self.assertIn('case "place-card": keys = placeCardKeys', root)
        self.assertIn('static let placeCardTakesParams = true', live)

    def test_host_states_listed(self):
        states = read(SOURCES / 'host-states.txt').split()
        self.assertIn('search-map@live', states)
        self.assertIn('search-map@live-empty', states)


if __name__ == '__main__':
    unittest.main()
