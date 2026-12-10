#!/usr/bin/env python3
"""圣诞寻树 catalogue for the app (xfer-20261207 wave 2).

Converts the mini-program's generated picker data (chengyin `xfer/xmas`:
chengyinhub-xcx/subpackageJourney/data/xmas-tree-hunt.js, made by scripts/xmas/build-xmas-topics.js)
into the app's `XmasHuntCatalog` JSON (Resources/XmasHunt/XmasHuntCatalog.json). The same file is the OSS copy
(`upload/xfer-20261207/xmas/catalog.json`) that the app prefers when it is reachable.

Coordinates stay as the mini-program has them: mainland GCJ-02, Hong Kong / Macau WGS-84 (`"datum": "gcj02"`),
which is what MapKit draws in each place. Usage:
  python3 tools/xfer_xmas_catalog.py <path to xmas-tree-hunt.js> [out.json]
  git -C <chengyin> show xfer/xmas:chengyinhub-xcx/subpackageJourney/data/xmas-tree-hunt.js > /tmp/x.js
"""
import json, pathlib, sys

src = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8')
data = json.loads(src[src.index('module.exports =') + len('module.exports ='):].strip().rstrip(';'))
out = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else pathlib.Path(__file__).resolve().parents[1] / 'Resources/XmasHunt/XmasHuntCatalog.json')

cities = []
for c in data['cities']:
    trees = [{k: v for k, v in {
        'id': t['id'], 'name': t['n'], 'lat': t['lat'], 'lng': t['lng'],
        'free': not t.get('paid'), 'address': t.get('addr') or None,
    }.items() if v is not None} for t in c['trees']]
    routes = []
    for r in c['routes']:
        line = r.get('line') or []
        first = line[0] if line else [c['trees'][r['stops'][0]]['lng'], c['trees'][r['stops'][0]]['lat']]
        routes.append({k: v for k, v in {
            'id': r['id'], 'name': r['name'], 'km': r['km'], 'mins': r['mins'], 'storyMins': r.get('story'),
            'colour': r.get('colour'), 'fit': r.get('fit') or None,
            'start': {k: v for k, v in {'name': r.get('from') or c['trees'][r['stops'][0]]['n'], 'lat': first[1], 'lng': first[0],
                                        'how': r.get('how') or None}.items() if v is not None},
            'stops': [c['trees'][i]['id'] for i in r['stops']],
            'path': line or None, 'topicId': r.get('topicId'),
        }.items() if v is not None})
    cities.append({k: v for k, v in {'id': c['id'], 'name': c['name'], 'blurb': c.get('blurb'), 'bestTime': c.get('best'),
                                     'cover': c.get('cover'), 'trees': trees, 'routes': routes}.items() if v is not None})

catalog = {'version': data.get('v', 1), 'datum': 'gcj02', 'credit': data.get('credit'), 'cover': data.get('cover'), 'cities': cities}
out.write_text(json.dumps(catalog, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
print(f'{out}: {len(cities)} cities, {sum(len(c["routes"]) for c in cities)} routes, {sum(len(c["trees"]) for c in cities)} trees')
