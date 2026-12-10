#!/usr/bin/env python3
"""Generate one Maestro screenshot + smoke flow per PLAYER design fixture per language (lane maestro-flows).

Reads `docs/fixtures/fixture-index.md` (player rows) and `Tests/AppUITests/FixtureScreenshotCatalog.swift`
(`zhSuffix`: the zh-Hans run launches `<name>-zh`, exactly like `FixtureScreenshotTests`), and writes

    maestro/flows/<area>/<fixture>__<lang>.yaml      lang = en | zh-Hans | en-pseudo (en + -NSDoubleLocalizedStrings)
    maestro/strict-en.txt                            fixtures whose en flows also assert "no Chinese UI text"

Each flow: launchApp (clearState, raw launch arguments), waitForAnimationToEnd (8 s), takeScreenshot
`<fixture>__<lang>`, then assertNotVisible for placeholder / unknown-fixture / raw-key breakage.
Tags on every flow: `fixtures`, `<area>`, `<lang>`, `<area>-<lang>` (Maestro `--include-tags` is OR, so the
combined tag is how you run "only English play"), plus `strict-en` where it applies.

`--check` fails when the generated files are stale. Run `python3 tools/build_maestro_flows.py` after
`tools/build_fixture_index.py`.
"""
import pathlib, re, shutil, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
INDEX = ROOT / 'docs/fixtures/fixture-index.md'
CATALOG = ROOT / 'Tests/AppUITests/FixtureScreenshotCatalog.swift'
OUT = ROOT / 'maestro/flows'
STRICT = ROOT / 'maestro/strict-en.txt'
APP_ID = 'invalid.example.questify.ios'  # Config/Base.xcconfig (DEBUG): fixtures only exist in DEBUG builds.

LANGS = {
    'en': {'-AppleLanguages': '(en)', '-AppleLocale': 'en_US'},
    'zh-Hans': {'-AppleLanguages': '(zh-Hans)', '-AppleLocale': 'zh_CN'},
    'en-pseudo': {'-AppleLanguages': '(en)', '-AppleLocale': 'en_US', '-NSDoubleLocalizedStrings': 'YES'},
}

# Ordered (area, regex) rules over "<fixture> <screen> <mp page>", lower-cased. First match wins.
AREA_RULES = [
    ('xmas', r'xmas|christmas|圣诞'),
    ('settings', r'setting|shezhi|preference|language|consent|permission|privacy|account-(export|delet)|'
                 r'notification-?pref|about|deletion|deregist|auth-phone|marketing|login|welcome|onboarding'),
    ('tickets', r'ticket|order|coupon|wallet|invoice|purchase|pay(ment|wall)?\b|checkout|refund|points|'
                r'assetcenter|voucher|iap|redeem|pass-market|commerce|signup|registration'),
    ('channels', r'channel'),
    ('clubs', r'club|team|coop|member-area|merchant-area'),
    ('square', r'square|chat|(^|[\s-])im([\s-]|$)|inbox|notices|people|follow|poll|message|community|post|comment|feed-post|social|invite|friend|'
               r'dm\b|recipient|guangchang'),
    ('roam', r'roam|fog|mist|monopoly|city-|citystamp|orient|free-?explore|explore|stamp|poi|walk|route|map|'
             r'nearby|searchmap|island|(^|-)city\b'),
    ('play', r'gameplay|play|game|dice|timed|clue|compass|hangman|scratch|checkin|qr-|opening|cube|reading|look|story|chapter|station|kit-|kits|answer|camera|sensor|'
             r'chance|journey|task|quest|template|npc|character|cast|hud|finish|celebration|unlock'),
    ('topic', r'topic|activity|detail|intro|catalog|publish|ugc|creator|workshop|ext-'),
    ('profile', r'profile|passport|\bme\b|-me\b|member|badge|album|card|growth|leaderboard|recap|anniversary|'
                r'achievement|reputation|backpack|companion|object'),
    ('home', r'home|index|search|discover|carousel|banner|rail|recommend|hfeat|feed'),
]
OTHER = 'kit'  # design-system pieces, states and labs with no single page

# en flows on these fixtures also assert that no 2+ CJK run is visible. Only screens whose visible text is
# all app chrome (no synthetic server titles, names, places, chat bodies): settings/consent/permission
# primers and the generic empty / failed / offline / unavailable states, minus xmas and Chinese-forced (-zh) fixtures.
STRICT_NAME = re.compile(r'(-empty|-failed|-offline|-unavailable|-error)$|permission|consent|^login|^welcome')
STRICT_AREAS = {'settings'}

