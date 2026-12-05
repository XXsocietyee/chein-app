#!/usr/bin/env python3
"""Builds the 迷雾 Mist v2 street data (`App/MistStreets.json`, schema `MistStreetCatalog` in Core/MistGame.swift)
from an OpenStreetMap Overpass export. Run offline on a machine with network; the app never calls Overpass.

1. Export the walkable ways of one area with geometry, e.g. on https://overpass-turbo.eu:
     [out:json][timeout:120];
     ( way["highway"~"^(primary|secondary|tertiary|residential|unclassified|living_street|pedestrian|footway|path|service)$"]({{bbox}});
       nwr["amenity"="library"]["name"]({{bbox}}); );
     out geom;
   Save the result as `area.json`.
2. Write the districts (片区) as JSON: `[{"name": "湖南路", "lat": 31.2…, "lng": 121.4…}, …]` (WGS-84, like OSM).
3. python3 tools/mist_streets_from_overpass.py area.json districts.json --city 上海 > App/MistStreets.json
4. Add `App/MistStreets.json` to the Questify target's Resources build phase in Xcode.

Coordinates are converted from WGS-84 (OSM) to GCJ-02 (the datum of every roam fix and cell in the app).
Ways that share an OSM node share the exact same output vertex, which is how the app finds dead ends.
Data © OpenStreetMap contributors, ODbL: credit it where the app lists data sources.
"""
import json
import math
import sys

A = 6378245.0
EE = 0.00669342162296594323


def _out_of_china(lat, lng):
    return not (73.66 < lng < 135.05 and 3.86 < lat < 53.55)


def _t_lat(x, y):
    r = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * math.sqrt(abs(x))
    r += (20.0 * math.sin(6.0 * x * math.pi) + 20.0 * math.sin(2.0 * x * math.pi)) * 2.0 / 3.0
    r += (20.0 * math.sin(y * math.pi) + 40.0 * math.sin(y / 3.0 * math.pi)) * 2.0 / 3.0
    r += (160.0 * math.sin(y / 12.0 * math.pi) + 320 * math.sin(y * math.pi / 30.0)) * 2.0 / 3.0
    return r


def _t_lng(x, y):
    r = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * math.sqrt(abs(x))
    r += (20.0 * math.sin(6.0 * x * math.pi) + 20.0 * math.sin(2.0 * x * math.pi)) * 2.0 / 3.0
    r += (20.0 * math.sin(x * math.pi) + 40.0 * math.sin(x / 3.0 * math.pi)) * 2.0 / 3.0
    r += (150.0 * math.sin(x / 12.0 * math.pi) + 300.0 * math.sin(x / 30.0 * math.pi)) * 2.0 / 3.0
    return r


def gcj02(lat, lng):
    """WGS-84 to GCJ-02 (the published reference transform)."""
    if _out_of_china(lat, lng):
        return lat, lng
    d_lat = _t_lat(lng - 105.0, lat - 35.0)
    d_lng = _t_lng(lng - 105.0, lat - 35.0)
    rad = lat / 180.0 * math.pi
    magic = 1 - EE * math.sin(rad) ** 2
    sq = math.sqrt(magic)
    d_lat = (d_lat * 180.0) / ((A * (1 - EE)) / (magic * sq) * math.pi)
    d_lng = (d_lng * 180.0) / (A / sq * math.cos(rad) * math.pi)
    return lat + d_lat, lng + d_lng


def point(lat, lng):
    g = gcj02(lat, lng)
    return [round(g[0], 7), round(g[1], 7)]


def main(argv):
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 2
    area = json.load(open(argv[1], encoding='utf-8'))
    districts = json.load(open(argv[2], encoding='utf-8'))
    city = argv[argv.index('--city') + 1] if '--city' in argv else ''
    ways, landmarks = [], []
    for el in area.get('elements', []):
        tags = el.get('tags', {})
        if tags.get('amenity') == 'library' and tags.get('name'):
            if el['type'] == 'node':
                landmarks.append({'name': tags['name'], 'lat': point(el['lat'], el['lon'])[0], 'lng': point(el['lat'], el['lon'])[1]})
            elif el.get('geometry'):
                g = el['geometry']
                lat = sum(p['lat'] for p in g) / len(g)
                lng = sum(p['lon'] for p in g) / len(g)
                c = point(lat, lng)
                landmarks.append({'name': tags['name'], 'lat': c[0], 'lng': c[1]})
            continue
        if el.get('type') != 'way' or 'highway' not in tags or not el.get('geometry'):
            continue
        ways.append({'name': tags.get('name', ''), 'points': [point(p['lat'], p['lon']) for p in el['geometry']]})
    out = {
        'version': 1,
        'city': city,
        'datum': 'gcj02',
        'ways': ways,
        'districts': [{'name': d['name'], 'lat': point(d['lat'], d['lng'])[0], 'lng': point(d['lat'], d['lng'])[1]} for d in districts],
        'landmarks': landmarks,
    }
    json.dump(out, sys.stdout, ensure_ascii=False, separators=(',', ':'))
    print(f'{len(ways)} ways, {len(out["districts"])} districts, {len(landmarks)} landmarks', file=sys.stderr)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
