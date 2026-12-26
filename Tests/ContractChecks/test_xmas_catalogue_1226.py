"""The bundled Christmas catalogue agrees with itself (allin10-02, 12-26).
Reads Resources/XmasHuntCatalog.json alone, Linux, no Swift runtime."""
import json
import math
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = json.loads((ROOT / 'Resources/XmasHuntCatalog.json').read_text(encoding='utf-8'))
ENTRY = (ROOT / 'App/MPGap/XmasHunt/XmasHuntEntry.swift').read_text(encoding='utf-8')
CITIES = CATALOG['cities']
ROUTES = [(city, route) for city in CITIES for route in city['routes']]
# The published topics: city, first topic (the city's own ticket) first, number of trees.
TOPICS = {
    9920001: ('sh', 3), 9921601: ('sh', 3),
    9920101: ('hk', 3), 9920201: ('hk', 4), 9920301: ('hk', 3), 9920401: ('hk', 4),
    9920501: ('mo', 5), 9920601: ('mo', 3), 9920701: ('mo', 3),
    9920801: ('bj', 3), 9920901: ('sz', 2), 9921001: ('sz', 2), 9921101: ('gz', 2), 9921201: ('cd', 2),
    9921301: ('qd', 5), 9921401: ('tj', 7), 9921501: ('xa', 4),
}
# West, south, east, north of each city.
BOX = {
    'sh': (121.3, 31.1, 121.6, 31.35), 'hk': (114.1, 22.24, 114.25, 22.34), 'mo': (113.52, 22.1, 113.6, 22.22),
    'bj': (116.2, 39.8, 116.6, 40.05), 'sz': (113.8, 22.45, 114.2, 22.65), 'gz': (113.2, 23.05, 113.45, 23.2),
    'cd': (104.0, 30.55, 104.2, 30.75), 'qd': (120.3, 36.0, 120.5, 36.15), 'tj': (117.1, 39.05, 117.3, 39.2),
    'xa': (108.85, 34.15, 109.05, 34.35),
}
HAN = re.compile('[\u3000-\u303f\u3400-\u9fff\uff00-\uffef]')


def meters(a, b):
    east = (a[0] - b[0]) * 111320 * math.cos(math.radians(a[1]))
    return math.hypot(east, (a[1] - b[1]) * 110540)


class Catalogue(unittest.TestCase):
    def test_every_topic_is_there_once_in_its_city(self):
        ids = [route['topicId'] for _, route in ROUTES]
        self.assertEqual([key for key, count in Counter(ids).items() if count > 1], [])
        self.assertEqual({route['topicId']: (city['id'], len(route['stops'])) for city, route in ROUTES}, TOPICS)
        # The first topic of a city is the one its card opens.
        firsts = [city['routes'][0]['topicId'] for city in CITIES]
        self.assertEqual(firsts, [9920001, 9920101, 9920501, 9920801, 9920901, 9921101, 9921201, 9921301, 9921401, 9921501])

    def test_ids_are_unique_and_name_their_city(self):
        for kind in ('trees', 'routes'):
            ids = [(city['id'], row['id']) for city in CITIES for row in city[kind]]
            self.assertEqual(len({row for _, row in ids}), len(ids), kind)
            for city, row in ids:
                self.assertTrue(row.startswith(city + '-'), row)

    def test_every_tree_stands_on_exactly_one_route(self):
        for city in CITIES:
            stops = [stop for route in city['routes'] for stop in route['stops']]
            self.assertEqual(Counter(stops), Counter(tree['id'] for tree in city['trees']), city['id'])
        for _, route in ROUTES:
            # Walking order: hk-a-1, hk-a-2, …
            self.assertEqual(route['stops'], [f"{route['id']}-{n}" for n in range(1, len(route['stops']) + 1)])

    def test_every_place_is_in_its_city(self):
        self.assertEqual(CATALOG['datum'], 'gcj02')
        for city in CITIES:
            west, south, east, north = BOX[city['id']]
            points = [(tree['lng'], tree['lat']) for tree in city['trees']]
            for route in city['routes']:
                points += [(route['start']['lng'], route['start']['lat'])] + [tuple(point) for point in route['path']]
            for lng, lat in points:
                self.assertTrue(west < lng < east and south < lat < north, (city['id'], lng, lat))

    def test_the_line_passes_the_trees_and_is_not_longer_than_said(self):
        for city, route in ROUTES:
            trees = {tree['id']: (tree['lng'], tree['lat']) for tree in city['trees']}
            path = route['path']
            self.assertGreater(len(path), 1, route['id'])
            for stop in (route['stops'][0], route['stops'][-1]):
                self.assertLess(min(meters(trees[stop], point) for point in path), 200, stop)
            length = sum(meters(a, b) for a, b in zip(path, path[1:])) / 1000
            self.assertLess(length, route['km'] * 1.15 + 0.1, route['id'])

    def test_pictures_are_secure_links(self):
        for link in [CATALOG['cover']] + [city['cover'] for city in CITIES]:
            self.assertRegex(link, r'^https://\S+\.jpg$')
        self.assertEqual(len({city['cover'] for city in CITIES}), len(CITIES))