FORBIDDEN = ['.*示例.*', '.*（示例）.*', '.*本机 AI 暂不可用.*', '.*Unknown design fixture.*',
             # raw dotted localization key shown instead of copy (same shape FixtureScreenshotTests flags)
             '[A-Za-z][A-Za-z0-9]*(\\.[A-Za-z][A-Za-z0-9]*)+(\\.[A-Za-z0-9]+)*']
CJK = '.*[一-龥]{2,}.*'


def player_rows():
    rows = []
    for line in INDEX.read_text(encoding='utf-8').splitlines():
        if not line.startswith('| `'):
            continue
        cells = [c.strip() for c in line.strip('|').split('|')]
        if cells[1] != 'player':
            continue
        name = cells[0].strip('`')
        text = ' '.join([name, cells[2], cells[4]]).replace('`', '').replace('<br>', ' ').lower()
        rows.append((name, text))
    return rows


def zh_suffix():
    src = CATALOG.read_text(encoding='utf-8')
    return set(re.findall(r'Entry\(name: "([^"]+)", player: true, zhSuffix: true\)', src))


def area_of(name, text):
    for area, pattern in AREA_RULES:
        if re.search(pattern, text):
            return area
    return OTHER


def q(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def flow(name, area, lang, launched, strict):
    tags = ['fixtures', area, lang, f'{area}-{lang}'] + (['strict-en'] if strict else [])
    args = {'--design-fixture': launched, '--uitesting-reset-language': 'YES', **LANGS[lang]}
    out = [f'# GENERATED by tools/build_maestro_flows.py. Do not edit; run the script.',
           f'appId: {APP_ID}', f'name: {q(f"{name}__{lang}")}', 'tags:']
    out += [f'  - {t}' for t in tags]
    out += ['---', '- launchApp:', '    clearState: true', '    arguments:']
    out += [f'      {q(k)}: {q(v)}' for k, v in args.items()]
    out += ['- waitForAnimationToEnd:', '    timeout: 8000', f'- takeScreenshot: {q(f"{name}__{lang}")}']
    asserts = FORBIDDEN + ([CJK] if strict else [])
    for a in asserts:
        out += ['- assertNotVisible:', f'    text: {q(a)}']
    return '\n'.join(out) + '\n'


def build():
    zh = zh_suffix()
    files, strict_names, counts = {}, [], {}
    for name, text in player_rows():
        area = area_of(name, text)
        strict = area != 'xmas' and '-zh' not in name and (area in STRICT_AREAS or bool(STRICT_NAME.search(name)))
        if strict:
            strict_names.append(f'{name}\t{area}')
        counts[area] = counts.get(area, 0) + 1
        for lang in LANGS:
            launched = name + '-zh' if lang == 'zh-Hans' and name in zh else name
            files[OUT / area / f'{name}__{lang}.yaml'] = flow(name, area, lang, launched, strict and lang == 'en')
    header = ('# GENERATED by tools/build_maestro_flows.py. en flows of these fixtures also assert that no\n'
              '# Chinese UI text (2+ CJK characters) is visible: their screens carry app chrome only, no\n'
              '# synthetic server content. <fixture>\\t<area>\n')
    files[STRICT] = header + '\n'.join(sorted(strict_names)) + '\n'
    return files, counts


def main():
    files, counts = build()
    if '--check' in sys.argv:
        existing = {p for p in OUT.rglob('*.yaml')} if OUT.exists() else set()
        stale = [p for p, body in files.items() if not p.exists() or p.read_text(encoding='utf-8') != body]
        extra = existing - set(files)
        if stale or extra:
            print(f'maestro flows stale: {len(stale)} changed/missing, {len(extra)} extra. '
                  'Run python3 tools/build_maestro_flows.py')
            return 1
        print(f'maestro flows up to date: {len(files) - 1} flows')
        return 0
    if OUT.exists():
        shutil.rmtree(OUT)
    for path, body in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(body, encoding='utf-8')
    total = sum(counts.values())
    print(f'{total} player fixtures x {len(LANGS)} languages = {len(files) - 1} flows')
    for area, n in sorted(counts.items(), key=lambda x: -x[1]):
        print(f'  {area:9} {n}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