class English(unittest.TestCase):
    """Every Chinese text has its English one, and no English text has Chinese in it."""

    def rows(self):
        yield 'catalogue', CATALOG, ('credit',)
        for city in CITIES:
            yield city['id'], city, ('name', 'blurb', 'bestTime')
            for tree in city['trees']:
                yield tree['id'], tree, ('name', 'address')
            for route in city['routes']:
                yield route['id'], route, ('name', 'fit')
                yield route['id'] + ' start', route['start'], ('name', 'how')

    def test_whole_and_not_mixed(self):
        for where, row, fields in self.rows():
            english = row.get('en', {})
            for field in fields:
                self.assertTrue(row.get(field), (where, field))
                self.assertTrue(english.get(field, '').strip(), (where, field))
            for field, text in english.items():
                self.assertIn(field, row, (where, field))
                self.assertIsNone(HAN.search(text), (where, text))
                self.assertEqual(text, text.strip(), where)
                self.assertNotIn('  ', text, where)

    def test_the_areas_of_a_city_have_their_own_names(self):
        for city in CITIES:
            names = [route['en']['name'] for route in city['routes']]
            self.assertEqual(len(set(names)), len(names), city['id'])


class Source(unittest.TestCase):
    def test_an_older_online_copy_does_not_replace_the_bundled_one(self):
        load = ENTRY.split('static func load(session: URLSession = .shared)', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('keepsTopics(of: local, in: remote)', load)
        self.assertIn('return local', load)
        rule = ENTRY.split('static func keepsTopics(', 1)[1].split('\n    }\n', 1)[0]
        self.assertIn('remote.route(topicID: topic)?.city.id == city.id', rule)

    def test_a_city_opens_its_topic_without_a_route_choice(self):
        page = (ROOT / 'CheinUI/Sources/L05Journey/JourneyXmas.swift').read_text(encoding='utf-8')
        card = page.split('private func cityCard(', 1)[1].split('} label: {', 1)[0]
        self.assertIn('openCity(city.id)', card)
        self.assertNotIn('journey-xmas-city', card)
        tap = page.split('private func openCity(', 1)[1].split('\n    }\n', 1)[0]
        self.assertLess(tap.index('guard !Task.isCancelled'), tap.index('l05.open(topic ??'))
        home = ENTRY.split('struct XmasHuntHomeView', 1)[1]
        self.assertIn('picked.routes.first?.topicId', home)
        self.assertIn('.navigationDestination(item: $openTopic)', home)

    def test_the_hunt_is_on_only_with_a_published_topic(self):
        self.assertIn('Set(bundled()?.topicIDs ?? [])', ENTRY)
        live = (ROOT / 'App/CheinDataL05JourneyLive.swift').read_text(encoding='utf-8')
        self.assertIn('XmasHuntSeason.state(rows, topicIDs: XmasHuntCatalogSource.topicIDs)', live)
        self.assertIn('return published ? .on : .off', live)


if __name__ == '__main__':
    unittest.main()
